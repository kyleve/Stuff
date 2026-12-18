import Foundation
import MrReviewAPI
import MrReviewDocuments

struct PullCatalog: Codable, Equatable {
    var version = UUID()
    var denied: Set<UUID>?
    var repositories: [String: EnabledRepository] = [:]
    /// The GitHub association is explicit. Discovering a standalone plan never
    /// chooses the conversation for a PR, even when the paths happen to match.
    var bindingIDs: [String: UUID] = [:]
    var bindings: [String: [String: Registration]] = [:]
}

/// Coalesce overlapping inventory requests. Never hold the library executor
/// while gh runs. Revocation and plan saves must still work during an outage.
actor PullDiscovery {
    private struct Target: Hashable {
        let registration: UUID
        let number: Int
    }

    private var ruleChecks: [Target: Task<GitHubPulls.RuleStatus, Error>] = [:]
    private var ruleSnapshots: [Target: (GitHubPulls.RuleStatus, ContinuousClock.Instant)] = [:]
    private var probes: [Target: Task<Void, Error>] = [:]
    private var verifiedUntil: [Target: ContinuousClock.Instant] = [:]
    private var accessEpoch = UUID()
    private let github: GitHubPulls
    private let accessTime: @Sendable () -> ContinuousClock.Instant
    private let workers = OperationQueue()

    init(
        github: GitHubPulls,
        accessTime: @escaping @Sendable () -> ContinuousClock.Instant = { .now },
    ) {
        self.github = github
        self.accessTime = accessTime
        // A burst of deep links can miss discovery and require separate
        // targeted checks. Bound the number of concurrent gh processes.
        workers.maxConcurrentOperationCount = 4
        workers.qualityOfService = .utility
    }

    private func run<Value: Sendable>(
        _ operation: @escaping @Sendable () throws -> Value,
    ) async throws -> Value {
        try await withCheckedThrowingContinuation { continuation in
            workers.addOperation {
                continuation.resume(with: Result(catching: operation))
            }
        }
    }

    func identify(_ name: String) async throws -> EnabledRepository {
        try await run { [github] in try github.identify(name) }
    }

    func metadata(_ enabled: EnabledRepository, number: Int) async throws -> PullMetadata {
        do {
            let epoch = accessEpoch
            let deadline = accessTime().advanced(by: .seconds(30))
            let value = try await run { [github] in try github.metadata(enabled, number: number) }
            if accessEpoch == epoch {
                verifiedUntil[Target(registration: enabled.source.registration, number: number)] =
                    deadline
            }
            return value
        } catch {
            invalidate(enabled.source.registration)
            throw error
        }
    }

    private func invalidate(_ registration: UUID) {
        accessEpoch = UUID()
        ruleSnapshots = ruleSnapshots.filter { $0.key.registration != registration }
        for (key, task) in ruleChecks where key.registration == registration {
            task.cancel()
        }
        verifiedUntil = verifiedUntil.filter { $0.key.registration != registration }
        for (key, task) in probes where key.registration == registration {
            task.cancel()
        }
    }

    /// One scroll can request hundreds of files at once. Share a short-lived
    /// upstream access check. Device and local source checks still run per read.
    func verify(_ enabled: EnabledRepository, number: Int) async throws {
        let target = Target(registration: enabled.source.registration, number: number)
        if let deadline = verifiedUntil[target], deadline > accessTime() {
            return
        }
        if let task = probes[target] {
            try await task.value
            guard !task.isCancelled else { throw Access.stale }
            return
        }
        let deadline = accessTime().advanced(by: .seconds(30))
        let task = Task { [github] in
            try await run { try github.verifyAccess(enabled, number: number) }
            try Task.checkCancellation()
        }
        probes[target] = task
        defer { probes[target] = nil }
        do { try await task.value }
        catch {
            invalidate(enabled.source.registration)
            throw error
        }
        guard !task.isCancelled else { throw Access.stale }
        verifiedUntil = verifiedUntil.filter { $0.value > accessTime() }
        verifiedUntil[target] = deadline
    }

    func ruleStatus(
        _ enabled: EnabledRepository,
        number: Int,
        fresh: Bool,
    ) async throws -> GitHubPulls.RuleStatus {
        let key = Target(registration: enabled.source.registration, number: number)
        if !fresh, let (status, deadline) = ruleSnapshots[key], deadline > .now {
            return status
        }
        if !fresh, let task = ruleChecks[key] {
            let status = try await task.value
            guard !task.isCancelled else { throw Access.stale }
            return status
        }
        ruleChecks[key]?.cancel()
        ruleSnapshots[key] = nil
        let task = Task { [github] in try await run { try github.ruleStatus(
            enabled,
            number: number,
        ) } }
        ruleChecks[key] = task
        defer {
            if ruleChecks[key] == task {
                ruleChecks[key] = nil
            }
        }
        do {
            let status = try await task.value
            guard !task.isCancelled else { throw Access.stale }
            ruleSnapshots[key] = (status, .now.advanced(by: .seconds(30)))
            return status
        } catch {
            if !task.isCancelled {
                invalidate(enabled.source.registration)
            }
            throw error
        }
    }

    func listing(_ enabled: EnabledRepository) async throws -> GitHubPulls.Inventory {
        do {
            let epoch = accessEpoch
            let until = accessTime().advanced(by: .seconds(30))
            let previousChecks = ruleSnapshots
            let inventory = try await run { [github] in try github.open(enabled) }
            // Every page authenticated the viewer and repository. Count the
            // lease from the start, even when pagination takes a long time.
            // Never resurrect a lease invalidated while discovery was suspended.
            if epoch == accessEpoch, until > accessTime() {
                verifiedUntil = verifiedUntil.filter { $0.value > accessTime() }
                for number in inventory.metadata.keys {
                    let key = Target(registration: enabled.source.registration, number: number)
                    verifiedUntil[key] = until
                }
            }
            // A targeted lifetime check can be newer than the first page of
            // a long listing. Never overwrite one that ran during pagination.
            if epoch == accessEpoch {
                let registration = enabled.source.registration
                ruleSnapshots = ruleSnapshots.filter { key, value in
                    key.registration != registration || value.1 != previousChecks[key]?.1
                }
                for (number, status) in inventory.lifetimes {
                    let key = Target(registration: registration, number: number)
                    if ruleSnapshots[key] == nil, ruleChecks[key] == nil {
                        ruleSnapshots[key] = (status, until)
                    }
                }
            }
            return inventory
        } catch {
            invalidate(enabled.source.registration)
            throw error
        }
    }
}

