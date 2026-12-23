import Foundation
import MrReviewAPI
import MrReviewDocuments
import MrReviewRender
import SwiftData

struct Asset: Sendable {
    let bytes: Data
    let mediaType: String
}

private struct Subscription {
    let grantID: String
    let continuation: AsyncStream<Void>.Continuation
}

actor Library {
    // Parsing and SwiftData disk I/O can block. Never run them on an HTTP
    // event loop or occupy a cooperative executor thread.
    private nonisolated let queue = DispatchSerialQueue(label: "com.stuff.mrreview.library")
    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    nonisolated let diagnostics: Diagnostics
    let syntax = SyntaxCache()
    let codeWork = PullWork()
    var codeTasks = [UUID: (grantID: String, task: Task<Void, Never>)]()
    var codeBusy = [String: CodeActivity]()
    let discussionClient: GitHubDiscussion
    let inboxWork = PullWork()
    var inboxTask: Task<Void, Never>?
    var inboxChecks = [String: UUID]()
    var expiredDiscussions = Set<String>()
    var retryInboxAfter: Date?
    // Keep the last visible value for each background result until the sweep
    // ends. The checkpoint already holds the new value in case the mini exits.
    var deferredInboxDetails = [String: InboxDetail]()
    var preparation = PullPreparation()
    var storageMeasurement: Task<StorageFootprint, any Error>?
    let pullWork: PullWork
    var worktreeDocuments = [UUID: PlanLibrary]()
    var worktreeIssues = [UUID: String]()
    let documents: PlanLibrary
    let store: Checkpoints
    let model: (any AnswerModel)?
    var runningAnswer: RunningAnswer?
    let installation: Installation
    let pullDiscovery: PullDiscovery
    let catalogTime: @Sendable () -> ContinuousClock.Instant
    typealias Prefetch = @Sendable (isolated Library, PullRepository, [PullMetadata]) -> Void
    let prefetch: Prefetch
    let progressChecks = ProgressChecks()
    var progressOperations = 0
    var nextProgressSweep: Date?
    var ruleCache = RuleResultCache()
    let viewerReads = PullCaptures(label: "com.stuff.mrreview.viewers")
    var viewerIndexes = [ViewerIndexKey: PullViewerIndex]()
    var archiveIndexes = [ArchiveIndexKey: [PullArchive]]()
    var pullObservations: [UUID: PullObservation] = [:]
    private let fingerprint: String
    private let remote: ReviewServer?
    private var pairing = PairingWindow()
    private var discussionSequence: UInt64 = 0

    private(set) var summaries: [ReviewSummary] = []
    var activeRequests = [String: Int]()
    private var subscriptions: [UUID: Subscription] = [:]
    private var lastRefresh: Date?
    private let hosting: Bool
    private(set) var listening = false
    private(set) var planIndex = PlanIndex()
    let scanner = PlanScanner()
    private var pendingScan: Task<Void, Error>?
    private var scanGeneration = UUID()
    private var stale = false
    private var stopped = false
    var state: LibraryState {
        store.current
    }

    init(
        installation: Installation,
        identity: Identity,
        initialPort: Int?,
        remote: ReviewServer? = nil,
        diagnostics: Diagnostics = .system,
        model: (any AnswerModel)? = nil,
        discussionClient: GitHubDiscussion = GitHubDiscussion(writesEnabled: true),
        github: GitHubPulls = GitHubPulls(),
        transfer: any PullGitTransfer = GitHubTransfer(),
        catalogTime: @escaping @Sendable () -> ContinuousClock.Instant = { .now },
        prefetch: @escaping Prefetch = { $0.scheduleComparisons($1, inventory: $2) },
        persist: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() },
    ) throws {
        self.discussionClient = discussionClient
        self.diagnostics = diagnostics
        self.model = model
        pullWork = PullWork(transfer: transfer)
        self.catalogTime = catalogTime
        self.prefetch = prefetch
        pullDiscovery = PullDiscovery(github: github, accessTime: catalogTime)
        self.remote = remote
        self.installation = installation
        hosting = initialPort != nil
        documents = try PlanLibrary(root: installation.checkout)
        store = try Checkpoints(
            url: installation.store,
            checkout: documents.checkoutIdentity + ":" + identity.fingerprint,
            persist: persist,
        )
        fingerprint = identity.fingerprint
    }

    /// Number the actual snapshots on the library actor. A read started
    /// later can finish its GitHub work before a previously started write.
    func nextDiscussionOrder() -> DiscussionOrder {
        discussionSequence += 1
        return DiscussionOrder(launch: state.discussionLaunch ?? 0, sequence: discussionSequence)
    }

    func start(port: Int) throws {
        var next = state
        next.port = port
        // Only startup needs a checkpoint. The sequence itself is in memory.
        next.discussionLaunch = (state.discussionLaunch ?? 0) + 1
        try store.save(next)
        try auditProgress(now: Date())
        listening = true
        try refresh()
    }

    var isStopped: Bool {
        stopped
    }

    func shutdown() async {
        pendingScan?.cancel()
        preparation.worker?.cancel()
        preparation.active.values.forEach { $0.cancel() }
        inboxTask?.cancel()
        stopped = true
        let answers = codeTasks.values.map(\.task) + [runningAnswer?.task].compactMap(\.self)
        for task in answers {
            task.cancel()
        }
        pullObservations.values.forEach { $0.pending?.cancel() }
        pullObservations.removeAll()
        for subscription in subscriptions.values {
            subscription.continuation.finish()
        }
        subscriptions.removeAll()
        // A provider may already have passed its last authorization check.
        // Keep ownership until it can no longer dispatch or return a result.
        for task in answers {
            await task.value
        }
        // Discussion reads may be recovering an interrupted write. Keep the
        // installation lock until the worker has left those directories.
        _ = await pendingScan?.result

        // Keep the installation lock until both transfer lanes and any
        // speculative patch read have left the bare repository.
        _ = await preparation.maintenance?.result
        await preparation.worker?.value
        for task in preparation.active.values {
            _ = await task.result
        }
    }

    func refresh() throws {
        try refresh(proposed: state)
    }

    /// Startup and synchronous owner mutations commit their own scan before
    /// returning. A previously started observer must never undo that commit.
    func refresh(proposed: LibraryState) throws {
        scanGeneration = UUID()
        let started = ContinuousClock.now
        do {
            let index = try planScan(proposed).read()
            try install(index, into: proposed, started: started)
        } catch {
            failedScan()
            throw error
        }
    }

    private func failedScan() {
        stale = true
        runningAnswer?.task.cancel()
    }

    /// Requests arriving during a scan need a pass that begins after their
    /// edits. Share that trailing pass across all overlapping callers.
    func reconcilePlans() async throws {
        if let current = pendingScan {
            _ = await current.result
            if let pendingScan {
                return try await pendingScan.value
            }
        }
        guard !stopped else { throw Access.unavailable }
        let task = Task {
            defer { pendingScan = nil }
            guard !stopped else { throw Access.unavailable }
            let started = ContinuousClock.now
            let generation = scanGeneration
            let input = planScan(state)
            let result: Result<PlanIndex, Error>
            do {
                let index = try await scanner.read(input, diagnostics: diagnostics)
                result = .success(index)
            } catch { result = .failure(error) }
            guard !stopped else { throw Access.unavailable }
            if generation != scanGeneration {
                guard !stale else { throw Access.stale }
                return
            }
            do {
                try install(result.get(), into: state, started: started)
            } catch {
                failedScan()
                throw error
            }
        }
        pendingScan = task
        try await task.value
    }

    private func install(
        _ index: PlanIndex,
        into proposed: LibraryState,
        started: ContinuousClock.Instant,
    ) throws {
        guard !stopped else { throw Access.unavailable }
        var next = proposed
        try verify(index)
        next.registrations = index.registrations
        if listening {
            reconcileAnswers(&next)
        }
        try observePlanProgress(index.inventory, in: &next)
        try publish(next, inventory: index.inventory)
        let changed = index.homeChanged(from: planIndex)
        planIndex = index
        worktreeIssues = index.unavailable
        worktreeDocuments = worktreeDocuments
            .filter { id, _ in next.worktrees?.contains(where: { $0.id == id }) == true }
        if changed {
            notify(changed: true, resource: .inbox)
        }
        scheduleAnswer()
        lastRefresh = Date()
        stale = false
        diagnostics.record(.reconciled, started.duration(to: .now))
    }

    func needsReconciliation() -> Bool {
        stale || (try? verify(planIndex)) == nil
    }

    /// Check authority before publishing and on warm reads. A replacement
    /// checkout or paused series must not disclose titles while events lag.
    private func verify(_ index: PlanIndex) throws {
        try documents.verifyCheckout()
        for summary in index.inventory {
            let source: PlanLibrary
            if let id = summary.worktree {
                guard let registered = worktreeDocuments[id] else { throw Access.missing }
                source = registered
            } else {
                source = documents
            }
            guard try source.isPaused(series: summary.series) == summary.paused
            else { throw Access.stale }
            if summary.paused {
                try source.verifyCheckout()
            } else {
                guard try source.seriesIdentity(series: summary.series) == summary.seriesIdentity
                else { throw Access.stale }
            }
        }
    }

    private func answerDigests(
        _ state: LibraryState,
        inventory: [ReviewSummary],
    ) throws -> [String: String] {
        var digests: [String: String] = [:]
        for review in inventory {
            let agent = state.registrations[review.series].flatMap { registration -> ReviewAgent? in
                guard registration.id == review.id else { return nil }
                return model?.route(series: review.series, identity: registration.identity)?
                    .publicAgent
            }
            digests[review.id] = try (state.answers[review.id] ?? AnswerLedger())
                .fingerprint(agent: agent)
        }
        return digests
    }

    func publish(_ proposed: LibraryState, inventory: [ReviewSummary]) throws {
        var next = proposed
        let digests = try answerDigests(proposed, inventory: inventory)
        next.inventory.observe(inventory, drafts: proposed.drafts, answers: digests)
        let plans = next.inventory.history.last?.cursor != state.inventory.history.last?.cursor
        let progress = next.progress?.version != state.progress?.version
        let pulls = next.pulls?.version != state.pulls?.version
        try store.save(next)
        summaries = inventory
        if plans {
            currentVersions.plans = UUID()
        }
        if progress {
            currentVersions.progress = UUID()
        }
        if pulls {
            currentVersions.pulls = UUID()
        }
        notify(changed: plans || progress || pulls, resource: .inbox)
    }

    var hasSubscribers: Bool {
        !subscriptions.isEmpty
    }

    private var currentVersions = ReviewVersions()

    func versions(token: String) async throws -> ReviewVersions {
        _ = try authorize(token)
        if needsReconciliation() {
            try await reconcilePlans()
            _ = try authorize(token)
            guard !needsReconciliation() else { throw Access.stale }
        }
        return currentVersions
    }

    enum Change {
        case pulls
        case progress
        case rules
        case inbox
    }

    func notify(changed: Bool, resource: Change) {
        // The socket is only a wakeup. A version read after a missed wakeup
        // returns the same invalidations without a per-client event log.
        if changed {
            currentVersions.inbox = UUID()
            switch resource {
                case .pulls: currentVersions.pulls = UUID()
                case .progress: currentVersions.progress = UUID()
                case .rules: currentVersions.rules = UUID()
                case .inbox: break
            }
        }
        for subscription in subscriptions.values {
            if !state.grants.contains(where: { $0.id == subscription.grantID }) {
                subscription.continuation.finish()
            } else if changed {
                wake(subscription.continuation)
            }
        }
    }

    func redeem(_ request: ReviewPairRequest, on route: PairingRoute) throws -> ReviewPairReceipt {
        guard listening, !stopped else { throw Access.unavailable }
        // Consume before saving, with no suspension on the library executor.
        // A failed save or lost response requires a fresh code.
        guard pairing.consume(request, on: route, now: .now) else { throw Access.unauthorized }
        let token = secret()
        var next = state
        let grant = DeviceGrant(
            id: UUID().uuidString,
            tokenHash: digest(Data(token.utf8)),
            deviceName: request.deviceName.trimmingCharacters(in: .whitespacesAndNewlines),
            pairedAt: Date(),
        )
        next.grants.append(grant)
        try store.save(next)
        return ReviewPairReceipt(
            token: token,
            generation: ReviewGeneration(service: store.service, device: grant.device),
        )
    }

    func authorize(_ token: String) throws -> DeviceGrant {
        guard listening, !stopped else { throw Access.unavailable }
        let hash = digest(Data(token.utf8))
        if state.revokedTokenHashes.contains(hash) {
            throw Access.revoked
        }
        guard let grant = state.grants.first(where: { $0.tokenHash == hash })
        else { throw Access.unauthorized }
        return grant
    }

    func closeSubscriptions(grantID: String) {
        for subscription in subscriptions.values where subscription.grantID == grantID {
            subscription.continuation.finish()
        }
    }

    func subscribe(token: String, generation: ReviewGeneration?) throws -> AsyncStream<Void> {
        try authorize(token, generation: generation)
        return try subscribe(token: token)
    }

    func subscribe(token: String) throws -> AsyncStream<Void> {
        let grant = try authorize(token)
        let id = UUID()
        let (stream, continuation) = AsyncStream<Void>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        continuation
            .onTermination = { [weak self] _ in Task { await self?.removeSubscription(id) } }
        subscriptions[id] = Subscription(grantID: grant.id, continuation: continuation)
        // A pull or transport ping can race registration after HTTP upgrade.
        // Force one catch-up once future hints are guaranteed to be enqueued.
        wake(continuation)
        return stream
    }

    private func wake(_ continuation: AsyncStream<Void>.Continuation) {
        // Replacing a buffered hint does not schedule an additional read.
        if case .enqueued = continuation.yield() {
            diagnostics.record(.hintQueued, .zero)
        }
    }

    private func removeSubscription(_ id: UUID) {
        subscriptions[id] = nil
    }

    func changes(token: String, since: String?) async throws -> ReviewChanges {
        try await changes(token: token, since: since, refresh: true)
    }

    func changes(token: String, since: String?, refresh: Bool) async throws -> ReviewChanges {
        _ = try authorize(token)
        if refresh || needsReconciliation() {
            try await reconcilePlans()
            _ = try authorize(token)
            guard !needsReconciliation() else { throw Access.stale }
        }
        return try state.inventory.changes(since: since)
    }

    @discardableResult
    func selected(_ id: String, token: String) throws -> String {
        _ = try authorize(token)
        guard let (key, registration) = state.registrations.first(where: { $0.value.id == id })
        else {
            throw Access.missing
        }
        let (source, series) = try plan(key)
        let documents = source.documents
        if try documents.isPaused(series: series) {
            throw DiscussionError.damaged(PlanLibrary.pausedMessage)
        }
        let identity: String
        do { identity = try documents.seriesIdentity(series: series) }
        catch {
            throw DiscussionError
                .damaged(
                    "Cannot verify the checkout and branch. Keep unsent text and reopen the intended branch.",
                )
        }
        guard identity == registration.identity else { throw Access.missing }
        return key
    }

    func discussion(id: String, token: String, revision: String?) throws -> ReviewDiscussion {
        let (source, series) = try plan(selected(id, token: token))
        let documents = source.documents

        var result = try documents.discussion(series: series, revision: revision)
        _ = try selected(id, token: token)
        result.captureOrder = nextDiscussionOrder()
        return result
    }

    private struct UnconfirmedDiscussionSave: Error {
        let cause: any Error
    }

    func apply(
        id: String,
        token: String,
        mutation: DiscussionMutation,
    ) throws -> DiscussionReceipt {
        let (source, series) = try plan(selected(id, token: token))
        let documents = source.documents

        // Named proposals take the same series lock as apply. Check before
        // locking, but enforce the binding only for a new event. An authorized
        // retry can recover its existing Git receipt after the PR is unbound.
        let association = Result {
            if let association = mutation.association {
                try checkAssociation(association, reviewID: id, token: token)
            }
        }
        var next = state
        if case let .post(_, _, _, draftID, versionID, _, _) = mutation.action {
            try next.drafts[id, default: PrivateDrafts()].apply(.remove(
                draftID: draftID,
                versionID: versionID,
            ))
        }
        let permission: ((ReviewScope, String, DiscussionEvent) throws -> Void)? = switch mutation
            .action
        {
            case .post(_, _, .immediate, _, _, _, _), .transfer(_, _, _, _, .immediate):
                { scope, recordID, event in
                    try self.permit(
                        id: id,
                        token: token,
                        mutation: mutation,
                        discussion: scope.discussion,
                        recordID: recordID,
                        event: event,
                    )
                }
            case .post(_, _, .batch, _, _, _, _), .transfer(_, _, _, _, .batch),
                 .reply, .cancel, .startEdit, .reconcile, .resolve, .reopen, .reattach,
                 .guide, .adopt, .decline, .withdraw, .queueEdit, .evidence: nil
        }
        let receipt = try documents.apply(
            series: series,
            mutation: mutation,
            actor: DiscussionCommand.owner,
            admit: {
                if case .failure = association {
                    throw DiscussionError.conflict(
                        "The PR no longer verifies this plan. Keep your text and reopen the review before sending.",
                    )
                }
                if permission != nil, self.model == nil {
                    throw DiscussionError
                        .invalid("Ask Now is disabled on this Mac. Choose Add to Batch.")
                }
            },
            beforeInstall: permission,
            authorize: { _ = try self.selected(id, token: token) },
        )
        // The verified checkout event remains the receipt after a crash. A
        // retry can recover it even if this checkpoint or response is lost.
        next.answers = state.answers
        do {
            try refresh(proposed: next)
        } catch {
            // The client treats a conflict as proof it can withdraw this send.
            // A failed scan after installation cannot establish that. Preserve
            // the cause internally and let the client retry the same operation.
            throw UnconfirmedDiscussionSave(cause: error)
        }
        try selected(id, token: token)
        return receipt
    }

    func clearance(id: String, token: String) throws -> ReviewClearance {
        let (source, series) = try plan(selected(id, token: token))
        let installation = source.installation

        let report = try ClearanceReports.read(
            checkout: installation.checkout,
            home: installation.home,
            series: series,
        )
        try selected(id, token: token)
        return report
    }

    func batch(id: String, token: String, requests: [String]) throws -> ReviewBatch {
        let (source, series) = try plan(selected(id, token: token))
        let installation = source.installation
        let documents = source.documents

        let tree = ReviewTree(checkout: installation.checkout, series: series)
        let preview = try tree.previewBatch(library: documents, requestIDs: requests)
        try selected(id, token: token)
        return preview
    }

    func drafts(id: String, token: String) throws -> [ReviewDraft] {
        try selected(id, token: token)
        return state.drafts[id]?.drafts ?? []
    }

    func apply(id: String, token: String, change: ReviewDraftChange) throws -> [ReviewDraft] {
        try selected(id, token: token)
        var next = state
        try next.drafts[id, default: PrivateDrafts()].apply(change)
        try selected(id, token: token)
        try publish(next, inventory: summaries)
        return try drafts(id: id, token: token)
    }

    func history(id: String, token: String, digest: String?, after: String?) throws -> HistoryPage {
        let (source, series) = try plan(selected(id, token: token))
        let documents = source.documents

        guard after == nil || digest != nil else { throw Access.invalid }
        let history = try documents.reviewHistory(series: series)
        if let digest, history.digest != digest {
            throw Access.stale
        }
        _ = try selected(id, token: token)
        return try HistoryPage(history.revisions, after: after)
    }

    func snapshot(series key: String, revision: String?) throws -> SeriesSnapshot {
        let (source, series) = try plan(key)
        let documents = source.documents
        guard let revision else { return try documents.read(series: series) }
        do { return try documents.read(series: series, revision: revision) }
        catch { throw Access.missing }
    }

    private func read(
        id: String,
        revision: String?,
        digest: String,
        token: String,
    ) throws -> SeriesSnapshot {
        let series = try selected(id, token: token)
        let snapshot = try snapshot(series: series, revision: revision)
        _ = try selected(id, token: token)
        guard snapshot.content.digest == digest else { throw Access.stale }
        return snapshot
    }

    func content(
        id: String,
        revision: String?,
        digest: String,
        token: String,
    ) throws -> ReviewContent {
        try read(id: id, revision: revision, digest: digest, token: token).content
    }

    func asset(
        id: String,
        assetID: String,
        revision: String?,
        digest: String,
        token: String,
    ) async throws -> Asset {
        let snapshot = try read(id: id, revision: revision, digest: digest, token: token)
        guard let metadata = snapshot.content.assets.first(where: { $0.id == assetID }),
              let data = snapshot.assets[assetID],
              data.count <= 16 * 1024 * 1024 else { throw Access.missing }
        let result = try await preview(data, metadata: metadata)
        _ = try read(id: id, revision: revision, digest: digest, token: token)
        return result
    }

    func evidence(id: String, token: String, digest: String) async throws -> Asset {
        let series = try selected(id, token: token)
        let metadata = try evidenceMetadata(series: series, digest: digest)
        let (source, name) = try plan(series)
        let bytes = try source.documents.discussionEvidence(series: name, digest: digest)
        guard bytes.count == metadata.byteCount, bytes.count <= 16 * 1024 * 1024
        else { throw Access.missing }
        let result = try await preview(bytes, metadata: metadata)
        _ = try selected(id, token: token)
        guard try evidenceMetadata(series: series, digest: digest) == metadata
        else { throw Access.stale }
        return result
    }

    private func evidenceMetadata(series: String, digest: String) throws -> ReviewAsset {
        // Only a verified event can expose an image. Interrupted writes may
        // leave unreferenced bytes in review/evidence.
        let (source, name) = try plan(series)
        let snapshot = try source.documents.discussion(series: name)
        let events = snapshot.threads.flatMap(\.events) + snapshot.guidance.flatMap(\.events)
        guard let asset = events.compactMap({ $0.context?.asset })
            .first(where: { $0.digest == digest })
        else { throw Access.missing }
        return asset
    }

    func preview(_ data: Data, metadata: ReviewAsset) async throws -> Asset {
        switch metadata.mediaType {
            case "image/png", "image/jpeg", "image/gif", "image/webp", "image/heic":
                try Raster.validate(data, mediaType: metadata.mediaType)
                return Asset(bytes: data, mediaType: metadata.mediaType)
            case "text/vnd.mermaid", "image/svg+xml":
                let bytes = try await FigureRenderer.png(data, mediaType: metadata.mediaType)
                return Asset(bytes: bytes, mediaType: "image/png")
            default:
                throw Access.unsupported
        }
    }

    func perform(_ command: LocalCommand) async throws -> Data {
        guard hosting || state.port != 0
        else { throw HostProblem("No successful registration. Start ./mr-review serve first.") }
        guard !stopped,
              !hosting || listening
        else { throw HostProblem("Service starting or stopping. Retry shortly.") }
        switch command {
            case .status, .adminStatus, .storage, .cleanup, .devices, .revoke, .maintenance: break
            case let .catalog(action) where !action.needsScan: break
            default:
                try await reconcilePlans()
                guard !stopped, !needsReconciliation() else { throw Access.stale }
        }
        switch command {
            case let .worktree(action): return try performWorktree(action)
            case let .maintenance(action, worktree):
                let result = try action.perform(checkout(id: worktree).documents)
                if case .status = action {
                    return result
                }
                try refresh()
                return result
            case let .catalog(action): return try await performCatalog(action)
            case .storage:
                guard listening else { throw Access.unavailable }
                return try await storageInventory()
            case let .cleanup(previewID):
                guard listening else { throw Access.unavailable }
                try await cleanStorage(previewID: previewID)
                return try await storageInventory()
            case .adminStatus:
                guard listening else { throw Access.unavailable }
                let repositories = enabledSources.map { enabled in
                    let source = enabled.source
                    let observation = pullObservations[source.registration]
                    let checkedAt = observation?.latest == nil ? nil : observation?.checked
                    return AdminStatus.Repository(
                        name: source.name,
                        checkedAt: checkedAt?.ISO8601Format(),
                        hasIssue: denied(source) || observation?.latest?.issue != nil,
                    )
                }
                return try JSONEncoder().encode(AdminStatus(
                    processID: ProcessInfo.processInfo.processIdentifier,
                    ready: !stale,
                    api: ReviewBuild.id,
                    planCount: summaries.count,
                    port: state.port,
                    tailscaleAddress: remote?.address,
                    reconciledAt: lastRefresh?.ISO8601Format(),
                    repositories: repositories,
                ))
            case .status:
                let status = listening ?
                    (stale ? "degraded (checkout reconciliation failed, retrying)" : "ready") : "stopped"
                let route = remote.map { " · Serve \($0.address)" } ?? ""
                return Data(
                    "\(status) · API \(ReviewBuild.id) · \(summaries.count) plans · port \(state.port)\(route) · reconciled \(lastRefresh?.ISO8601Format() ?? "never")"
                        .utf8,
                )
            case .list:
                return try JSONEncoder().encode(summaries)
            case let .read(series, worktree):
                let source = try checkout(id: worktree)
                guard let registration = state.registrations[source.key(series)],
                      try source.documents.seriesIdentity(series: series) == registration.identity
                else { throw Access.missing }
                let snapshot = try source.documents.read(series: series)
                return try JSONEncoder().encode(LocalRead(
                    content: snapshot.content,
                    inputs: snapshot.inputs.mapValues(digest),
                ))
            case let .pair(local):
                guard listening
                else { throw HostProblem("Start the service before issuing a pairing code.") }
                let server: ReviewServer = if !local, let remote {
                    remote
                } else {
                    try ReviewServer(
                        endpoint: URL(string: "https://127.0.0.1:\(state.port)")!,
                        fingerprint: fingerprint,
                    )
                }
                let offer = pairing.issue(for: server, now: .now)
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.withoutEscapingSlashes]
                return try encoder.encode(offer)
            case .devices:
                return try JSONEncoder().encode(state.grants.map { DeviceSummary(
                    id: $0.id,
                    deviceName: $0.deviceName,
                    pairedAt: $0.pairedAt.ISO8601Format(),
                    lastSeen: $0.observation?.lastSeen.ISO8601Format(),
                    api: $0.observation?.api,
                    appBuild: $0.observation?.appBuild,
                    platform: $0.observation?.platform,
                ) })
            case let .revoke(id):
                var next = state
                guard let index = next.grants.firstIndex(where: { $0.id == id })
                else { throw Access.missing }
                let retired = next.grants.remove(at: index)
                next.revokedTokenHashes.insert(retired.tokenHash)
                for (review, ledger) in next.answers {
                    for (assignment, permission) in ledger.permissions
                        where permission.grantID == id && permission.active
                    {
                        next.answers[review]?.permissions[assignment]?.finish(.cancelled)
                    }
                }
                try publish(next, inventory: summaries)
                scheduleAnswer()
                return Data("Device revoked.".utf8)
            case let .link(path, section, revision, from, thread, note, worktree):
                let url = try planLink(
                    path: path,
                    worktree: worktree,
                    section: section,
                    revision: revision,
                    from: from,
                    thread: thread,
                    note: note,
                )
                return Data(url.absoluteString.utf8)
        }
    }

    func planLink(
        path: String,
        worktree: UUID? = nil,
        section: String?,
        revision: String?,
        from: String?,
        thread: String?,
        note: String?,
    ) throws -> URL {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count >= 3, parts[0] == "Plans" else { throw Access.invalid }
        let series = String(parts[1])
        let source = try checkout(id: worktree)
        let key = source.key(series)
        let documents = try plan(key).source.documents
        guard let registration = state.registrations[key] else { throw Access.missing }
        if let from, from == revision {
            throw Access.invalid
        }
        if thread != nil || note != nil {
            guard thread == nil || note == nil else { throw Access.invalid }
            let discussion = try documents.discussion(series: series, revision: revision)
            if let thread, !discussion.threads.contains(where: { $0.id == thread }) {
                throw Access.missing
            }
            if let note, !discussion.guidance.contains(where: { $0.id == note }) {
                throw Access.missing
            }
        }
        let previous = try from.map { try snapshot(series: key, revision: $0).content }
        let content = try snapshot(series: key, revision: revision).content
        let logicalPath = parts.dropFirst(2).joined(separator: "/")
        // A deletion has a page only on the earlier side of a comparison.
        let target = content.pages.first { $0.path == logicalPath }
            ?? previous?.pages.first { $0.path == logicalPath }
        guard try documents.seriesIdentity(series: series) == registration.identity,
              let page = target,
              section == nil || page.blocks.contains(where: { $0.anchor == section })
        else { throw Access.missing }
        let link = ReviewDestination(
            reviewID: registration.id,
            pageID: page.id,
            section: section,
            digest: revision == nil ? content.digest : nil,
            revision: revision,
            from: from,
            thread: thread,
            note: note,
        )
        guard ReviewDestination(url: link.url) == link else { throw Access.invalid }
        return link.url
    }
}

private struct LocalRead: Encodable {
    let content: ReviewContent
    let inputs: [String: String]
}

private struct AdminStatus: Encodable {
    struct Repository: Encodable {
        let name: String
        let checkedAt: String?
        let hasIssue: Bool
    }

    let processID: Int32
    let ready: Bool
    let api: String
    let planCount: Int
    let port: Int
    let tailscaleAddress: String?
    let reconciledAt: String?
    let repositories: [Repository]
}

private struct DeviceSummary: Encodable {
    let id: String
    let deviceName: String
    let pairedAt: String
    let lastSeen: String?
    let api: String?
    let appBuild: String?
    let platform: String?
}
