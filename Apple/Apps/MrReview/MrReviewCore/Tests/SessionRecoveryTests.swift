import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Synchronization
import Testing

private final class TestVault: PairingVault {
    private let value = Mutex<ReviewPairing?>(nil)
    func load() -> ReviewPairing? {
        value.withLock { $0 }
    }

    let locked = Mutex(false)

    func replace(with newValue: ReviewPairing?) throws {
        if locked.withLock({ $0 }) {
            throw ReviewClientError.keychain(-25308)
        }
        value.withLock { $0 = newValue }
    }
}

private actor Script: ReviewTransport {
    private var replacements = [Result<ReviewGeneration, ReviewClientError>]()

    func onRecovery(_ result: Result<ReviewGeneration, ReviewClientError>) {
        replacements.append(result)
    }

    func recoverGeneration() throws -> ReviewGeneration {
        guard !replacements.isEmpty else { throw ReviewClientError.invalidResponse }
        return try replacements.removeFirst().get()
    }

    private var stamps: ReviewVersions?
    private(set) var inboxReads = 0
    private(set) var versionReads = 0
    private(set) var indexedReads = 0
    func publish(_ value: ReviewVersions) {
        stamps = value
    }

    func versions() throws -> ReviewVersions? {
        versionReads += 1
        return stamps
    }

    func indexedChanges(since cursor: String?) async throws -> ReviewChanges {
        indexedReads += 1
        return try await changes(since: cursor)
    }

    var source: PullRepository?
    func enable(_ value: PullRepository) {
        source = value
    }

    private var deniedSource: PullRepository?
    func denyOpens(for source: PullRepository) {
        deniedSource = source
    }

    private func checkOpen(_ id: PullID) async throws {
        if deniedSource?.name.lowercased() == id.repository.lowercased() {
            await pauseIfRequested()
            throw ReviewClientError.server(403)
        }
    }

    private var comparison: PullReview?
    private(set) var patches = 0
    private(set) var syntaxReads = 0
    private(set) var documentReads = 0
    func publishPull(_ value: PullReview) {
        source = value.repository
        comparison = value
    }

    enum ViewerAvailability {
        case available(PullViewerIndex)
        case unreachable
        case denied
    }

    private var viewerManifest: Data?
    func publishViewerManifest(_ data: Data?) {
        viewerManifest = data
    }

    private var viewerAvailability = ViewerAvailability.unreachable
    func setViewers(_ availability: ViewerAvailability) {
        viewerAvailability = availability
    }

    private var failReminder = false
    func failNextReminder() {
        failReminder = true
    }

    private(set) var reminderAttempts = [UUID]()
    var allowInbox = false
    private var holdingInbox = false
    func holdNextInbox() {
        holdingInbox = true
        pauseNext()
    }

    private var refreshingInbox = false
    private var supportsOpenReceipts: Bool?
    private(set) var openReceipts: [InboxOpen] = []
    private var openFailure: ReviewClientError?

    func rejectNextOpen(_ error: ReviewClientError) {
        openFailure = error
    }

    func connectInbox(refreshing: Bool = false, supportsOpenReceipts: Bool? = nil) {
        refreshingInbox = refreshing
        self.supportsOpenReceipts = supportsOpenReceipts
        allowInbox = true
    }

    func dropInbox() {
        allowInbox = false
    }

    private var inventory: ProgressSnapshot?
    private var rejectProgress = false

    func publishProgress(_ value: ProgressSnapshot, reject: Bool) {
        inventory = value
        rejectProgress = reject
    }

    private var codeRead: Data?
    func returnCodeRead(_ value: Data) {
        codeRead = value
    }

    private var codeResults = [Result<Data, ReviewClientError>]()
    private(set) var codeAttempts = [CodeDraft]()
    func enqueueCode(_ result: Result<Data, ReviewClientError>) {
        codeResults.append(result)
    }

    private(set) var currentOpens = 0
    private(set) var progressAttempts = [UUID]()
    func pull(_ query: PullQuery) async throws -> Data {
        if let comparison {
            switch query {
                case .listings:
                    guard !offline else { throw URLError(.notConnectedToInternet) }
                    await pauseIfRequested()
                    return try JSONEncoder().encode([PullListing(
                        repository: comparison.repository,
                        pulls: [comparison.metadata
                            .summary],
                        issue: nil,
                        details: [comparison.metadata.summary.id.number: PullListDetails(
                            focus: [comparison.diff.id],
                        )],
                    )])
                case .viewer, .progress(.viewer):
                    guard let viewerManifest else { throw URLError(.notConnectedToInternet) }
                    return viewerManifest
                case .viewers:
                    switch viewerAvailability {
                        case let .available(index): return try JSONEncoder().encode(index)
                        case .unreachable: throw URLError(.notConnectedToInternet)
                        case .denied: throw ReviewClientError.server(403)
                    }
                case let .openCurrent(id):
                    currentOpens += 1
                    try await checkOpen(id)
                    return try JSONEncoder().encode(PullReviewStart(comparison))
                case let .open(id):
                    try await checkOpen(id)
                    return try JSONEncoder().encode(PullReviewStart(comparison))
                case let .pinned(target):
                    try await checkOpen(target.id)
                    return try JSONEncoder().encode(PullReviewStart(comparison))
                case let .files(request):
                    await pauseIfRequested()
                    return try JSONEncoder().encode(PullFilePage(
                        request: request,
                        manifest: comparison.diff.files,
                    ))
                case let .syntax(request):
                    syntaxReads += 1
                    let run = SyntaxRun(line: 1, start: 0, length: 3, kind: .keyword)
                    switch request {
                        case let .patch(_, context):
                            return try JSONEncoder().encode(SyntaxPatch(
                                old: [],
                                new: context == 0 ? [] : [run],
                            ))
                        case .snippet:
                            return try JSONEncoder().encode([run])
                        case .progress: break
                    }
                case let .document(read, side):
                    documentReads += 1
                    return try JSONEncoder().encode(PullMarkdown(
                        page: .init(id: read.fileID, path: "Guide.md", title: "Guide", blocks: []),
                        source: read.comparison + side.rawValue,
                        links: [:],
                        assets: ["diagram": "diagram.png"],
                    ))
                case let .documentAsset(read, side, id):
                    documentReads += 1
                    return Data((read.comparison + side.rawValue + id).utf8)
                case let .patch(read, _):
                    patches += 1
                    let file = try #require(comparison.diff.files.first { $0.id == read.fileID })
                    return try JSONEncoder().encode(PullPatch(file: file, lines: [], issue: nil))
                default: break
            }
        }
        if case let .inbox(request) = query {
            inboxReads += 1
            if case let .save(change) = request {
                reminderAttempts.append(change.id)
                if failReminder {
                    failReminder = false; throw ReviewClientError.server(503)
                }
            }
            if case let .opened(open) = request {
                openReceipts.append(open)
                if let openFailure {
                    self.openFailure = nil
                    throw openFailure
                }
            }
            guard allowInbox else { throw URLError(.notConnectedToInternet) }
            if holdingInbox {
                holdingInbox = false
                await pauseIfRequested()
            }
            return try JSONEncoder().encode(InboxPage(
                revision: "one",
                next: nil,
                rows: [],
                refreshed: .now,
                issues: [],
                emptySelection: false,
                refreshing: refreshingInbox,
                supportsOpenReceipts: supportsOpenReceipts,
            ))
        }
        if case .progress(.read) = query {
            guard let inventory, !offline else { throw URLError(.notConnectedToInternet) }
            await pauseIfRequested()
            return try JSONEncoder().encode(inventory)
        }
        if case let .progress(.write(write)) = query {
            progressAttempts.append(write.id)
            await pauseIfRequested()
            guard !offline else { throw URLError(.networkConnectionLost) }
            if inventory == nil, progressAttempts.count == 1 {
                throw ReviewClientError.server(503)
            }
            return try JSONEncoder().encode(ProgressReceipt(
                id: write.id,
                applied: write.action != .opened && !rejectProgress,
                version: UUID(),
            ))
        }
        if case let .code(_, operation) = query {
            if case .read = operation, let response = codeRead {
                codeRead = nil
                await pauseIfRequested()
                return response
            }
            await pauseIfRequested()
            if case let .save(draft) = operation {
                codeAttempts.append(draft)
                if !codeResults.isEmpty {
                    return try codeResults.removeFirst().get()
                }
            }
            throw URLError(.notConnectedToInternet)
        }
        if case .progress(.version) = query {
            return try JSONEncoder().encode(UUID())
        }
        if case .ruleVersion = query {
            return try JSONEncoder().encode(UUID())
        }
        guard case .sources = query else { throw ReviewClientError.unavailable }
        return try JSONEncoder().encode([source, deniedSource].compactMap(\.self))
    }

    var pages: [Result<ReviewChanges, ReviewClientError>] = []
    private(set) var cursors: [String?] = []
    private var pause = false
    // A retired pairing and its successor can both have a reply in flight.
    // Resume them in request order, one response at a time.
    private var suspended = [CheckedContinuation<Void, Never>]()
    private var started: CheckedContinuation<Void, Never>?

    func enqueue(_ page: ReviewChanges) {
        pages.append(.success(page))
    }

    func fail(_ error: ReviewClientError) {
        pages.append(.failure(error))
    }

    func pauseNext() {
        pause = true
    }

    func waitUntilPaused() async {
        if !pause, !suspended.isEmpty {
            return
        }
        await withCheckedContinuation { started = $0 }
    }

    func resume() {
        suspended.removeFirst().resume()
    }

    private var pairingFailure: ReviewClientError?
    func declinePairing(_ reason: ReviewClientError) {
        pairingFailure = reason
    }

    func redeem(server: ReviewServer, request: ReviewPairRequest) async throws -> ReviewPairing {
        await pauseIfRequested()
        if let pairingFailure {
            throw pairingFailure
        }
        guard request.code == "012345", request.deviceName == "Laptop" else {
            throw ReviewClientError.invalidCode
        }
        return ReviewPairing(
            server: server,
            token: String(repeating: "b", count: 64),
            generation: .init(service: UUID(), device: UUID()),
        )
    }

    private func pauseIfRequested() async {
        if pause {
            pause = false
            await withCheckedContinuation {
                suspended.append($0)
                started?.resume()
                started = nil
            }
        }
    }

    func changes(since cursor: String?) async throws -> ReviewChanges {
        cursors.append(cursor)
        guard !pages.isEmpty else { throw URLError(.notConnectedToInternet) }
        let result = pages.removeFirst()
        await pauseIfRequested()
        return try result.get()
    }

    private var sendFailure: ReviewClientError?
    func rejectSends(_ failure: ReviewClientError?) {
        sendFailure = failure
    }

    private var attempted: [String] = []
    private var accepted: Set<String> = []
    private var heldSend: DiscussionMutation.ID?

    func holdSend(_ mutation: DiscussionMutation) {
        heldSend = mutation.id
    }

    private var tips: [ReviewDraft] = []
    private var loseReceipt = false
    private var refusal = false
    func loseNextReceipt() {
        loseReceipt = true
    }

    func declineNext() {
        refusal = true
    }

    func attempts() -> [String] {
        attempted
    }

    private var planReadFailure: URLError?

    func failPlanReads(_ error: URLError) {
        planReadFailure = error
    }

    private func checkPlanConnection() throws {
        guard !offline else { throw URLError(.notConnectedToInternet) }
        if let planReadFailure {
            throw planReadFailure
        }
    }

    private var discussionPage = ReviewDiscussion(digest: "checked")

    func setDiscussion(_ value: ReviewDiscussion) {
        discussionPage = value
    }

    func discussion(reviewID _: String, revision _: String?) async throws -> ReviewDiscussion {
        try checkPlanConnection()
        let page = discussionPage
        await pauseIfRequested()
        return page
    }

    func evidence(reviewID _: String, digest _: String) async throws -> Data {
        Data()
    }

    func drafts(reviewID _: String, change: ReviewDraftChange?) async throws -> [ReviewDraft] {
        switch change {
            case let .save(draft):
                tips
                    .removeAll {
                        $0.versionID == draft.versionID || $0.versionID == draft.parentVersionID
                    }
                tips.append(draft)
            case let .remove(_, version): tips.removeAll { $0.versionID == version }
            case nil: break
        }
        return tips
    }

    func send(reviewID _: String, mutation: DiscussionMutation) async throws -> DiscussionReceipt {
        attempted.append(mutation.id)
        if heldSend == mutation.id {
            heldSend = nil
            pause = true
            await pauseIfRequested()
        }
        if let sendFailure {
            throw sendFailure
        }
        if refusal {
            refusal = false
            throw DiscussionError.conflict("Reopened")
        }
        let replay = !accepted.insert(mutation.id).inserted
        if loseReceipt {
            loseReceipt = false
            throw URLError(.networkConnectionLost)
        }
        return DiscussionReceipt(recordID: "thread", eventID: mutation.id, replayed: replay)
    }

    private var offline = false
    func takeOffline() {
        offline = true
    }

    func content(
        reviewID: String,
        digest: String,
        revision _: String?,
    ) async throws -> ReviewContent {
        try checkPlanConnection()
        return ReviewContent(
            digest: digest,
            pages: [.init(id: "page", path: "README.md", title: reviewID, blocks: [])],
            focus: [],
            assets: [],
        )
    }

    func image(
        reviewID _: String,
        digest: String,
        assetID _: String,
        revision _: String?,
    ) async throws -> Data {
        Data(digest.utf8)
    }

    private var revisions: [ReviewRevision] = []
    func publish(_ revisions: [ReviewRevision]) {
        self.revisions = revisions
    }

    func history(reviewID _: String, digest _: String) async throws -> [ReviewRevision] {
        guard !offline else { throw URLError(.notConnectedToInternet) }
        return revisions
    }

    func answers(
        reviewID _: String,
        retry _: ImmediateRetry?,
    ) async throws -> ImmediateAnswers {
        throw ReviewClientError
            .unavailable
    }

    func previewBatch(
        reviewID _: String,
        requestIDs _: [String],
    ) async throws -> ReviewBatch {
        throw ReviewClientError.unavailable
    }

    func clearance(reviewID _: String) async throws -> ReviewClearance {
        try checkPlanConnection()
        return ReviewClearance(
            checkedAt: "then",
            scope: "series",
            signOff: .init(status: "clear"),
            completion: .init(status: "clear"),
            publication: "Verified",
            evidence: [],
        )
    }

    nonisolated let subscriptions = AsyncStream<Void>
        .makeStream(bufferingPolicy: .bufferingNewest(1))

    func observe(_: @escaping @Sendable () async -> Void) async throws {
        subscriptions.continuation.yield(())
        throw URLError(.notConnectedToInternet)
    }
}