extension PullListing {
    fileprivate static func accessLost(_ source: PullRepository) -> Self {
        PullListing(
            repository: source,
            pulls: [],
            issue: "GitHub access changed. Restore the original account and enable this repository again on the mini.",
            denied: true,
        )
    }

    fileprivate static func failed(_ source: PullRepository) -> Self {
        PullListing(
            repository: source,
            pulls: [],
            issue: "Could not verify open pull requests. Check the mini’s GitHub account and try again.",
        )
    }
}

struct PullObservation {
    let generation = UUID()
    var checked = Date()
    var latest: PullListing?
    var creationDates = [Int: Date]()
    var metadata = [Int: PullMetadata]()
    // A linked proposal can be a closed PR. Reuse its targeted verification
    // only through this successful observation, then check it again on demand.
    var supplemental = [Int: PullMetadata]()
    func comparisonMetadata(_ number: Int) -> PullMetadata? {
        metadata[number] ?? supplemental[number]
    }

    var nextCheck = ContinuousClock.now
    var pending: Task<Void, Never>?
}

extension Library {
    var pullBindingVersion: UUID? {
        state.pulls?.version
    }

    func pullSources(token: String) throws -> [PullRepository] {
        _ = try authorize(token)
        return enabledSources.map(\.source).filter { !denied($0) }
    }

