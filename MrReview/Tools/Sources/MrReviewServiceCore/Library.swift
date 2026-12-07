import Foundation
import MrReviewAPI
import MrReviewDocuments
import MrReviewRender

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
    let documents: PlanLibrary
    let store: Checkpoints
    let model: (any AnswerModel)?
    var runningAnswer: RunningAnswer?
    private let installation: Installation
    private let fingerprint: String
    private(set) var summaries: [ReviewSummary] = []
    private var subscriptions: [UUID: Subscription] = [:]
    private var lastRefresh: Date?
    private let hosting: Bool
    private(set) var listening = false
    private var stale = false
    private var stopped = false
    var state: LibraryState {
        store.current
    }

    init(
        installation: Installation,
        identity: Identity,
        initialPort: Int?,
        diagnostics: Diagnostics = .system,
        model: (any AnswerModel)? = nil,
    ) throws {
        self.diagnostics = diagnostics
        self.model = model
        self.installation = installation
        hosting = initialPort != nil
        documents = try PlanLibrary(root: installation.checkout)
        store = try Checkpoints(
            url: installation.store,
            checkout: documents.checkoutIdentity + ":" + identity.fingerprint,
            initialPort: initialPort,
        )
        fingerprint = identity.fingerprint
    }

    func start(port: Int) throws {
        var next = state
        next.port = port
        try store.save(next)
        listening = true
        try refresh()
    }

    var isStopped: Bool {
        stopped
    }

    func shutdown() {
        stopped = true
        runningAnswer?.task.cancel()
        for subscription in subscriptions.values {
            subscription.continuation.finish()
        }
        subscriptions.removeAll()
    }

    func refresh() throws {
        try refresh(proposed: state)
    }

    private func refresh(proposed: LibraryState) throws {
        guard !stopped else { throw Access.unavailable }
        let started = ContinuousClock.now
        stale = true
        var next = proposed
        var registrations: [String: Registration] = [:]
        var inventory: [ReviewSummary] = []
        let listings: [String: SeriesListing]
        do {
            listings = try documents.scan()
        } catch {
            // A branch change can stop the scan before normal reconciliation.
            // Stop any current turn as soon as its checkout becomes uncertain.
            runningAnswer?.task.cancel()
            throw error
        }
        for (series, listing) in listings.sorted(by: { $0.key < $1.key }) {
            let registration: Registration = if let old = state.registrations[series],
                                                old.identity == listing.identity
            {
                old
            } else {
                Registration(identity: listing.identity, id: UUID().uuidString)
            }
            registrations[series] = registration
            let history: ValidatedHistory?
            do {
                history = try documents.reviewHistory(series: series)
            } catch {
                // If even the directory is unreadable keep the draft available.
                history = nil
            }
            let discussion: ReviewDiscussion?
            do { discussion = try documents.discussionSummary(series: series) }
            catch {
                // A damaged conversation cannot certify that all work is done.
                // Preserve access to the readable plan and surface uncertainty.
                discussion = nil
            }
            guard try documents.seriesIdentity(series: series) == listing.identity
            else { throw Access.stale }
            inventory.append(ReviewSummary(
                id: registration.id,
                title: listing.content?.pages.first?.title ?? series,
                series: series,
                digest: listing.content?.digest ?? "",
                issue: listing.content == nil ? "Plan unavailable" : listing.content?.issues.first,
                historyDigest: history?.digest,
                historyIssue: history == nil ?
                    "History unavailable. Run mr-review check on this series." : history?.issue,
                discussionDigest: discussion?.digest,
                guidanceDigest: discussion?.guidanceDigest,
                discussionIssue: discussion == nil ?
                    "Discussion unavailable. Inspect this series before continuing." : discussion?
                    .issues.first,
                seriesIdentity: listing.identity,
                clearanceDigest: ClearanceReports.digest(
                    home: installation.home,
                    series: series,
                    registration: listing.identity,
                ),
            ).inventoryEntry)
        }
        next.registrations = registrations
        if listening {
            reconcileAnswers(&next)
        }
        try publish(next, inventory: inventory)
        scheduleAnswer()
        lastRefresh = Date()
        stale = false
        diagnostics.record(.reconciled, started.duration(to: .now))
    }

    private func answerDigests(
        _ state: LibraryState,
        inventory: [ReviewSummary],
    ) throws -> [String: String] {
        var digests: [String: String] = [:]
        for review in inventory {
            let agent = state.registrations[review.series].flatMap {
                model?.route(series: review.series, identity: $0.identity)?.publicAgent
            }
            digests[review.id] = try (state.answers[review.id] ?? AnswerLedger())
                .fingerprint(agent: agent)
        }
        return digests
    }

    func publish(_ proposed: LibraryState, inventory: [ReviewSummary]) throws {
        var next = proposed
        let digests = try answerDigests(proposed, inventory: inventory)
        for index in next.grants.indices {
            next.grants[index].observe(inventory, drafts: proposed.drafts, answers: digests)
        }
        let previous = state.grants
        try store.save(next)
        summaries = inventory
        for subscription in subscriptions.values {
            let before = previous.first { $0.id == subscription.grantID }?.history.last?.cursor
            let after = next.grants.first { $0.id == subscription.grantID }?.history.last?.cursor
            if before != after {
                subscription.continuation.yield()
            }
        }
    }

    func authorize(_ token: String) throws -> DeviceGrant {
        guard listening, !stopped else { throw Access.unavailable }
        let hash = digest(Data(token.utf8))
        guard let grant = state.grants.first(where: { $0.tokenHash == hash })
        else { throw Access.revoked }
        return grant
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
        continuation.yield()
        return stream
    }

    private func removeSubscription(_ id: UUID) {
        subscriptions[id] = nil
    }

    func changes(token: String, since: String?) throws -> ReviewChanges {
        _ = try authorize(token)
        try refresh()
        return try authorize(token).changes(since: since)
    }

    private func selected(_ id: String, token: String) throws -> String {
        guard try authorize(token).permits(id) else { throw Access.denied }
        guard let (series, registration) = state.registrations.first(where: { $0.value.id == id })
        else {
            throw Access.missing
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
        return series
    }

    @discardableResult
    func writable(_ id: String, token: String) throws -> String {
        guard try authorize(token).canWrite else { throw Access.denied }
        return try selected(id, token: token)
    }

    func discussion(id: String, token: String, revision: String?) throws -> ReviewDiscussion {
        let series = try selected(id, token: token)
        let result = try documents.discussion(series: series, revision: revision)
        _ = try selected(id, token: token)
        return result
    }

    func apply(
        id: String,
        token: String,
        mutation: DiscussionMutation,
    ) throws -> DiscussionReceipt {
        let series = try writable(id, token: token)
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
            default: nil
        }
        let receipt = try documents.apply(
            series: series,
            mutation: mutation,
            actor: DiscussionCommand.owner,
            admit: {
                if permission != nil, self.model == nil {
                    throw DiscussionError
                        .invalid("Ask Now is disabled on this Mac. Choose Add to Batch.")
                }
            },
            beforeInstall: permission,
            authorize: { _ = try self.writable(id, token: token) },
        )
        // The verified checkout event remains the receipt after a crash. A
        // retry can recover it even if this checkpoint or response is lost.
        next.answers = state.answers
        try refresh(proposed: next)
        try writable(id, token: token)
        return receipt
    }

    func clearance(id: String, token: String) throws -> ReviewClearance {
        let series = try writable(id, token: token)
        let report = try ClearanceReports.read(
            checkout: installation.checkout,
            home: installation.home,
            series: series,
        )
        try writable(id, token: token)
        return report
    }

    func batch(id: String, token: String, requests: [String]) throws -> ReviewBatch {
        let series = try writable(id, token: token)
        let tree = ReviewTree(checkout: installation.checkout, series: series)
        let preview = try tree.previewBatch(library: documents, requestIDs: requests)
        try writable(id, token: token)
        return preview
    }

    func drafts(id: String, token: String) throws -> [ReviewDraft] {
        try writable(id, token: token)
        return state.drafts[id]?.drafts ?? []
    }

    func apply(id: String, token: String, change: ReviewDraftChange) throws -> [ReviewDraft] {
        try writable(id, token: token)
        var next = state
        try next.drafts[id, default: PrivateDrafts()].apply(change)
        try writable(id, token: token)
        try publish(next, inventory: summaries)
        return try drafts(id: id, token: token)
    }

    func history(id: String, token: String, digest: String?, after: String?) throws -> HistoryPage {
        let series = try selected(id, token: token)
        guard after == nil || digest != nil else { throw Access.invalid }
        let history = try documents.reviewHistory(series: series)
        if let digest, history.digest != digest {
            throw Access.stale
        }
        _ = try selected(id, token: token)
        return try HistoryPage(history.revisions, after: after)
    }

    private func snapshot(series: String, revision: String?) throws -> SeriesSnapshot {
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
        let bytes = try documents.discussionEvidence(series: series, digest: digest)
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
        let snapshot = try documents.discussion(series: series)
        let events = snapshot.threads.flatMap(\.events) + snapshot.guidance.flatMap(\.events)
        guard let asset = events.compactMap({ $0.context?.asset })
            .first(where: { $0.digest == digest })
        else { throw Access.missing }
        return asset
    }

    private func preview(_ data: Data, metadata: ReviewAsset) async throws -> Asset {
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

    func perform(_ command: LocalCommand) throws -> Data {
        guard hosting || state.port != 0
        else { throw HostProblem("No successful registration. Start ./mr-review serve first.") }
        guard !stopped,
              !hosting || listening
        else { throw HostProblem("Service starting or stopping. Retry shortly.") }
        switch command {
            case .status, .grants, .revoke: break
            default: try refresh()
        }
        switch command {
            case .status:
                let status = listening ?
                    (stale ? "degraded (checkout reconciliation failed, retrying)" : "ready") : "stopped"
                return Data(
                    "\(status) · build \(ReviewBuild.id) · \(summaries.count) plans · port \(state.port) · reconciled \(lastRefresh?.ISO8601Format() ?? "never")"
                        .utf8,
                )
            case .list:
                return try JSONEncoder().encode(summaries)
            case let .read(series):
                guard state.registrations[series] != nil else { throw Access.missing }
                let snapshot = try documents.read(series: series)
                return try JSONEncoder().encode(LocalRead(
                    content: snapshot.content,
                    inputs: snapshot.inputs.mapValues(digest),
                ))
            case let .pair(series, write):
                guard listening
                else { throw HostProblem("Start the service before issuing a pairing code.") }
                let id = series.flatMap { state.registrations[$0]?.id }
                guard series == nil || id != nil else { throw Access.missing }
                let token = secret()
                var grant = DeviceGrant(
                    id: UUID().uuidString,
                    tokenHash: digest(Data(token.utf8)),
                    reviewID: id,
                    canWrite: write,
                )
                try grant.observe(
                    summaries,
                    drafts: state.drafts,
                    answers: answerDigests(state, inventory: summaries),
                )
                var next = state
                next.grants.append(grant)
                try store.save(next)
                let endpoint = URL(string: "https://127.0.0.1:\(state.port)")!
                return try JSONEncoder().encode(ReviewPairing(
                    endpoint: endpoint,
                    fingerprint: fingerprint,
                    token: token,
                    canWrite: write,
                ))
            case .grants:
                return try JSONEncoder().encode(state.grants.map { GrantSummary(
                    id: $0.id,
                    reviewID: $0.reviewID,
                    canWrite: $0.canWrite,
                ) })
            case let .revoke(id):
                var next = state
                guard next.grants.contains(where: { $0.id == id }) else { throw Access.missing }
                next.grants.removeAll { $0.id == id }
                for (review, ledger) in next.answers {
                    for (assignment, permission) in ledger.permissions
                        where permission.grantID == id && permission.active
                    {
                        next.answers[review]?.permissions[assignment]?.finish(.cancelled)
                    }
                }
                try publish(next, inventory: summaries)
                scheduleAnswer()
                for subscription in subscriptions.values
                    where subscription.grantID == id
                {
                    subscription.continuation.finish()
                }
                return Data("Grant revoked.".utf8)
            case let .link(path, section, revision, from, thread, note):
                let parts = path.split(separator: "/", omittingEmptySubsequences: false)
                guard parts.count >= 3, parts[0] == "Plans" else { throw Access.invalid }
                let series = String(parts[1])
                guard let registration = state.registrations[series] else { throw Access.missing }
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
                let previous = try from.map { try snapshot(series: series, revision: $0).content }
                let content = try snapshot(series: series, revision: revision).content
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
                return Data(link.url.absoluteString.utf8)
        }
    }
}

private struct LocalRead: Encodable {
    let content: ReviewContent
    let inputs: [String: String]
}

private struct GrantSummary: Encodable {
    let id: String
    let reviewID: String?
    let canWrite: Bool
}