@MainActor
struct SessionRecoveryTests {
    private let first = ReviewSummary(id: "one", title: "First", series: "first", digest: "a")
    private let second = ReviewSummary(id: "two", title: "Second", series: "second", digest: "b")

    @Test(.timeLimit(
        .minutes(1),
    )) func typingSurvivesRestartWhileFirstPrivateSaveIsWaiting() async throws {
        try await withStore { url, _, _, script, session in
            let source = PullRepository(
                id: "r",
                name: "a/b",
                account: "owner",
                registration: UUID(),
            )
            await script.enable(source)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let scope = try #require(session.grant?.scope)
            let id = PullID(repository: source.name, number: 1)
            let summary = PullSummary(
                id: id,
                title: "PR",
                baseRef: "main",
                headRef: "topic",
                base: "b",
                head: "h",
                draft: false,
                state: "OPEN",
            )
            let review = PullReview(
                repository: source,
                metadata: PullMetadata(summary: summary, body: nil, stack: [], issue: nil),
                diff: PullDiff(id: "pin", base: "b", mergeBase: "b", head: "h", files: []),
                focus: [],
                plans: [],
            )
            let target = PullRead(
                id: id,
                registration: source.registration,
                comparison: "pin",
                fileID: "file",
            )
            let anchor = CodeAnchor(
                target: target,
                commit: "h",
                path: "file",
                side: nil,
                lines: nil,
                quote: "",
            )
            let first = CodeDraft(
                id: UUID(),
                version: UUID(),
                parent: nil,
                anchor: anchor,
                threadID: nil,
                body: "A",
                includesAgentText: false,
            )
            let second = CodeDraft(
                id: first.id,
                version: UUID(),
                parent: first.version,
                anchor: anchor,
                threadID: nil,
                body: "A complete question",
                includesAgentText: false,
            )
            await script.pauseNext()
            _ = try await session.changeCode(review, .save(first))
            await script.waitUntilPaused()
            let workspace = try await session.changeCode(review, .save(second))
            #expect(workspace.drafts == [second])
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            #expect(try await reopened.pendingCode(scope).last == second)
            await script.resume()
        }
    }

    private func reply(_ review: PullReview, body: String, parent: CodeDraft? = nil) -> CodeDraft {
        CodeDraft(
            id: parent?.id ?? UUID(),
            version: UUID(),
            parent: parent?.version,
            anchor: .init(
                target: .init(
                    id: review.metadata.summary.id,
                    registration: review.repository.registration,
                    comparison: review.diff.id,
                    fileID: "0",
                ),
                commit: review.diff.head,
                path: "0.swift",
                side: nil,
                lines: nil,
                quote: "",
            ),
            threadID: "thread",
            body: body,
            includesAgentText: false,
        )
    }