    func denied(_ source: PullRepository) -> Bool {
        state.pulls?.denied?.contains(source.registration) == true ||
            pullObservations[source.registration]?.latest?.denied == true
    }

    var enabledSources: [EnabledRepository] {
        (state.pulls?.repositories.values.map(\.self) ?? [])
            .sorted { $0.source.name < $1.source.name }
    }

    func enabled(_ name: String) throws -> EnabledRepository {
        guard !isStopped, PullID.validRepository(name),
              let source = state.pulls?.repositories[name.lowercased()]
        else { throw Access.missing }
        return source
    }

    func pullSource(id: PullID, token: String?) throws -> PullRepository {
        if let token {
            _ = try authorize(token)
        }
        guard id.number > 0 else { throw Access.invalid }
        let source = try enabled(id.repository).source
        guard !denied(source) else { throw Access.denied }
        return source
    }

    @discardableResult
    func verifyPullAccess(id: PullID, token: String?) async throws -> PullRepository {
        let source = try pullSource(id: id, token: token)
        let registration = try enabled(id.repository)
        do {
            try await pullDiscovery.verify(registration, number: id.number)
        } catch {
            handleDenial(error, source: source)
            _ = try pullSource(id: id, token: token)
            throw error
        }
        guard try pullSource(id: id, token: token) == source else { throw Access.stale }
        try Task.checkCancellation()
        return source
    }

    func pullMetadata(id: PullID, token: String?) async throws -> PullMetadata {
        let source = try pullSource(id: id, token: token)
        let registration = try enabled(id.repository)
        let result: Result<PullMetadata, any Error>
        do {
            result = try await .success(pullDiscovery.metadata(registration, number: id.number))
        } catch {
            handleDenial(error, source: source)
            result = .failure(error)
        }
        guard try pullSource(id: id, token: token) == source else { throw Access.stale }
        try Task.checkCancellation()
        return try result.get()
    }

    /// REST reads and socket observers share one fetch per enabled source. A
    /// hint follows publication, so every window can immediately read the result.
    private func discover(
        _ enabled: EnabledRepository,
        now: ContinuousClock.Instant,
        prefetch: Bool = false,
        fresh: Bool = false,
    ) async {
        let id = enabled.source.registration
        if denied(enabled.source) {
            if state.pulls?.denied?.contains(id) != true {
                lostAccess(enabled.source)
            }
            return
        }
        if let observation = pullObservations[id] {
            // Start the next observation a polling tick early. Readers can
            // still use the previous one until it expires. Honor failure backoff.
            let lead: Duration = prefetch && observation.latest?.issue == nil ? .seconds(10) : .zero
            if !fresh, observation.latest != nil, now.advanced(by: lead) < observation.nextCheck {
                return
            }
            if let pending = observation.pending {
                await pending.value
                return
            }
        }
        let pending = Task {
            do {
                let before = state.ruleOverrides ?? [:]
                let result = try await pullDiscovery.listing(enabled)
                // Retirement or a failed permission check can supersede this read.
                guard !Task.isCancelled, !isStopped, enabledSources.contains(enabled),
                      !denied(enabled.source) else { return }
                try reconcileRuleLifetimes(result, source: enabled.source, before: before)
                try rememberPullAssociations(result.associations, source: enabled.source)
                try enrollNewReviews(result, registration: id)
                record(
                    PullListing(
                        repository: enabled.source,
                        pulls: result.pulls,
                        issue: nil,
                        details: result.details,
                    ),
                    metadata: result.metadata,
                    creationDates: result.creationDates,
                )
            } catch {
                guard !Task.isCancelled else { return }
                handleDenial(error, source: enabled.source)
                if !denied(enabled.source) {
                    record(.failed(enabled.source))
                }
            }
        }
        pullObservations[id, default: PullObservation()].pending = pending
        await pending.value
    }