    @Test(.timeLimit(.minutes(1)))
    func replacementPairingSavesCodeBeforeTheRetiredReplyArrives() async throws {
        try await withStore { _, store, _, script, session in
            let review = fixture("head", registration: UUID())
            await script.enable(review.repository)
            let page = ReviewChanges(reviews: [], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let firstGrant = try #require(session.grant)
            let epoch = session.generation
            let old = reply(review, body: "Retired")
            try await store.queueCode(old, scope: firstGrant.scope)
            await script.pauseNext()
            let held = Task { try await session.drainCode(firstGrant, epoch: epoch) }
            await script.waitUntilPaused()

            try await session.disconnect()
            await script.enqueue(page)
            try await pair(session)
            let current = try #require(session.grant)
            let draft = reply(review, body: "Replacement")
            try await store.queueCode(draft, scope: current.scope)
            try await script.enqueueCode(.success(savedCode([draft])))
            try await session.drainCode(current, epoch: session.generation)
            #expect(try await session.unsentCodeText().isEmpty)

            try await script.enqueueCode(.success(savedCode([old])))
            await script.resume()
            await #expect(throws: ReviewClientError.superseded) { try await held.value }
            let cached = try await session.codeWorkspace(review)
            #expect(cached.drafts == [draft])
            #expect(cached.unsynced.isEmpty)
        }
    }

    @Test func ambiguousSaveHoldsEditsButRefusalAllowsCorrection() async throws {
        try await withStore { _, store, _, script, session in
            let review = fixture("head", registration: UUID())
            await script.enable(review.repository)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let grant = try #require(session.grant)
            let first = reply(review, body: "Original")
            let second = reply(review, body: "Correction", parent: first)
            try await store.queueCode(first, scope: grant.scope)
            try await store.queueCode(second, scope: grant.scope)
            await script.enqueueCode(.failure(.server(503)))
            try await session.drainCode(grant, epoch: session.generation)
            #expect(await script.codeAttempts == [first])
            #expect(session.refusal(for: first) == nil)
            #expect(try await store.pendingCode(grant.scope) == [first, second])

            let corrected = CodeDraft(
                id: second.id,
                version: second.version,
                parent: nil,
                anchor: second.anchor,
                threadID: second.threadID,
                body: second.body,
                includesAgentText: second.includesAgentText,
            )
            await script.enqueueCode(.failure(.changed))
            try await script.enqueueCode(.success(savedCode([corrected])))
            try await session.drainCode(grant, epoch: session.generation)
            #expect(await script.codeAttempts == [first, first, corrected])
            #expect(try await store.pendingCode(grant.scope).isEmpty)
            #expect(try await session.codeWorkspace(review).drafts == [corrected])
        }
    }

    private func savedCode(_ drafts: [CodeDraft]) throws -> Data {
        try JSONEncoder().encode(CodeWorkspace(
            drafts: drafts,
            origins: [],
            questions: [],
            feedback: nil,
            issue: nil,
            submissions: [],
            actions: [],
        ))
    }

    @Test(arguments: [false, true])
    func codeCacheFollowsCaptureOrderAcrossWindows(saveStartsFirst: Bool) async throws {
        try await withStore { _, store, _, script, session in
            let review = fixture("head", registration: UUID())
            await script.enable(review.repository)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let grant = try #require(session.grant)
            let draft = reply(review, body: "Keep this reply")
            try await store.queueCode(draft, scope: grant.scope)

            @MainActor func snapshot(_ drafts: [CodeDraft], _ sequence: UInt64) throws -> Data {
                var value = try JSONDecoder().decode(CodeWorkspace.self, from: savedCode(drafts))
                value.captureOrder = .init(launch: 1, sequence: sequence)
                return try JSONEncoder().encode(value)
            }
            try await script.returnCodeRead(snapshot([], 1))
            try await script.enqueueCode(.success(snapshot([draft], 2)))
            let epoch = session.generation
            await script.pauseNext()
            if saveStartsFirst {
                // Request order is not capture order. The mini handles the read
                // before it commits the already in-flight save.
                let save = Task { try await session.drainCode(grant, epoch: epoch) }
                await script.waitUntilPaused()
                _ = try await session.codeWorkspace(review)
                await script.resume()
                try await save.value
            } else {
                let read = Task { try await session.codeWorkspace(review) }
                await script.waitUntilPaused()
                try await session.drainCode(grant, epoch: epoch)
                await script.resume()
                #expect(try await read.value.drafts == [draft])
            }
            #expect(try await store.pendingCode(grant.scope).isEmpty)
            guard case let .offline(cached, error) = try await session.readDiscussion(review) else {
                Issue.record("Expected an offline fallback after the last live discussion read")
                return
            }
            #expect(error.code == .notConnectedToInternet)
            #expect(cached.issue == nil)
            #expect(cached.drafts == [draft])
            #expect(cached.unsynced.isEmpty)
            #expect(await script.codeAttempts == [draft])
        }
    }

    @Test func sharedDraftCacheKeepsAskDestinationsScopedToTheComparison() async throws {
        try await withStore { _, store, _, script, session in
            let review = fixture("first", registration: UUID())
            let other = fixture("other", registration: review.repository.registration)
            await script.enable(review.repository)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let scope = try #require(session.grant?.scope)
            let draft = reply(review, body: "Shared draft")
            let origin = CodeOrigin(id: "one", label: "First plan")
            var workspace = CodeWorkspace(
                drafts: [draft],
                origins: [origin],
                questions: [],
                feedback: nil,
                issue: nil,
                submissions: [],
                actions: [],
            )
            workspace.originComparison = review.diff.id
            try await script.returnCodeRead(JSONEncoder().encode(workspace))
            let original = try await session.codeWorkspace(review)
            #expect(original.origins == [origin])
            let saved = try await store.codeWorkspace(other.codeDestination, scope: scope)
            #expect(saved.drafts == [draft])
            #expect(saved.origins.isEmpty)
        }
    }

    @Test func latePlanDiscussionCannotUndoANewerLaunch() async throws {
        try await withStore { _, _, _, script, session in
            let review = ReviewSummary(id: "one", title: "Plan", series: "first", digest: "a")
            await script.enqueue(.init(reviews: [review], removed: [], cursor: "1", reset: true))
            try await pair(session)
            var old = ReviewDiscussion(digest: "old")
            old.captureOrder = .init(launch: 1, sequence: 80)
            await script.setDiscussion(old)
            await script.pauseNext()
            let read = Task { try await session.discussion("one") }
            await script.waitUntilPaused()
            var latest = ReviewDiscussion(digest: "latest")
            latest.captureOrder = .init(launch: 2, sequence: 1)
            await script.setDiscussion(latest)
            _ = try await session.discussion("one")
            await script.resume()
            #expect(try await read.value.digest == "latest")
            await script.takeOffline()
            #expect(try await session.discussion("one").digest == "latest")
        }
    }

    @Test func correctingARefusedEditReplacesTheSyncedParentAcrossRestart() async throws {
        try await withStore { url, store, vault, script, session in
            let review = fixture("head", registration: UUID())
            await script.enable(review.repository)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let grant = try #require(session.grant)
            let original = reply(review, body: "Synced")
            let refused = reply(review, body: "Declined", parent: original)
            let correction = reply(review, body: "Correction", parent: refused)
            let sibling = reply(review, body: "Other window", parent: refused)
            try await store.savePull(
                savedCode([original]),
                key: .code(review.metadata.summary.id.number),
                scope: grant.scope,
                registration: review.repository.registration,
            )
            for draft in [refused, correction, sibling] {
                try await store.queueCode(draft, scope: grant.scope)
            }
            await script.enqueueCode(.failure(.changed))
            await script.enqueueCode(.failure(.server(503)))
            try await session.drainCode(grant, epoch: session.generation)
            let attempts = await script.codeAttempts
            #expect(attempts.map(\.version) == [refused.version, correction.version])
            #expect(attempts.last?.parent == original.version)
            await session.shutdown()

            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let restored = ReviewSession(
                store: reopened,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restored.restore()
            let pending = try await reopened.pendingCode(grant.scope)
            #expect(pending.map(\.version) == [correction.version, sibling.version])
            #expect(pending.map(\.body) == [correction.body, sibling.body])
            #expect(pending.allSatisfy { $0.parent == original.version })
            #expect(try await restored.codeWorkspace(review).drafts == pending)

            let retry = try #require(attempts.last)
            try await script.enqueueCode(.success(savedCode([retry])))
            try await script.enqueueCode(.success(savedCode(pending)))
            let replacement = try #require(restored.grant)
            try await restored.drainCode(replacement, epoch: restored.generation)
            #expect(await script.codeAttempts == [refused, retry] + pending)
            #expect(try await reopened.pendingCode(grant.scope).isEmpty)
            #expect(try await restored.codeWorkspace(review).drafts == pending)
            await restored.shutdown()
        }
    }

    @Test func refusedAndOversizedLegacyDraftsRemainLocalUntilDiscarded() async throws {
        try await withStore { _, store, _, script, session in
            let review = fixture("head", registration: UUID())
            await script.enable(review.repository)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let grant = try #require(session.grant)
            let oversized = reply(review, body: String(repeating: "é", count: 30001))
            await #expect(throws: CodeDraftProblem.bodyTooLong) {
                try await session.changeCode(review, .save(oversized))
            }
            #expect(try await store.pendingCode(grant.scope).isEmpty)
            let invalid = reply(review, body: "Keep this")
            try await store.queueCode(oversized, scope: grant.scope)
            try await store.queueCode(invalid, scope: grant.scope)
            await script.enqueueCode(.failure(.server(400)))
            try await session.drainCode(grant, epoch: session.generation)
            try await session.drainCode(grant, epoch: session.generation)
            #expect(session.refusal(for: oversized) == .bodyTooLong)
            #expect(session.refusal(for: invalid) == .refused(.server(400)))
            #expect(await script.codeAttempts == [invalid])
            let value = try await session.changeCode(review, .discard(invalid.version))
            #expect(value.drafts == [oversized])
            #expect(value.unsynced == [oversized.version])
            #expect(try await store.pendingCode(grant.scope) == [oversized])
        }
    }

    @Test(arguments: [false, true])
    func discardingRefusedBranchesRemovesOnlyUnreferencedAncestors(concurrently: Bool) async throws {
        try await withStore { _, store, _, script, session in
            let review = fixture("head", registration: UUID())
            await script.enable(review.repository)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let grant = try #require(session.grant)
            let text = String(repeating: "x", count: 60001)
            let original = reply(review, body: text)
            let first = reply(review, body: text + "1", parent: original)
            let second = reply(review, body: text + "2", parent: original)
            for draft in [original, first, second] {
                try await store.queueCode(draft, scope: grant.scope)
            }
            try await session.drainCode(grant, epoch: session.generation)
            if concurrently {
                let discard = Task { try await session.changeCode(review, .discard(first.version)) }
                _ = try await session.changeCode(review, .discard(second.version))
                _ = try await discard.value
            } else {
                let remaining = try await session.changeCode(review, .discard(first.version))
                #expect(remaining.drafts.map(\.version) == [second.version])
                #expect(try await store.pendingCode(grant.scope).map(\.version) == [
                    original.version,
                    second.version,
                ])
                _ = try await session.changeCode(review, .discard(second.version))
            }
            #expect(try await store.pendingCode(grant.scope).isEmpty)
            #expect(await script.codeAttempts.isEmpty)
        }
    }

    @Test func noticePermissionAndDeviceRetirement() async throws {
        try await withStore { _, _, _, _, session in
            try await pair(session)
            let key = UUID().uuidString
            let defaults = try #require(UserDefaults(suiteName: key))
            defer { defaults.removePersistentDomain(forName: key) }
            let center = FakeNoticeCenter()
            let driver = ReviewNotices(
                center: center,
                defaults: defaults,
                read: { _ in noticePage([]) },
            )
            driver.attach(session)
            await #expect(throws: ReviewClientError.unavailable) {
                try await session.enableNotifications(true)
            }
            #expect(!session.notificationsEnabled)
            center.allowed = true
            try await session.enableNotifications(true)
            let epoch = session.generation
            let page = noticePage([noticeRow("due", fire: .distantFuture)])
            await session.reconcileAlerts(page, epoch: epoch)
            await session.reconcileAlerts(page, epoch: epoch)
            #expect(center.scheduled.count == 1)
            session.invalidateAlerts()
            #expect(center.scheduled.isEmpty)
            await session.reconcileAlerts(page, epoch: epoch)
            #expect(center.scheduled.count == 1)
            try await session.disconnect()
            await session.reconcileAlerts(page, epoch: epoch)
            #expect(!session.notificationsEnabled && center.scheduled.isEmpty)
        }
    }

    private func pair(_ session: ReviewSession) async throws {
        try await session.pair(
            server: ReviewServer(address: "mini.example.ts.net"),
            request: ReviewPairRequest(code: "012345", deviceName: "Laptop"),
        )
        await session.refresh()
    }

    private func withStore(_ test: (
        URL,
        DeviceStore,
        TestVault,
        Script,
        ReviewSession
    ) async throws -> Void) async throws {
        let folder = URL.temporaryDirectory.appending(
            path: UUID().uuidString,
            directoryHint: .isDirectory,
        )
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "reader.store")
        let store = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
        let vault = TestVault()
        let transport = Script()
        let session = ReviewSession(
            store: store,
            vault: vault,
            redeem: transport.redeem,
            connect: { _ in transport },
        )
        try await test(url, store, vault, transport, session)
        await session.shutdown()
    }

    private func fixture(_ head: String, count: Int = 1, registration: UUID) -> PullReview {
        let id = PullID(repository: "owner/project", number: 42)
        let source = PullRepository(
            id: "node",
            name: id.repository,
            account: "owner",
            registration: registration,
        )
        let summary = PullSummary(
            id: id,
            title: head,
            baseRef: "main",
            headRef: "topic",
            base: "base",
            head: head,
            draft: true,
            state: "OPEN",
        )
        let files = (0 ..< count).map { index in
            PullFile(id: "\(index)", status: "A", old: nil, new: .init(
                path: "\(index).swift",
                mode: "100644",
                oid: "blob",
            ), additions: 1, deletions: 0)
        }
        return PullReview(
            repository: source,
            metadata: .init(summary: summary, body: nil, stack: [], issue: nil),
            diff: .init(
                id: head,
                base: "base",
                mergeBase: "base",
                head: head,
                files: files,
            ),
            focus: [],
            plans: [.init(series: "private", phase: nil, destination: nil, issue: nil)],
        )
    }

    @Test func syntaxCachesPinnedPatchesByContextButSnippetsOnlyForThisSession() async throws {
        try await withStore { _, store, vault, script, session in
            let review = fixture("pinned", registration: UUID())
            await script.publishPull(review)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let opened = try await session.pullReview(review.metadata.summary.id)
            let target = opened.target("0")
            let colors = try await session.pullSyntax(target, context: 3)
            #expect(colors.new.map(\.kind) == [.keyword])
            #expect(try await session.pullSyntax(target, context: 0).new.isEmpty)
            let epoch = session.generation
            for language in ["py", "python"] {
                let runs = try await session.snippetSyntax(
                    "def fn(): pass",
                    language: language,
                    generation: epoch,
                )
                #expect(runs == colors.new)
            }
            #expect(await script.syntaxReads == 3)
            let restarted = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restarted.restore()
            #expect(try await restarted.pullSyntax(target, context: 3) == colors)
            await #expect(throws: ReviewClientError.superseded) {
                try await restarted.snippetSyntax(
                    "def fn(): pass",
                    language: "py",
                    generation: epoch,
                )
            }
            #expect(await script.syntaxReads == 3)
            _ = try await restarted.snippetSyntax(
                "def fn(): pass",
                language: "py",
                generation: restarted.generation,
            )
            #expect(await script.syntaxReads == 4)
            await restarted.shutdown()
        }
    }

    @Test func documentAndFigureCachesKeepBothSidesAcrossRelaunch() async throws {
        try await withStore { _, store, vault, script, session in
            let review = fixture("pinned", registration: UUID())
            await script.publishPull(review)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let opened = try await session.pullReview(review.metadata.summary.id)
            func read(_ client: ReviewSession) async throws {
                for side in [PullSide.old, .new] {
                    let document = try await client.pullDocument(opened, fileID: "0", side: side)
                    let bytes = try await client.pullDocumentAsset(
                        opened,
                        fileID: "0",
                        side: side,
                        assetID: "diagram",
                    )
                    #expect(document.source == "pinned" + side.rawValue)
                    #expect(bytes == Data(("pinned" + side.rawValue + "diagram").utf8))
                }
            }
            try await read(session)
            let restarted = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restarted.restore()
            try await read(restarted)
            #expect(await script.documentReads == 4)
            await restarted.shutdown()
        }
    }

    @Test func linkedDraftOnlyOpensTheRequestedBytesEvenAfterTheLibraryMoves() async throws {
        try await withStore { _, _, _, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let original = try await session.linkedDraft(first.id, digest: first.digest)
            let newer = ReviewSummary(
                id: first.id,
                title: "Changed",
                series: first.series,
                digest: "newer",
            )
            await script.enqueue(.init(reviews: [newer], removed: [], cursor: "2", reset: false))
            await session.refresh()
            await script.takeOffline()
            #expect(try await session.linkedDraft(first.id, digest: first.digest) == original)
            await #expect(throws: ReviewClientError.changed) {
                try await session.linkedDraft(first.id, digest: "missing")
            }
        }
    }

    @Test(arguments: [false, true])
    func deniedUnpinnedOpenPreservesOtherCachedReviews(fresh: Bool) async throws {
        try await withStore { _, store, vault, script, session in
            let denied = PullRepository(
                id: "denied",
                name: "Owner/Denied",
                account: "owner",
                registration: UUID(),
            )
            let registration = UUID()
            let review = fixture("saved", registration: registration)
            let id = review.metadata.summary.id
            await script.publishPull(review)
            await script.denyOpens(for: denied)
            await script.connectInbox(supportsOpenReceipts: true)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.pullReview(id)
            await script.dropInbox()
            await session.recordPullOpen(id, registration: registration)
            #expect(session.pendingInbox.count == 1)

            await #expect(throws: ReviewClientError.server(403)) {
                try await session.pullReview(
                    PullID(repository: "owner/denied", number: 42),
                    fresh: fresh,
                )
            }
            #expect(session.pullRegistrations == [registration])
            let restored = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restored.restore()
            #expect(restored.pullRegistrations == [registration])
            #expect(try await restored.savedPullReview(id, pinned: nil)?.review.diff.id == "saved")
            #expect(restored.hasOpened(id, registration: registration))
            #expect(restored.pendingInbox == session.pendingInbox)
            await restored.shutdown()
        }
    }

    @Test func pastedPinCannotRetireAnotherRepository() async throws {
        try await withStore { _, _, _, script, session in
            let saved = fixture("saved", registration: UUID())
            let denied = PullRepository(
                id: "denied",
                name: "Owner/Denied",
                account: "owner",
                registration: UUID(),
            )
            await script.publishPull(saved)
            await script.denyOpens(for: denied)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let id = saved.metadata.summary.id
            _ = try await session.pullReview(id)
            let mismatched = PullDestination(
                id: PullID(repository: denied.name, number: 42),
                registration: saved.repository.registration,
                comparison: String(repeating: "a", count: 64),
                fileID: nil,
                side: nil,
                lines: nil,
            )
            await #expect(throws: ReviewClientError.changed) {
                try await session.pullReview(mismatched.id, pinned: mismatched)
            }
            #expect(session.pullRegistrations == [
                denied.registration,
                saved.repository.registration,
            ])
            #expect(try await session.savedPullReview(id, pinned: nil)?.review.diff == saved.diff)
        }
    }

    @Test func lateOpenDenialCannotRetireTheReplacement() async throws {
        try await withStore { _, _, _, script, session in
            let review = fixture("saved", registration: UUID())
            let old = PullRepository(
                id: "same",
                name: "owner/denied",
                account: "owner",
                registration: UUID(),
            )
            let replacement = PullRepository(
                id: old.id,
                name: old.name,
                account: old.account,
                registration: UUID(),
            )
            await script.publishPull(review)
            await script.denyOpens(for: old)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            await script.pauseNext()
            let pending = Task {
                try await session.currentComparison(PullID(repository: old.name, number: 42))
            }
            await script.waitUntilPaused()
            await script.denyOpens(for: replacement)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "2", reset: false))
            await session.refresh()
            await script.resume()
            await #expect(throws: ReviewClientError.server(403)) { try await pending.value }
            #expect(session.pullRegistrations == [
                replacement.registration,
                review.repository.registration,
            ])
        }
    }

    @Test func offlineProtocolViewsRespectTheComparisonAndRetiredRegistration() async throws {
        try await withStore { _, _, _, script, session in
            let registration = UUID()
            let review = fixture("reviewed", registration: registration)
            await script.publishPull(review)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.pullReview(review.metadata.summary.id)
            let active = PullViewerIndex(targets: [], warnings: ["Fixture"])
            await script.setViewers(.available(active))
            #expect(try await session.pullViewers(review) == active)
            await script.setViewers(.unreachable)
            #expect(try await session.pullViewers(review) == active)
            await #expect(throws: URLError.self) {
                try await session.pullViewers(review, preview: true)
            }
            await script.setViewers(.denied)
            await #expect(throws: (any Error).self) { try await session.pullViewers(review) }
            await script.setViewers(.unreachable)
            await #expect(throws: ReviewClientError.superseded) {
                try await session.pullViewers(review)
            }
        }
    }

    @Test func futureViewerSummarySurvivesAnUnknownBodyAndKeepsItsRequestedIdentity() async throws {
        try await withStore { _, _, _, script, session in
            let registration = UUID()
            let review = fixture("current", registration: registration)
            await script.publishPull(review)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.pullReview(review.metadata.summary.id)

            let targetID = String(repeating: "b", count: 64)
            let summary = "The revision introduces **two keys**."
            let source = PullViewerSource(
                id: String(repeating: "a", count: 64),
                side: .new,
                revision: String(repeating: "c", count: 40),
                path: "Settings/a.json",
                lines: 7 ... 7,
                fileID: "0",
                text: "true",
            )
            let sourceData = try JSONEncoder().encode(source)
            let sourceFields = try #require(JSONSerialization
                .jsonObject(with: sourceData) as? [String: Any])
            var invalidPath = sourceFields
            invalidPath["path"] = "../other"
            func envelope(
                _ viewer: String,
                format: Int,
                comparison: String,
                text: String,
            ) throws -> Data {
                try JSONSerialization.data(withJSONObject: [
                    "format": format,
                    "viewer": viewer,
                    "comparison": comparison,
                    "title": "Settings",
                    "summary": text,
                    "target": [
                        "id": targetID,
                        "viewer": viewer,
                        "kind": "folder",
                        "path": "Settings",
                        "rule": "example",
                        "fileIDs": ["0"],
                    ],
                    "old": ["futurePayload": true],
                    "new": ["renamedKeys": 2],
                    "sources": [
                        ["newCoordinates": "future"],
                        invalidPath,
                        sourceFields,
                        sourceFields,
                    ],
                ])
            }
            let bytes = try envelope("tla", format: 2, comparison: "current", text: summary)
            await script.publishViewerManifest(bytes)
            let view = try await session.pullViewer(review, targetID: targetID)
            #expect(view.summary == summary)
            #expect(view.old == nil && view.new == nil)
            #expect(view.sources.map(\.id) == [source.id])
            let readable = try #require(view.sources.first)
            #expect(readable.text == source.text && readable.path == source.path && readable
                .lines == source.lines)
            #expect(readable.fileID == nil)
            await #expect(throws: ReviewClientError.invalidResponse) {
                try await session.pullViewer(review, targetID: "another-target")
            }
            await script.publishViewerManifest(nil)
            #expect(try await session.pullViewer(review, targetID: targetID) == view)

            let pin = PullDestination(
                id: review.metadata.summary.id,
                registration: registration,
                comparison: "current",
                fileID: nil,
                side: nil,
                lines: nil,
            )
            let file = ProgressTarget(
                review: .pull(pin),
                fileID: "0",
                fingerprint: "file",
                generation: UUID(),
            )
            let choice = ProgressViewerChoice(
                id: "folder-choice",
                target: .init(
                    id: targetID,
                    viewer: "keys",
                    kind: .folder,
                    path: "Settings",
                    rule: "example",
                    fileIDs: [],
                ),
                baseline: "earlier",
                before: "Earlier",
                after: "Current",
                files: 1,
                examplePath: "Settings/a.json",
            )
            // Digest of the choice, current comparison and head side.
            let personal = "cc9dd375b6452ad232b963023ed34a566ee974d5e835eb295882c28a815d10ee"
            try await script.publishViewerManifest(envelope(
                "keys",
                format: 1,
                comparison: personal,
                text: summary,
            ))
            let personalView = try await session.personalViewer(file, choice: choice, side: .new)
            #expect(personalView.summary == summary)
            #expect(personalView.sources == view.sources)
            await #expect(throws: ReviewClientError.invalidResponse) {
                try await session.personalViewer(file, choice: choice, side: .old)
            }

            let oversized = String(repeating: "x", count: 65 * 1024)
            try await script.publishViewerManifest(envelope(
                "keys",
                format: 1,
                comparison: "current",
                text: oversized,
            ))
            await #expect(throws: ReviewClientError.invalidResponse) {
                try await session.pullViewer(review, targetID: targetID)
            }
            // A malformed supported protocol response still fails as damaged data.
            try await script.publishViewerManifest(envelope(
                "tla",
                format: 1,
                comparison: "current",
                text: summary,
            ))
            await #expect(throws: DecodingError.self) {
                try await session.pullViewer(review, targetID: targetID)
            }
        }
    }

    @Test func windowLookupChecksTheMiniWithoutChangingSavedLatest() async throws {
        try await withStore { _, _, _, script, session in
            let registration = UUID()
            let old = fixture("old", registration: registration)
            let id = old.metadata.summary.id
            await script.publishPull(old)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.pullReview(id)
            await script.publishPull(fixture("new", count: 257, registration: registration))
            #expect(await script.currentOpens == 0)
            let pin = try await session.currentComparison(id)
            #expect(await script.currentOpens == 1)
            #expect(pin.comparison == "new")
            #expect(pin.registration == registration)
            #expect(try await session.savedPullReview(id, pinned: nil)?.review.diff.id == "old")
            _ = try await session.pullReview(id, fresh: true)
            #expect(await script.currentOpens == 2)
            #expect(try await session.savedPullReview(id, pinned: nil)?.review.diff.id == "new")
        }
    }

    @Test(arguments: [false, true])
    func offlineListingReadRetainsOnlyRestoredRepositories(saved: Bool) async throws {
        try await withStore { _, store, vault, script, session in
            let review = fixture("saved", registration: UUID())
            await script.publishPull(review)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            if saved {
                _ = try await session.pullListings()
            }
            await script.takeOffline()
            let restarted = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restarted.restore()
            let restored = restarted.savedListings
            #expect(restored.count == (saved ? 1 : 0))
            #expect(restored.allSatisfy { $0.issue == nil })
            await #expect(throws: URLError.self) { try await restarted.pullListings() }
            #expect(restarted.savedListings == restored)
            await restarted.shutdown()
        }
    }

    @Test func oldListingCannotOverwriteNewerResultsOnDisk() async throws {
        try await withStore { url, _, vault, script, session in
            let registration = UUID()
            let old = fixture("old", registration: registration)
            let new = fixture("new", registration: registration)
            await script.publishPull(old)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            await script.pauseNext()
            let slow = Task { try await session.pullListings() }
            await script.waitUntilPaused()
            session.pullRefresh = UUID()
            await script.publishPull(new)
            _ = try await session.pullListings()
            await script.resume()
            await #expect(throws: ReviewClientError.superseded) { try await slow.value }
            #expect(session.savedListings.first?.pulls == [new.metadata.summary])
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let restarted = ReviewSession(
                store: reopened,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restarted.restore()
            #expect(restarted.savedListings.first?.pulls == [new.metadata.summary])
            #expect(restarted.savedListings.first?.details?[new.metadata.summary.id.number]?
                .focus == ["new"])
            await restarted.shutdown()
        }
    }

    @Test(arguments: [false, true])
    func firstPagePrecedesCompletionAndOnlyUnpinnedOpensMoveLatest(pinnedSecond: Bool) async throws {
        try await withStore { _, store, vault, script, session in
            let registration = UUID()
            let old = fixture("old", count: 257, registration: registration)
            let new = fixture("new", registration: registration)
            let id = old.metadata.summary.id
            func pin(_ comparison: String) -> PullDestination {
                PullDestination(
                    id: id,
                    registration: registration,
                    comparison: comparison,
                    fileID: nil,
                    side: nil,
                    lines: nil,
                )
            }
            await script.publishPull(old)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            await script.pauseNext()
            var preview: PullReviewStart?
            let opening = Task { try await session.pullReview(id) { preview = $0 } }
            await script.waitUntilPaused()
            #expect(preview?.page.files.count == 256)
            #expect(preview?.page.total == 257)
            let before = try await session.savedPullReview(id, pinned: nil)
            #expect(before == nil)
            await script.publishPull(new)
            let opened = try await session.pullReview(id, pinned: pinnedSecond ? pin("new") : nil)
            await script.resume()
            #expect(try await opening.value == old)
            #expect(opened == new)
            let patch = try await session.pullPatch(new, fileID: "0")
            let restarted = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restarted.restore()
            let saved = try await restarted.savedPullReview(id, pinned: nil)
            #expect(saved?.review.diff == (pinnedSecond ? old.diff : new.diff))
            #expect(saved?.review.plans.isEmpty == true)
            #expect(saved?.saved != nil)
            #expect(try await restarted.pullPatch(new, fileID: "0") == patch)
            #expect(await script.patches == 1)
            #expect(try await restarted.savedPullReview(id, pinned: pin("old"))?.review.diff == old
                .diff)
            #expect(try await restarted.savedPullReview(id, pinned: pin("new"))?.review.diff == new
                .diff)
            #expect(try await restarted.savedPullReview(id, pinned: pin("missing")) == nil)
            await restarted.shutdown()
        }
    }

    @Test func retiredRepositoryCannotRecoverOldFilesOrLateResponses() async throws {
        try await withStore { url, store, _, _, _ in
            let first = PullRepository(
                id: "node",
                name: "owner/repo",
                account: "owner",
                registration: UUID(),
            )
            let next = PullRepository(
                id: first.id,
                name: first.name,
                account: first.account,
                registration: UUID(),
            )
            let key = PullCacheKey.patch("pinned", "file", 3)
            let data = Data("private patch".utf8)
            try await store.savePullSources([first], scope: "one")
            try await store.savePull(data, key: key, scope: "one", registration: first.registration)
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let restored = try await reopened.savedPull(
                key,
                scope: "one",
                registration: first.registration,
            )
            #expect(restored?.bytes == data)
            let other = try await reopened.savedPull(
                key,
                scope: "two",
                registration: first.registration,
            )
            #expect(other == nil)
            try await reopened.savePullSources([next], scope: "one")
            let retired = try await reopened.savedPull(
                key,
                scope: "one",
                registration: first.registration,
            )
            #expect(retired == nil)
            await #expect(throws: ReviewClientError.superseded) {
                try await reopened.savePull(
                    data,
                    key: key,
                    scope: "one",
                    registration: first.registration,
                )
            }
            try await reopened.clear(retiring: nil)
            let remaining = try await reopened.pullSources(scope: "one")
            #expect(remaining.isEmpty)
        }
    }

    @Test func offlineRestartResendsTheSameOperationAndKeepsSiblingDraft() async throws {
        try await withStore { url, _, vault, script, session in
            let review = ReviewSummary(
                id: "one",
                title: "Plan",
                series: "first",
                digest: "a",
            )
            let page = ReviewChanges(reviews: [review], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let a = ReviewDraft(
                draftID: "d",
                versionID: "a",
                parentVersionID: "p",
                payload: Data([1]),
            )
            let b = ReviewDraft(
                draftID: "d",
                versionID: "b",
                parentVersionID: "p",
                payload: Data([2]),
            )
            try await session.saveDraft(a, reviewID: "one")
            try await session.saveDraft(b, reviewID: "one")
            let mutation = DiscussionMutation(action: .post(
                anchor: .init(page: "p", blockID: "b", digest: "a"),
                body: "First",
                handler: .immediate,
                draftID: "d",
                versionID: "a",
            ), authorizingDigest: "discussion", agentID: "approved-fork")
            try await session.submit(mutation, reviewID: "one", draft: a)
            await session.refresh()
            #expect(session.outbox("one").localVersionIDs == ["a", "b"])
            await script.loseNextReceipt()
            await script.enqueue(page)
            await session.refresh()
            #expect(session.outbox("one").sends.map(\.mutation) == [mutation])
            await session.shutdown()

            let store = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let next = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await next.restore()
            #expect(next.outbox("one").drafts == [a, b])
            #expect(next.outbox("one").sends.first?.mutation.agentID == "approved-fork")
            await script.enqueue(page)
            await script.enqueue(page)
            await next.refresh()
            #expect(await script.attempts() == [mutation.id, mutation.id])
            #expect(next.outbox("one").receipt(for: mutation.id)?.replayed == true)
            #expect(next.outbox("one").sends.isEmpty)
            #expect(next.outbox("one").drafts == [b])
            #expect(next.outbox("one").localVersionIDs.isEmpty)
            await next.shutdown()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func replacementPairingSendsRemindersBeforeTheRetiredReplyArrives() async throws {
        try await withStore { _, _, _, script, session in
            await script.connectInbox()
            let page = ReviewChanges(reviews: [first], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let old = InboxChange(rowID: "row", version: "one", expected: nil, due: .now)
            await script.holdNextInbox()
            let held = Task { try await session.inbox(.save(old)) }
            await script.waitUntilPaused()

            try await session.disconnect()
            await script.enqueue(page)
            try await pair(session)
            let change = InboxChange(rowID: "row", version: "two", expected: nil, due: .now)
            let updated = try await session.inbox(.save(change))
            #expect(await script.reminderAttempts == [old.id, change.id])
            #expect(session.pendingInbox.isEmpty)

            await script.resume()
            await #expect(throws: CancellationError.self) { try await held.value }
            #expect(session.inboxPage?.refreshed == updated.refreshed)
        }
    }

    @Test func anUncertainReminderDoesNotBlockAnotherRow() async throws {
        try await withStore { _, _, _, script, session in
            await script.connectInbox()
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let a = InboxChange(rowID: "a", version: "one", expected: nil, due: .now)
            let b = InboxChange(rowID: "b", version: "two", expected: nil, due: .now)
            await script.failNextReminder()
            _ = try await session.inbox(.save(a))
            _ = try await session.inbox(.save(b))
            #expect(session.inboxIssues[a.id] != nil)
            #expect(session.pendingInbox.count == 1)
            try await session.retryInboxIssue(a.id)
            #expect(session.pendingInbox.isEmpty)
            #expect(await script.reminderAttempts == [a.id, b.id, a.id])
        }
    }

    @Test func onlyAnOpenedReaderQueuesAReceiptAndAnOfflineOpenSurvivesRestart() async throws {
        try await withStore { _, store, vault, script, session in
            let registration = UUID()
            let review = fixture("first", registration: registration)
            let id = review.metadata.summary.id
            await script.publishPull(review)
            await script.connectInbox(supportsOpenReceipts: true)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.pullListings()
            _ = try await session.pullReview(id)
            #expect(await script.openReceipts.isEmpty)
            #expect(!session.hasOpened(id, registration: registration))

            await script.dropInbox()
            async let firstOpen: Void = session.recordPullOpen(id, registration: registration)
            async let secondWindow: Void = session.recordPullOpen(id, registration: registration)
            _ = await (firstOpen, secondWindow)
            #expect(session.pendingInbox.count == 1)
            guard case let .opened(open)? = session.pendingInbox.first else {
                Issue.record("Expected a durable PR open")
                return
            }
            #expect(session.hasOpened(id, registration: registration))
            #expect(session.pendingProgress.isEmpty)

            let next = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await next.restore()
            #expect(next.hasOpened(id, registration: registration))
            await script.connectInbox(supportsOpenReceipts: true)
            _ = try await next.inbox()
            #expect(next.pendingInbox.isEmpty)
            #expect(await Set(script.openReceipts) == [open])
            let confirmedCount = await script.openReceipts.count
            await script.publishPull(fixture("updated", registration: registration))
            _ = try await next.pullReview(id, fresh: true)
            await next.recordPullOpen(id, registration: registration)
            #expect(await script.openReceipts.count == confirmedCount)
            #expect(!next.hasOpened(id, registration: UUID()))
            #expect(next.pendingProgress.isEmpty)

            let relaunched = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await relaunched.restore()
            #expect(relaunched.hasOpened(id, registration: registration))
            #expect(relaunched.pendingInbox.isEmpty)
        }
    }

    @Test func aRefusedOpenRetriesItsReceiptOnlyWhenTheReaderReopens() async throws {
        try await withStore { _, _, _, script, session in
            let registration = UUID()
            let review = fixture("first", registration: registration)
            let id = review.metadata.summary.id
            await script.publishPull(review)
            await script.connectInbox(supportsOpenReceipts: true)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            await script.rejectNextOpen(.server(403))
            await session.recordPullOpen(id, registration: registration)
            let refused = try #require(session.inboxIssues.keys.first)
            #expect(!session.hasOpened(id, registration: registration))

            await script.rejectNextOpen(.server(403))
            await session.recordPullOpen(id, registration: registration)
            _ = try await session.inbox()
            #expect(await script.openReceipts.map(\.id) == [refused, refused])
            #expect(!session.hasOpened(id, registration: registration))

            await session.recordPullOpen(id, registration: registration)
            #expect(await script.openReceipts.map(\.id) == [refused, refused, refused])
            #expect(session.hasOpened(id, registration: registration))
            #expect(session.inboxIssues.isEmpty)
        }
    }

    @Test func aColdOpenChecksTheMiniBeforeSendingAnUnsupportedReceipt() async throws {
        try await withStore { _, _, _, script, session in
            let registration = UUID()
            let review = fixture("first", registration: registration)
            let id = review.metadata.summary.id
            await script.publishPull(review)
            await script.enqueue(.init(reviews: [], removed: [], cursor: "1", reset: true))
            try await pair(session)
            #expect(session.supportsOpenReceipts == nil)
            await session.recordPullOpen(id, registration: registration)
            #expect(session.pendingInbox.count == 1)
            #expect(await script.openReceipts.isEmpty)

            await script.connectInbox()
            _ = try await session.inbox()
            #expect(session.supportsOpenReceipts == false)
            #expect(session.pendingInbox.isEmpty)
            #expect(!session.hasOpened(id, registration: registration))
            await session.recordPullOpen(id, registration: registration)
            #expect(await script.openReceipts.isEmpty)
        }
    }

    @Test func offlineReminderSurvivesRestartAndRetriesTheSameID() async throws {
        try await withStore { _, store, vault, script, session in
            await script.connectInbox(refreshing: true)
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.inbox()
            await script.dropInbox()
            let change = InboxChange(rowID: "reply", version: "observed", expected: nil, due: .now)
            let cached = try await session.inbox(.save(change))
            #expect(!cached.issues.isEmpty)
            let next = ReviewSession(
                store: store,
                vault: vault,
                redeem: { _, _ in throw ReviewClientError.unavailable },
                connect: { _ in script },
            )
            try await next.restore()
            #expect(next.pendingInbox.count == 1)
            #expect(next.inboxPage?.revision == "one")
            #expect(next.inboxPage?.refreshing == true)
            #expect(next.showingSavedInbox)
            await script.connectInbox()
            _ = try await next.inbox()
            #expect(next.pendingInbox.isEmpty)
            #expect(next.inboxPage?.refreshing == false)
            #expect(!next.showingSavedInbox)
            #expect(await script.reminderAttempts == [change.id, change.id])
        }
    }

    @Test(.timeLimit(
        .minutes(1),
    )) func sameGrantResetRetiresSuspendedHomeAndQuarantinesQueuedWork() async throws {
        try await withStore { url, store, vault, script, session in
            await script.connectInbox()
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "old", reset: true))
            try await pair(session)
            let previous = try #require(vault.load())
            let next = ReviewGeneration(service: UUID(), device: previous.generation.device)
            let epoch = session.generation
            let saved = try #require(session.inboxPage)
            let draft = ReviewDraft(
                draftID: "draft",
                versionID: "v",
                parentVersionID: nil,
                payload: Data("private reply".utf8),
            )
            _ = try await store.edit(scope: previous.scope, review: first.id) { box in
                box.changes.append(.save(draft))
            }
            let change = InboxChange(rowID: "old", version: "one", expected: nil, due: .now)
            // Hold one callback after the network read. Also replay the later
            // ordering, where the save finished but publication was suspended.
            await script.holdNextInbox()
            let oldRead = Task { try await session.freshInbox() }
            await script.waitUntilPaused()
            let ticket = session.inboxRead
            _ = try await store.updateInbox(previous.scope) { $0.pending.append(.save(change)) }
            await script.fail(.replacedStore)
            await script.onRecovery(.success(next))
            await script.enqueue(.init(reviews: [second], removed: [], cursor: "new", reset: true))
            await session.refresh()
            await script.resume()
            _ = await oldRead.result
            let replacement = try #require(vault.load())
            #expect(replacement.token == previous.token)
            #expect(replacement.generation == next)
            #expect(session.reviews == [second])
            #expect(session.generation != epoch)
            #expect(throws: ReviewClientError.superseded) {
                try session.publishInbox(saved, epoch: epoch, ticket: ticket)
            }
            await #expect(throws: ReviewClientError.superseded) {
                _ = try await store.updateInbox(previous.scope) { $0.page = saved }
            }
            #expect(session.inboxPage == nil)
            #expect(session.pendingInbox.isEmpty)
            #expect(await script.reminderAttempts.isEmpty)
            #expect(await script.cursors.last! == nil)
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            #expect(try await reopened.inboxQueue(previous.scope).page == nil)
            #expect(try await reopened.queues(scope: replacement.scope).isEmpty)
            let text = try await reopened.recovered(replacement.scope)
            #expect(text == session.recoveredText)
            #expect(Array(text.values) == ["Plan one\nprivate reply"])
        }
    }

    @Test func interruptedResetKeepsOnlyCopyableDraftsAcrossRestart() async throws {
        try await withStore { url, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "old", reset: true))
            try await pair(session)
            let previous = try #require(vault.load())
            let guidance = ReviewDraft(
                draftID: "draft",
                versionID: "v",
                parentVersionID: nil,
                payload: Data(
                    #"{"body":"Use Swift","source":"README","reason":"Reuse","excerpt":"private source"}"#
                        .utf8,
                ),
                destination: "thread-1",
            )
            _ = try await store.edit(scope: previous.scope, review: first.id) { box in
                box.changes.append(.save(guidance))
                try box.enqueue(.init(action: .guide(
                    anchor: nil,
                    body: "Use Swift",
                    kind: .hint,
                    scope: .series,
                    source: "README",
                    reason: "Reuse",
                )), draft: guidance)
                try box.enqueue(.init(action: .adopt(
                    noteID: "note",
                    expected: "digest",
                    reason: "Keep this reason",
                )), draft: nil)
            }
            let anchor = CodeAnchor(
                target: PullRead(
                    id: PullID(repository: "team/repo", number: 5),
                    registration: UUID(),
                    comparison: "pin",
                    fileID: "opaque",
                ),
                commit: "abc",
                path: "Sources/File.swift",
                side: .old,
                lines: 4 ... 7,
                quote: "private source",
            )
            let reply = CodeDraft(
                id: UUID(),
                version: UUID(),
                parent: nil,
                anchor: anchor,
                threadID: "reply-1",
                body: "Check this",
                includesAgentText: false,
            )
            try await store.queueCode(reply, scope: previous.scope)
            let expected = [
                "Plan one\nKeep this reason",
                "Plan one\nthread-1\nUse Swift\nREADME\nReuse",
                "team/repo #5\nSources/File.swift\nCommit abc\nBefore lines 4–7\nReply to reply-1\nCheck this",
            ]
            await script.fail(.replacedStore)
            await script.onRecovery(.failure(.server(503)))
            await session.refresh()
            #expect(session.paired && session.recovering)
            #expect(session.grant == nil)
            #expect(session.recoveredText.values.sorted() == expected)
            await session.shutdown()

            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let resumed = ReviewSession(
                store: reopened,
                vault: vault,
                redeem: { try await script.redeem(server: $0, request: $1) },
                connect: { _ in script },
            )
            try await resumed.restore()
            #expect(resumed.recovering)
            #expect(resumed.grant == nil)
            #expect(resumed.reviews.isEmpty)
            #expect(resumed.recoveredText.values.sorted() == expected)
            await script.onRecovery(.success(.init(
                service: UUID(),
                device: previous.generation.device,
            )))
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "new", reset: true))
            await resumed.refresh()
            #expect(!resumed.recovering)
            #expect(resumed.recoveredText.values.sorted() == expected)
            let replacement = try #require(vault.load())
            #expect(try await reopened.pendingCode(replacement.scope).isEmpty)
            #expect(resumed.outbox(first.id).sends.isEmpty)
            await resumed.shutdown()
        }
    }

    @Test func lostDeviceAcknowledgementAndSecondOfflineResetReuseTheSameReplacement() async throws {
        try await withStore { url, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "old", reset: true))
            try await pair(session)
            let previous = try #require(vault.load())
            let draft = ReviewDraft(
                draftID: "draft",
                versionID: "v",
                parentVersionID: nil,
                payload: Data("keep me".utf8),
            )
            _ = try await store
                .edit(scope: previous.scope, review: first.id) { $0.changes.append(.save(draft)) }
            await session.shutdown()

            @MainActor func reset() throws {
                try ReviewStorage.resetDevice(
                    .recoverText,
                    vault: vault,
                    directory: url.deletingLastPathComponent(),
                ) {
                    try ReviewStorage.makeContainer(at: url)
                }
            }
            @MainActor func relaunch() async throws -> ReviewSession {
                let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
                let client = ReviewSession(
                    store: reopened,
                    vault: vault,
                    redeem: { try await script.redeem(server: $0, request: $1) },
                    connect: { _ in script },
                )
                try await client.restore()
                return client
            }

            try reset()
            let pending = try #require(vault.load())
            let replacement = try #require(pending.pendingDevice)
            #expect(pending.generation == previous.generation)
            #expect(pending.token == previous.token)
            let offline = try await relaunch()
            await script.onRecovery(.failure(.server(503)))
            await offline.refresh()
            #expect(vault.load() == pending)
            #expect(offline.reviews.isEmpty)
            await offline.shutdown()

            try reset()
            #expect(vault.load() == pending)
            let resumed = try await relaunch()
            let accepted = ReviewGeneration(
                service: previous.generation.service,
                device: replacement,
            )
            await script.onRecovery(.success(accepted))
            // Even a successful replacement cannot enable writes until the full
            // authorized inventory arrives.
            await script.fail(.server(503))
            await resumed.refresh()
            #expect(vault.load() == pending)
            #expect(resumed.reviews.isEmpty)
            await script.onRecovery(.success(accepted))
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "new", reset: true))
            await resumed.refresh()
            #expect(vault.load()?.generation == accepted)
            #expect(vault.load()?.pendingDevice == nil)
            #expect(resumed.reviews == [first])
            #expect(resumed.outbox(first.id).drafts.isEmpty)
            #expect(Array(resumed.recoveredText.values) == ["Plan one\nkeep me"])
            await resumed.shutdown()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func foregroundDuringReplacementStartsLiveUpdatesWithTheNewGrant() async throws {
        try await withStore { _, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "old", reset: true))
            try await pair(session)
            await session.shutdown()
            let pending = try #require(vault.load()).preparingReset()
            try vault.replace(with: pending)
            let resumed = ReviewSession(
                store: store,
                vault: vault,
                redeem: { try await script.redeem(server: $0, request: $1) },
                connect: { _ in script },
            )
            try await resumed.restore()
            let device = try #require(pending.pendingDevice)
            await script.onRecovery(.success(.init(
                service: pending.generation.service,
                device: device,
            )))
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "new", reset: true))
            await script.pauseNext()
            let refresh = Task { await resumed.refresh() }
            await script.waitUntilPaused()
            resumed.setActive(true)
            await script.resume()
            await refresh.value
            var subscriptions = script.subscriptions.stream.makeAsyncIterator()
            let started: Void? = await subscriptions.next()
            #expect(started != nil)
            #expect(resumed.grant?.pairing.generation.device == device)
            await resumed.shutdown()
        }
    }

    @Test func restartBetweenSavingRecoveredTextAndUpdatingKeychainDoesNotLoseOrReplayIt(
    ) async throws {
        try await withStore { url, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "old", reset: true))
            try await pair(session)
            let original = try #require(vault.load())
            let replacement = ReviewGeneration(service: UUID(), device: original.generation.device)
            let draft = ReviewDraft(
                draftID: "d",
                versionID: "v",
                parentVersionID: nil,
                payload: Data("please check".utf8),
                destination: "thread-1",
            )
            _ = try await store
                .edit(scope: original.scope, review: first.id) { $0.changes.append(.save(draft)) }
            vault.locked.withLock { $0 = true }
            await script.fail(.replacedStore)
            await script.onRecovery(.success(replacement))
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "new", reset: true))
            await session.refresh()
            #expect(vault.load() == original)
            #expect(session.reviews.isEmpty)
            #expect(Array(session.recoveredText.values) == ["Plan one\nthread-1\nplease check"])
            await session.shutdown()

            vault.locked.withLock { $0 = false }
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let resumed = ReviewSession(
                store: reopened,
                vault: vault,
                redeem: { try await script.redeem(server: $0, request: $1) },
                connect: { _ in script },
            )
            try await resumed.restore()
            #expect(resumed.recovering)
            #expect(Array(resumed.recoveredText.values) == ["Plan one\nthread-1\nplease check"])
            await script.onRecovery(.success(replacement))
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "new", reset: true))
            await resumed.refresh()
            #expect(vault.load()?.generation == replacement)
            #expect(Array(resumed.recoveredText.values) == ["Plan one\nthread-1\nplease check"])
            #expect(resumed.outbox(first.id).drafts.isEmpty)
            await resumed.shutdown()
        }
    }

    @Test func lockedKeychainBlocksEvenAnExplicitDataResetBeforeErasure() async throws {
        try await withStore { url, _, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "one", reset: true))
            try await pair(session)
            let original = try #require(vault.load())
            await session.shutdown()
            vault.locked.withLock { $0 = true }
            #expect(throws: ReviewClientError.keychain(-25308)) {
                try ReviewStorage.resetDevice(
                    .eraseData,
                    vault: vault,
                    directory: url.deletingLastPathComponent(),
                ) {
                    try ReviewStorage.makeContainer(at: url)
                }
            }
            #expect(vault.load() == original)
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            #expect(try await reopened.load(scope: original.scope).reviews == [first])
        }
    }

    @Test func delayedInboxSaveCannotRequeueARefusedReminder() async throws {
        try await withStore { _, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let scope = try #require(vault.load()?.scope)
            let reminder = InboxChange(rowID: "row", version: "v1", expected: nil, due: .now)
            let earlier = try await store.updateInbox(scope) { $0.pending.append(.save(reminder)) }
            let refused = try await store.updateInbox(scope) { $0.issues[reminder.id] = "Changed" }
            let epoch = session.generation
            try session.presentQueue(refused, epoch: epoch)
            try session.presentQueue(earlier, epoch: epoch)
            #expect(session.inboxIssues[reminder.id] == "Changed")

            try await session.dismissInboxIssue(reminder.id)
            try session.presentQueue(refused, epoch: epoch)
            #expect(session.pendingInbox.isEmpty)
            #expect(session.inboxIssues.isEmpty)
        }
    }

    @Test func aRetiredInboxReadCannotReplaceItsSuccessor() async throws {
        try await withStore { _, _, _, script, session in
            await script.connectInbox()
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let grant = try #require(session.grant)
            let epoch = session.generation
            await script.holdNextInbox()
            let old = Task { try await session.freshInbox() }
            await script.waitUntilPaused()
            let ticket = session.inboxRead
            try await session.restrictInbox(grant, epoch: epoch)
            #expect(session.inboxPage == nil)
            let replacement = try await session.freshInbox()
            await script.resume()
            await #expect(throws: CancellationError.self) { try await old.value }
            #expect(session.inboxPage?.refreshed == replacement.refreshed)

            // Exercise the later ordering too. The network already succeeded
            // and the suspended store callback returns after invalidation.
            let retired = InboxPage(
                revision: "retired",
                next: nil,
                rows: [],
                refreshed: .now,
                issues: ["Private source"],
                emptySelection: false,
            )
            #expect(throws: ReviewClientError.superseded) {
                try session.publishInbox(retired, epoch: epoch, ticket: ticket)
            }
            #expect(session.inboxPage?.revision == replacement.revision)
            await session.shutdown()
            #expect(throws: ReviewClientError.superseded) {
                try session.publishInbox(retired, epoch: epoch, ticket: session.inboxRead)
            }
            #expect(session.inboxPage == nil)
        }
    }

    @Test func losingAnEmptySourceAlsoPurgesCachedDiagnostics() async throws {
        try await withStore { _, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let scope = try #require(vault.load()?.scope)
            _ = try await store.updateInbox(scope) { queue in
                queue.page = InboxPage(
                    revision: "old",
                    next: nil,
                    rows: [],
                    refreshed: .now,
                    issues: ["Private source"],
                    emptySelection: false,
                )
            }
            let access = session.inboxAccess
            await script.enqueue(.init(reviews: [], removed: [first.id], cursor: "2", reset: false))
            await session.refresh()
            #expect(session.inboxAccess != access)
            #expect(session.inboxPage == nil)
            #expect(try await store.inboxQueue(scope).page == nil)
        }
    }

    @Test func retiredPlanKeepsOnlyPendingProseForManualRecovery() async throws {
        try await withStore { _, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let bytes = Data(#"{"body":"My unsent question","anchor":"old remote context"}"#.utf8)
            try await session.saveDraft(
                .init(draftID: "draft", versionID: "v", parentVersionID: nil, payload: bytes),
                reviewID: first.id,
            )
            await script.enqueue(.init(reviews: [], removed: [first.id], cursor: "2", reset: false))
            await session.refresh()
            let scope = try #require(vault.load()?.scope)
            #expect(try await store.queues(scope: scope).isEmpty)
            #expect(Array(session.recoveredText.values) == ["My unsent question"])
            let id = try #require(session.recoveredText.keys.first)
            try await session.discardRecoveredText(id)
            #expect(try await store.recovered(scope).isEmpty)
        }
    }

    private func progressInventory() -> ProgressSnapshot {
        let review = ProgressReview.plan(.init(
            reviewID: first.id,
            pageID: "one",
            digest: first.digest,
        ))
        let files = ["one", "two", "three"].map {
            ProgressFile(
                path: $0,
                target: .init(review: review, fileID: $0, fingerprint: $0, generation: UUID()),
                state: .remaining,
            )
        }
        return .init(review: review, version: UUID(), current: true, files: files)
    }

    @Test(.timeLimit(.minutes(1)))
    func twoDecisionsSaveDuringABlockedBookmarkAndSurviveLostConnectionAfterAcceptance(
    ) async throws {
        try await withStore { url, store, vault, script, session in
            let snapshot = progressInventory()
            let firstMark = ProgressWrite(target: snapshot.files[0].target, action: .review)
            let secondMark = ProgressWrite(target: snapshot.files[1].target, action: .skip)
            await script.publishProgress(snapshot, reject: false)
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.progress(snapshot.review)
            let scope = try #require(vault.load()?.scope)
            await script.pauseNext()
            let sending = Task {
                try await session.bookmark(
                    snapshot.review,
                    target: firstMark.target,
                    move: session.reserveBookmark(snapshot.review),
                )
            }
            await script.waitUntilPaused()
            let firstID = try await session.queueDecision(firstMark)
            #expect(firstID == firstMark.id)
            let secondID = try await session.queueDecision(secondMark)
            #expect(secondID == secondMark.id)
            let pending = try await store.progressQueue(scope)
            #expect(pending.writes.filter(\.isDecision) == [firstMark, secondMark])
            #expect(await script.progressAttempts.count == 1)
            await script.resume()
            try await sending.value
            #expect(session.pendingProgress.isEmpty)
            #expect(session.acceptedProgress == [firstMark, secondMark])
            #expect(session.latestDecisionReceipt?.id == secondMark.id)
            await session.shutdown()
            await script.takeOffline()
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let other = ReviewSession(
                store: reopened,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await other.restore()
            #expect(try await other.progress(snapshot.review) == snapshot)
            #expect(other.latestDecisionReceipt == nil)
            #expect(other.acceptedProgress == [firstMark, secondMark])
            let third = ProgressWrite(target: snapshot.files[2].target, action: .review)
            _ = try await other.queueDecision(third)
            #expect(other.pendingProgress == [third])
            #expect(other.acceptedProgress == [firstMark, secondMark])
            #expect(other.decisionPaths[third.id] == "three")
            await other.shutdown()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func oldReadCannotClearAcceptanceOrReplaceNewerRowsAcrossRestart() async throws {
        try await withStore { url, _, vault, script, session in
            let initial = progressInventory()
            let marked = initial.files[0]
            let write = ProgressWrite(target: marked.target, action: .review)
            let updated = ProgressSnapshot(
                review: initial.review,
                version: UUID(),
                current: true,
                files: [
                    .init(path: marked.path, target: marked.target, state: .reviewed),
                    initial.files[1],
                ],
            )
            await script.publishProgress(initial, reject: false)
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.progress(initial.review)
            await script.pauseNext()
            let beforeAcceptance = Task { try await session.progress(initial.review) }
            await script.waitUntilPaused()
            _ = try await session.mark(write)
            await script.resume()
            _ = try await beforeAcceptance.value
            #expect(session.acceptedProgress == [write])
            await script.pauseNext()
            let late = Task { try await session.progress(initial.review) }
            await script.waitUntilPaused()
            await script.publishProgress(updated, reject: false)
            _ = try await session.progress(initial.review)
            #expect(session.acceptedProgress.isEmpty)
            await script.resume()
            #expect(try await late.value == updated)
            let scope = try #require(vault.load()?.scope)
            await session.shutdown()
            let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let saved = try await reopened.progressQueue(scope)
            #expect(saved.snapshots == [updated])
            #expect(saved.accepted == [])
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func retiringSenderCannotReleaseTheReplacementProgressSender() async throws {
        try await withStore { _, _, _, script, session in
            let snapshot = progressInventory()
            let old = ProgressWrite(target: snapshot.files[0].target, action: .skip)
            let current = ProgressWrite(target: snapshot.files[0].target, action: .review)
            let next = ProgressWrite(target: snapshot.files[1].target, action: .skip)
            let page = ReviewChanges(reviews: [first], removed: [], cursor: "1", reset: true)
            await script.publishProgress(snapshot, reject: false)
            await script.enqueue(page)
            try await pair(session)
            await script.pauseNext()
            let retired = Task { try await session.mark(old) }
            await script.waitUntilPaused()

            try await session.disconnect()
            await script.enqueue(page)
            try await pair(session)
            await script.pauseNext()
            let sending = Task { try await session.mark(current) }
            await script.waitUntilPaused()
            await script.resume()
            await #expect(throws: ReviewClientError.superseded) { try await retired.value }

            // The replacement still owns the queue. A second window can save
            // its mark, but starting another sender would resend the first mark.
            _ = try await session.mark(next)
            #expect(session.pendingProgress == [current, next])
            #expect(await script.progressAttempts == [old.id, current.id])
            await script.resume()
            #expect(try await sending.value?.id == current.id)
            #expect(await script.progressAttempts == [old.id, current.id, next.id])
            #expect(session.acceptedProgress == [current, next])
            #expect(session.pendingProgress.isEmpty)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func lateRejectionIsActionableAndRetirementCannotPublishAnOldReceipt() async throws {
        try await withStore { _, _, _, script, session in
            let snapshot = progressInventory()
            let request = ProgressWrite(target: snapshot.files[0].target, action: .skip)
            await script.publishProgress(snapshot, reject: true)
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.progress(snapshot.review)
            _ = try await session.mark(request)
            #expect(session.progressIssues[request.id] != nil)
            #expect(session.latestDecisionReceipt == nil)
            #expect(!session.uncertainProgress.contains(request.id))
            #expect(session.acceptedProgress.isEmpty)
            await script.publishProgress(snapshot, reject: false)
            await script.pauseNext()
            let late = Task { try await session.retryProgress(request.id) }
            await script.waitUntilPaused()
            try await session.disconnect()
            await script.resume()
            await #expect(throws: ReviewClientError.superseded) { try await late.value }
            #expect(session.acceptedProgress.isEmpty)
            #expect(session.savedProgress(snapshot.review) == nil)
        }
    }

    @Test func oneUncertainMarkDoesNotBlockOtherFilesOrDuplicateVisits() async throws {
        try await withStore { _, _, _, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let review = ProgressReview.plan(.init(reviewID: first.id, pageID: "one"))
            func action(_ file: String, _ action: ProgressAction) -> ProgressWrite {
                .init(
                    target: .init(
                        review: review,
                        fileID: file,
                        fingerprint: "a",
                        generation: UUID(),
                    ),
                    action: action,
                )
            }
            let held = action("large", .review)
            let next = action("small", .review)
            let visit = action("small", .opened)
            let unknown = try await session.mark(held)
            #expect(unknown == nil)
            #expect(session.progressIssues[held.id] != nil)
            let accepted = try await session.mark(next)
            #expect(accepted?.applied == true)
            _ = try await session.mark(visit)
            #expect(session.latestDecisionReceipt == accepted)
            #expect(session.pendingProgress.map(\.id) == [held.id])
            try await session.retryProgress(held.id)
            #expect(session.pendingProgress.isEmpty)
            #expect(await script.progressAttempts == [held.id, next.id, visit.id, held.id])
        }
    }

    @Test func withdrawingARefusedSendDuringAnotherDeliveryNeverPostsIt() async throws {
        try await withStore { _, store, vault, script, session in
            let review = ReviewSummary(id: "one", title: "Plan", series: "first", digest: "a")
            let page = ReviewChanges(reviews: [review], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let first = DiscussionMutation(action: .resolve(threadID: "a", expected: "current"))
            let second = DiscussionMutation(action: .resolve(threadID: "b", expected: "old"))
            try await session.update(review.id, schedulingPull: false) { box in
                try box.enqueue(first, draft: nil)
                try box.enqueue(second, draft: nil)
                try box.refuse(second, because: .conflict("Reopened"))
            }

            await script.holdSend(first)
            await script.enqueue(page)
            await script.enqueue(page)
            let refresh = Task { await session.refresh() }
            await script.waitUntilPaused()
            do {
                try await session.discardPending(second.id, reviewID: review.id)
            } catch {
                await script.resume()
                await refresh.value
                throw error
            }
            await script.resume()
            await refresh.value

            #expect(await script.attempts() == [first.id])
            let scope = try #require(vault.load()?.scope)
            let saved = try #require(try await store.queues(scope: scope)[review.id])
            #expect(saved.sends.isEmpty)
            #expect(saved.receipt(for: first.id)?.eventID == first.id)
            #expect(saved.receipt(for: second.id) == nil)
        }
    }

    @Test func refusalSurvivesRefreshAndRemovalPurgesPrivateState() async throws {
        try await withStore { _, store, vault, script, session in
            let review = ReviewSummary(
                id: "one",
                title: "Plan",
                series: "first",
                digest: "a",
            )
            let page = ReviewChanges(reviews: [review], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let mutation = DiscussionMutation(action: .resolve(threadID: "t", expected: "old"))
            try await session.submit(mutation, reviewID: "one")
            await session.refresh()
            await script.declineNext()
            await script.enqueue(page)
            await session.refresh()
            await script.enqueue(page)
            await session.refresh()
            #expect(session.outbox("one").sends.first?.refusal == "Reopened")
            #expect(await script.attempts() == [mutation.id])
            _ = try await session.discussion("one")
            #expect(try await session.clearance("one").signOff.status == "clear")
            await script.takeOffline()
            let offline = try await session.clearance("one")
            #expect(offline.checkedAt == "then")
            #expect(offline.signOff.status == "unknown")
            #expect(offline.completion.status == "unknown")
            #expect(try await session.discussion("one").digest == "checked")
            await script.enqueue(.init(reviews: [], removed: ["one"], cursor: "2", reset: false))
            await session.refresh()
            #expect(session.outbox("one").sends.isEmpty)
            let scope = try #require(vault.load()?.scope)
            #expect(try await store.queues(scope: scope).isEmpty)
        }
    }

    @Test func incompletePagesRetainCheckpointAndRestartFromLastCompleteCursor() async throws {
        try await withStore { url, _, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let content = try await session.read(first.id, allowOlderCopy: false)
            let bytes = try await session.image(
                reviewID: first.id,
                digest: first.digest,
                assetID: "image",
            )
            await script.enqueue(.init(
                reviews: [second],
                removed: [],
                cursor: "partial",
                reset: true,
                more: true,
            ))
            await session.refresh()
            #expect(session.reviews == [first])
            await session.shutdown()

            let store = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
            let restored = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restored.restore()
            #expect(restored.reviews == [first])
            await script.takeOffline()
            #expect(try await restored.read(first.id, allowOlderCopy: true) == content)
            #expect(try await restored.read(first.id, allowOlderCopy: false) == content)
            #expect(try await restored.image(
                reviewID: first.id,
                digest: first.digest,
                assetID: "image",
            ) == bytes)
            await script.enqueue(.init(
                reviews: [],
                removed: [],
                cursor: "new",
                reset: true,
                more: true,
            ))
            await script.enqueue(.init(reviews: [second], removed: [], cursor: "2", reset: false))
            await restored.refresh()
            #expect(restored.reviews == [second])
            #expect(await script.cursors == [nil, "1", "partial", "1", "new"])
            let scope = try #require(vault.load()?.scope)
            #expect(try await store.content(scope: scope, review: first.id, digest: nil) == nil)
            #expect(try await store.image(
                scope: scope,
                review: first.id,
                digest: first.digest,
                asset: "image",
            ) == nil)
        }
    }

    @Test func missedHintsRecoverByVersionAndManualRefreshStillScans() async throws {
        try await withStore { _, _, _, script, session in
            var versions = ReviewVersions()
            await script.publish(versions)
            await script.connectInbox()
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let reads = await script.inboxReads
            let visible = session.pullRefresh
            await session.checkForChanges()
            #expect(await script.versionReads == 2)
            #expect(await script.inboxReads == reads)
            versions.inbox = UUID()
            await script.publish(versions)
            await session.checkForChanges()
            #expect(await script.inboxReads == reads + 1)
            #expect(await script.cursors == [nil])
            #expect(session.pullRefresh == visible)

            versions.plans = UUID()
            await script.publish(versions)
            await script.fail(.server(503))
            await session.checkForChanges()
            await script.enqueue(.init(reviews: [second], removed: [], cursor: "2", reset: true))
            await session.checkForChanges()
            #expect(session.reviews.map(\.id) == [second.id])
            #expect(await script.indexedReads == 2)

            await script.enqueue(.init(reviews: [], removed: [], cursor: "2", reset: false))
            await session.refresh()
            #expect(await script.cursors == [nil, "1", "1", "2"])
            #expect(await script.indexedReads == 2)
            #expect(session.pullRefresh != visible)
        }
    }

    @Test func unchangedVersionsStillRecoverVisibleReadsAndRespectAnOverlappingManualScan(
    ) async throws {
        try await withStore { _, _, _, script, session in
            let start = ContinuousClock.now
            session.clockNow = { start }
            await script.publish(ReviewVersions())
            await script.connectInbox()
            let page = ReviewChanges(reviews: [first], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let previous = session.pullRefresh
            await session.handle(URLError(.notConnectedToInternet))
            await script.enqueue(page)
            await session.checkForChanges()
            #expect(session.pullRefresh != previous)
            let restored = session.pullRefresh
            session.clockNow = { start.advanced(by: .seconds(61)) }
            await script.enqueue(page)
            await script.enqueue(page)
            await script.pauseNext()
            let poll = Task { await session.checkForChanges() }
            await script.waitUntilPaused()
            let manual = Task { await session.refresh() }
            await Task { await script.resume() }.value
            await poll.value
            await manual.value
            #expect(session.pullRefresh != restored)
            #expect(await script.cursors.count == 4)
            #expect(await script.indexedReads == 2)
        }
    }

    @Test func overlappingHintsCoalesceAndRevocationPurgesGrant() async throws {
        try await withStore { _, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let scope = try #require(vault.load()?.scope)
            _ = try await session.read(first.id, allowOlderCopy: false)
            await script.pauseNext()
            await script.enqueue(.init(reviews: [second], removed: [], cursor: "2", reset: false))
            await script.fail(.rejected)
            let firstPull = Task { await session.refresh() }
            await script.waitUntilPaused()
            let hint = Task { await session.refresh() }
            // Both tasks are on MainActor. Submit release behind the hint so
            // it deterministically arrives while the first pull is suspended.
            let release = Task { await script.resume() }
            await release.value
            await hint.value
            await firstPull.value
            #expect(await script.cursors == [nil, "1", "2"])
            #expect(!session.paired)
            #expect(vault.load() == nil)
            #expect(session.reviews.isEmpty)
            #expect(try await store.content(scope: scope, review: first.id, digest: nil) == nil)
        }
    }

    @Test func explicitRemovalSurvivesInterruptedCatchUp() async throws {
        try await withStore { _, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            _ = try await session.read(first.id, allowOlderCopy: false)
            await script.enqueue(.init(
                reviews: [second],
                removed: [first.id],
                cursor: "partial",
                reset: false,
                more: true,
            ))
            await session.refresh()
            let scope = try #require(vault.load()?.scope)
            #expect(session.reviews.isEmpty)
            #expect(try await store.load(scope: scope).cursor == "1")
            #expect(try await store.content(scope: scope, review: first.id, digest: nil) == nil)
        }
    }

    @Test func onlyConnectivityFailuresAllowPlanFallback() async throws {
        try await withStore { _, _, _, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let draft = try await session.read(first.id, allowOlderCopy: false)
            let discussion = try await session.discussion(first.id)
            let report = try await session.clearance(first.id)

            // An exact digest uses the cache before the transport. Advance the
            // authorized draft so a fallback would substitute different bytes.
            let newer = ReviewSummary(
                id: first.id,
                title: first.title,
                series: first.series,
                digest: "newer",
            )
            await script.enqueue(.init(reviews: [newer], removed: [], cursor: "2", reset: false))
            await session.refresh()
            #expect(session.reviews == [newer])

            for error in [
                URLError(.serverCertificateUntrusted),
                URLError(.serverCertificateHasBadDate),
            ] {
                await script.failPlanReads(error)
                await #expect(throws: error) { try await session.clearance(first.id) }
                await #expect(throws: error) { try await session.discussion(first.id) }
                await #expect(throws: error) {
                    try await session.read(first.id, allowOlderCopy: true)
                }
                #expect(!session.connection.isOffline)
            }

            await script.takeOffline()
            let unknown = try await session.clearance(first.id)
            #expect(session.connection.isOffline)
            #expect(unknown.checkedAt == report.checkedAt)
            #expect(unknown.signOff.status == "unknown")
            #expect(unknown.completion.status == "unknown")
            #expect(session.outbox(first.id).lastCheck == report)
            #expect(try await session.discussion(first.id) == discussion)
            #expect(try await session.read(first.id, allowOlderCopy: true) == draft)
            await #expect(throws: URLError(.notConnectedToInternet)) {
                try await session.read(first.id, allowOlderCopy: false)
            }
        }
    }

    @Test func savedVersionsRemainDistinctFromDraftFallbackAndHistoryIsScoped() async throws {
        try await withStore { _, store, vault, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            let scope = try #require(vault.load()?.scope)
            let named = ReviewRevision(
                id: "v1",
                title: "First",
                author: "Author",
                explanation: "Reason",
                digest: "old",
                created: .distantPast,
                parents: [],
                base: nil,
                order: ["v1"],
                changes: [.init(path: "README.md", parent: nil, before: nil, after: "one")],
            )
            let updated = ReviewSummary(
                id: first.id,
                title: first.title,
                series: first.series,
                digest: first.digest,
                historyDigest: "h1",
                historyIssue: "A later capture is damaged.",
            )
            await script.publish([named])
            await script.enqueue(.init(reviews: [updated], removed: [], cursor: "2", reset: false))
            await session.refresh()
            #expect(session.reviews == [updated])
            #expect(try await session.history(first.id) == [named])
            #expect(try await store
                .history(scope: scope, review: first.id, digest: "h1") == [named])
            #expect(try await store.history(scope: scope, review: first.id, digest: "h2") == nil)
            let archived = try await session.read(first.id, allowOlderCopy: false, revision: named)
            await script.takeOffline()
            #expect(try await session.history(first.id) == [named])
            #expect(try await session
                .read(first.id, allowOlderCopy: false, revision: named) == archived)
            await #expect(throws: URLError.self) { try await session.read(
                first.id,
                allowOlderCopy: true,
            ) }
            try await session.disconnect()
            #expect(try await store.history(scope: scope, review: first.id, digest: "h1") == nil)
        }
    }

    @Test func retiredPullCannotPublishIntoReplacementPairing() async throws {
        try await withStore { _, _, _, script, session in
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            try await pair(session)
            await script.pauseNext()
            await script.enqueue(.init(reviews: [second], removed: [], cursor: "old", reset: true))
            let old = Task { await session.refresh() }
            await script.waitUntilPaused()
            try await session.disconnect()
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "new", reset: true))
            try await pair(session)
            await script.resume()
            await old.value
            #expect(session.reviews == [first])
        }
    }

    @Test func wrongBuildCannotReplaceStoredTrust() async throws {
        try await withStore { _, _, vault, script, session in
            await script.declinePairing(.differentBuild("older"))
            await #expect(throws: ReviewClientError.differentBuild("older")) {
                try await pair(session)
            }
            #expect(vault.load() == nil)
            #expect(!session.paired)
        }
    }

    @Test func consumedCodeSurvivesLostFirstPullAndReconnectsOnLaunch() async throws {
        try await withStore { _, store, vault, script, session in
            try await pair(session)
            #expect(vault.load()?.endpoint == session.endpoint)
            #expect(session.paired && session.reviews.isEmpty)
            await session.shutdown()
            await script.declinePairing(.invalidCode)
            let restored = ReviewSession(
                store: store,
                vault: vault,
                redeem: script.redeem,
                connect: { _ in script },
            )
            try await restored.restore()
            await script.enqueue(.init(reviews: [first], removed: [], cursor: "1", reset: true))
            await restored.refresh()
            #expect(restored.reviews == [first])
            await restored.shutdown()
        }
    }

    @Test func retiringDuringCodeExchangeCannotRestoreTheOldSession() async throws {
        try await withStore { _, _, vault, script, session in
            await script.pauseNext()
            let pairing = Task { try await pair(session) }
            await script.waitUntilPaused()
            await #expect(throws: ReviewClientError.superseded) { try await pair(session) }
            await session.shutdown()
            await script.resume()
            await #expect(throws: ReviewClientError.superseded) { try await pairing.value }
            #expect(vault.load() == nil)
            #expect(!session.paired)
        }
    }

    @Test func unavailableCheckpointKeepsTheSendReadyForNormalRefresh() async throws {
        try await withStore { _, _, _, script, session in
            let page = ReviewChanges(reviews: [first], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let send = DiscussionMutation(action: .resolve(threadID: "thread", expected: "current"))
            try await session.update(first.id, schedulingPull: false) {
                try $0.enqueue(send, draft: nil)
            }
            await script.rejectSends(.server(503))
            await script.enqueue(page)
            await session.refresh()
            let pending = session.outbox(first.id)
            #expect(await script.attempts() == [send.id])
            #expect(pending.readyToSend == [send])
            #expect(pending.receipt(for: send.id) == nil)

            await script.rejectSends(nil)
            await script.enqueue(page)
            await script.enqueue(page)
            await session.refresh()
            let saved = session.outbox(first.id)
            #expect(await script.attempts() == [send.id, send.id])
            #expect(saved.receipt(for: send.id)?.eventID == send.id)
            #expect(saved.sends.isEmpty)
        }
    }

    @Test func onlyConfirmedRevocationClearsQueuedWork() async throws {
        try await withStore { _, store, vault, script, session in
            let page = ReviewChanges(reviews: [first], removed: [], cursor: "1", reset: true)
            await script.enqueue(page)
            try await pair(session)
            let scope = try #require(vault.load()?.scope)
            let pending = DiscussionMutation(action: .resolve(threadID: "thread", expected: "old"))
            try await session.update(first.id, schedulingPull: false) { try $0.enqueue(
                pending,
                draft: nil,
            ) }
            let failures: [ReviewClientError] = [
                .server(401),
                .server(403),
                .differentBuild("newer"),
                .rejected,
            ]
            for failure in failures {
                await script.enqueue(page)
                await script.rejectSends(failure)
                await session.refresh()
                guard case let .interrupted(error) = session.connection else {
                    Issue.record("A refused connection must stop queued writes")
                    return
                }
                #expect(error as? ReviewClientError == failure)
                if failure != .rejected {
                    #expect(session.outbox(first.id).sends.map(\.mutation) == [pending])
                    #expect(vault.load() != nil)
                }
            }
            #expect(!session.paired)
            #expect(vault.load() == nil)
            #expect(session.reviews.isEmpty)
            #expect(try await store.queues(scope: scope).isEmpty)
            await script.enqueue(page)
            try await pair(session)
            #expect(session.outbox(first.id).sends.isEmpty)
            #expect(await script.attempts() == Array(repeating: pending.id, count: failures.count))
        }
    }
}