    private func record(
        _ listing: PullListing,
        metadata: [Int: PullMetadata] = [:],
        creationDates: [Int: Date] = [:],
    ) {
        let id = listing.repository.registration
        let previous = pullObservations[id]
        pullObservations[id] = PullObservation(
            latest: listing,
            creationDates: creationDates,
            metadata: metadata,
            nextCheck: catalogTime().advanced(by: .seconds(listing.issue == nil ? 30 : 60)),
        )
        if listing.denied {
            preparation.retire(id)
        } else if listening {
            prefetch(self, listing.repository, listing.pulls.compactMap { metadata[$0.id.number] })
        }
        notify(
            changed: previous?.latest != listing || previous?.metadata != metadata,
            resource: .pulls,
        )
    }

    func handleDenial(_ error: any Error, source: PullRepository) {
        guard let current = enabledSources.first(where: { $0.source == source }) else { return }
        if error is GitHubPulls.AccountChanged {
            // Every registration using the old account is affected, including
            // other repositories whose files still have a short access lease.
            for enabled in enabledSources where enabled.viewerID == current.viewerID {
                lostAccess(enabled.source)
            }
        } else if (error as? Access) == .denied {
            lostAccess(source)
        }
    }

    func lostAccess(_ source: PullRepository) {
        guard enabledSources.contains(where: { $0.source == source }) else { return }
        pullObservations[source.registration]?.pending?.cancel()
        // Hide the source immediately, including when saving the durable
        // denial fails. Retry persistence on the next discovery pass.
        record(.accessLost(source))
        do {
            try changeCatalog { catalog in
                var denied = catalog.denied ?? []
                denied.insert(source.registration)
                catalog.denied = denied
            }
        } catch {
            diagnostics.record(.scanFailed, .zero)
        }
    }

    func observePulls(now: ContinuousClock.Instant = .now) async {
        guard !isStopped else { return }
        for source in enabledSources {
            guard !Task.isCancelled, !isStopped, enabledSources.contains(source) else { return }
            await discover(source, now: now, prefetch: true)
        }
    }

    func discoverForRead(
        _ id: PullID,
        source: PullRepository,
        token: String?,
        fresh: Bool,
    ) async throws {
        let repository = try enabled(id.repository)
        guard repository.source == source else { throw Access.stale }
        if fresh {
            // A poll already in flight could have selected the old head before
            // the tap. Wait for publication, then require a read begun after
            // the tap. Concurrent taps can share that later read.
            await pullObservations[source.registration]?.pending?.value
            try Task.checkCancellation()
            guard try pullSource(id: id, token: token) == source else { throw Access.stale }
        }
        if listening || fresh {
            await discover(repository, now: catalogTime(), fresh: fresh)
        }
        guard try pullSource(id: id, token: token) == source else { throw Access.stale }
    }

    func pullCatalog(token: String) async throws -> [PullListing] {
        _ = try authorize(token)
        let sources = enabledSources
        for source in sources {
            try Task.checkCancellation()
            await discover(source, now: catalogTime())
            _ = try authorize(token)
            guard enabledSources == sources else { throw Access.stale }
        }
        // Another source may have failed or been retired during pagination.
        // Read the current observations together under the library executor.
        return sources.map {
            if denied($0.source) {
                return .accessLost($0.source)
            }
            return pullObservations[$0.source.registration]?.latest ?? .failed($0.source)
        }
    }

    func boundPlan(repository: String, series: String) throws -> String? {
        let source = try enabled(repository).source
        guard let binding = state.pulls?.bindings[source.id]?[series] else { return nil }
        if try documents.isPaused(series: series) {
            throw DiscussionError.damaged(PlanLibrary.pausedMessage)
        }
        guard state.registrations[series] == binding,
              try documents.seriesIdentity(series: series) == binding.identity
        else { throw Access.stale }
        return binding.id
    }