@Test func privateCodeSavesRemainScopedAcrossRestart() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let url = root.appending(path: "test.store")
    let store = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
    let read = PullRead(
        id: PullID(repository: "a/b", number: 2),
        registration: UUID(),
        comparison: "pin",
        fileID: "f",
    )
    let anchor = CodeAnchor(
        target: read,
        commit: "head",
        path: "f",
        side: nil,
        lines: nil,
        quote: "",
    )
    let draft = CodeDraft(
        id: UUID(),
        version: UUID(),
        parent: nil,
        anchor: anchor,
        threadID: nil,
        body: "private",
        includesAgentText: false,
    )
    try await store.queueCode(draft, scope: "one")
    try await store.queueCode(draft, scope: "one")
    try await store.updateDownloads(.clear, scope: "one")
    let restored = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
    #expect(try await restored.pendingCode("one") == [draft])
    #expect(try await restored.pendingCode("two").isEmpty)
    try await restored.deliveredCode(draft.version, scope: "one")
    #expect(try await restored.pendingCode("one").isEmpty)
}

@Test func pendingMarksAndBookmarkSequenceSurviveDeviceRestart() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let url = root.appending(path: "progress.store")
    let store = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
    let review = ProgressReview.plan(ReviewDestination(
        reviewID: "review",
        pageID: "page",
        digest: "one",
    ))
    let target = ProgressTarget(
        review: review,
        fileID: "page",
        fingerprint: "first",
        generation: UUID(),
    )
    let write = ProgressWrite(target: target, action: .review)
    _ = try await store.updateProgress("one") { queue in
        queue.sequence = 42
        queue.writes = [write]
        queue.problems[write.id] = "Changed"
    }
    let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
    let recovered = try await reopened.progressQueue("one")
    #expect(recovered.sequence == 42)
    #expect(recovered.writes == [write])
    #expect(recovered.problems[write.id] == "Changed")
    #expect(try await reopened.progressQueue("other").writes.isEmpty)
}