    private func changeCatalog(_ edit: (inout PullCatalog) throws -> Void) throws {
        guard !isStopped else { throw Access.unavailable }
        var catalog = state.pulls ?? PullCatalog()
        try edit(&catalog)
        guard state.pulls != catalog else { return }
        catalog.version = UUID()
        var next = state
        next.pulls = catalog
        let active = Set(catalog.repositories.values.map(\.source.registration))
        next.ruleOverrides = next.ruleOverrides?.filter { active.contains($0.key.registration) }
        if next.ruleOverrides != state.ruleOverrides {
            next.ruleVersion = UUID()
        }
        try publish(next, inventory: summaries)
    }

    func performCatalog(_ command: PullCatalogCommand) async throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
        switch command {
            case let .evidence(command): return try await importProtocolEvidence(command)
            case let .rules(command): return try await performRules(command)
            case let .recover(id, discarded): return try await recoverCode(id, discarded: discarded)
            case let .origin(id, thread):
                let source = try pullSource(id: id, token: nil)
                let name = Self.codeKey(source, id.number)
                let bindings = AgentBindings(installation)
                if let thread {
                    _ = try await verifyPullAccess(id: id, token: nil)
                    guard try pullSource(id: id, token: nil) == source else { throw Access.stale }
                    _ = try bindings.bind(
                        name,
                        identity: source.registration.uuidString,
                        thread: thread,
                    )
                } else {
                    try bindings.unbind(name)
                }
                notify(changed: true, resource: .pulls)
                return try encoder.encode(id)
            case .list:
                return try encoder.encode(enabledSources.map(\.source))
            case let .enable(name):
                let before = pullBindingVersion
                let key = name.lowercased()
                let original = state.pulls?.repositories[key]
                let verified: EnabledRepository
                do {
                    verified = try await pullDiscovery.identify(name)
                } catch {
                    if (error as? Access) == .denied, let original {
                        lostAccess(original.source)
                    }
                    throw error
                }
                guard before == pullBindingVersion else { throw Access.stale }
                for other in enabledSources
                    where other.viewerID != verified.viewerID || other.source.account != verified
                    .source.account
                {
                    lostAccess(other.source)
                }
                if let original, original.viewerID != verified.viewerID ||
                    original.source.id != verified.source.id ||
                    original.source.account != verified.source.account ||
                    original.source.name != verified.source.name
                {
                    lostAccess(original.source)
                    throw HostProblem(
                        "The repository or account changed. Inspect and retire the previous registration first.",
                    )
                }
                try changeCatalog { catalog in
                    if let current = catalog.repositories[key] {
                        if denied(current.source) {
                            // A device may have slept through the entire denial.
                            // A fresh generation invalidates even its offline pins.
                            catalog.denied?.remove(current.source.registration)
                            catalog.repositories[key] = verified
                        }
                    } else {
                        guard !catalog.repositories.values
                            .contains(where: { $0.source.id == verified.source.id })
                        else {
                            throw HostProblem(
                                "This repository is already enabled under another name. Inspect it before changing the registration.",
                            )
                        }
                        catalog.repositories[key] = verified
                    }
                }
                let active = try enabled(name).source
                if let original, original.source.registration != active.registration {
                    preparation.retire(original.source.registration)
                    pullObservations.removeValue(forKey: original.source.registration)?.pending?
                        .cancel()
                }
                return try encoder.encode(active)
            case let .retire(name):
                let source = try enabled(name).source
                try changeCatalog {
                    $0.repositories[name.lowercased()] = nil
                    $0.denied?.remove(source.registration)
                    for series in ($0.bindings[source.id] ?? [:])
                        .keys
                    {
                        $0.bindingIDs[series] = nil
                    }
                    $0.bindings[source.id] = nil
                }
                preparation.retire(source.registration)
                pullObservations.removeValue(forKey: source.registration)?.pending?.cancel()
                return try encoder.encode(enabledSources.map(\.source))
            case let .read(id):
                return try await encoder.encode(pullReview(id: id))
            case let .plan(action, name, series, revision):
                let source = try enabled(name).source
                if action == .retire {
                    if state.pulls?.bindings[source.id]?[series] != nil {
                        try changeCatalog {
                            $0.bindings[source.id]?[series] = nil
                            $0.bindingIDs[series] = nil
                        }
                    }
                    return try encoder.encode(PlanLookup(
                        repository: source,
                        series: series,
                        registration: nil,
                        link: nil,
                    ))
                }
                let existing = try boundPlan(repository: name, series: series)
                guard action == .register || existing != nil else {
                    return try encoder.encode(PlanLookup(
                        repository: source,
                        series: series,
                        registration: nil,
                        link: nil,
                    ))
                }
                guard let registration = state.registrations[series] else { throw Access.missing }
                let link = try planLink(
                    path: "Plans/\(series)/README.md",
                    section: nil,
                    revision: revision,
                    from: nil,
                    thread: nil,
                    note: nil,
                )
                if action == .register {
                    try changeCatalog { catalog in
                        guard !catalog.bindings.contains(where: {
                            $0.key != source.id && $0.value[series] == registration
                        })
                        else {
                            throw HostProblem(
                                "This plan already belongs to a different repository.",
                            )
                        }
                        guard !denied(source) else { throw Access.denied }
                        try reconcilePullAssociations(source: source, series: series)
                        if catalog.bindingIDs[series] == nil {
                            catalog.bindingIDs[series] = UUID()
                        }
                        catalog.bindings[source.id, default: [:]][series] = registration
                    }
                }
                return try encoder.encode(PlanLookup(
                    repository: source,
                    series: series,
                    registration: registration.id,
                    link: link,
                ))
        }
    }
}

private struct PlanLookup: Encodable {
    let repository: PullRepository
    let series: String
    let registration: String?
    let link: URL?

    let registered: Bool

    init(repository: PullRepository, series: String, registration: String?, link: URL?) {
        self.repository = repository
        self.series = series
        self.registration = registration
        self.link = link
        registered = registration != nil
    }
}

enum PullCatalogCommand: Codable, Sendable {
    enum PlanAction: String, Codable, Sendable {
        case register
        case lookup
        case retire
    }

    case list
    case enable(String)
    case retire(String)
    case recover(PullID, UUID?)
    case origin(PullID, String?)
    case evidence(PullEvidenceCommand)
    case rules(PullRuleCommand)
    case read(PullID)
    case plan(PlanAction, String, String, String?)

    var needsScan: Bool {
        switch self {
            case .list, .retire, .enable, .plan(.retire, _, _, _): false
            case .rules, .origin, .recover, .evidence: false
            case .read, .plan: true
        }
    }

    init(_ args: [String]) throws {
        if args == ["repository", "list"] {
            self = .list
            return
        }
        guard args.count >= 3, PullID.validRepository(args[2]) else { throw Access.invalid }
        let name = args[2]
        switch args[0] {
            case "repository" where args.count == 3 && args[1] == "enable": self = .enable(name)
            case "repository" where args.count == 3 && args[1] == "retire": self = .retire(name)
            case "pull" where args.count == 4 && args[1] == "read":
                guard let number = Int(args[3]), number > 0,
                      String(number) == args[3] else { throw Access.invalid }
                self = .read(PullID(repository: name, number: number))
            case "plan" where args.count >= 4:
                guard let action = PlanAction(rawValue: args[1]) else { throw Access.invalid }
                let parts = args[3].split(separator: "/", omittingEmptySubsequences: false)
                guard parts.count == 2, parts[0] == "Plans", !parts[1].isEmpty,
                      parts[1] != ".", parts[1] != ".." else { throw Access.invalid }
                let options = try Options(
                    args.dropFirst(4),
                    allowed: action == .retire ? [] : ["--revision"],
                )
                self = .plan(action, name, String(parts[1]), options["--revision"])
            default: throw Access.invalid
        }
    }
}
