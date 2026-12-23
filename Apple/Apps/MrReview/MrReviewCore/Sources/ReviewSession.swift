import Foundation
import MrReviewAPI
import Observation
import OSLog

/// Shared by every window. Each window pins the particular document it is
/// reading. Only a successful catch-up publishes a new library and checkpoint.
@MainActor @Observable
public final class ReviewSession {
    public enum Connection {
        case unpaired
        case checking
        case current(Period)
        case interrupted(any Error)

        /// One uninterrupted stretch of successful syncs. A parked review
        /// may miss an outage entirely and resume with the same plan digest.
        public struct Period: Hashable, Sendable {
            private let id = UUID()
            public init() {}
        }

        public var currentPeriod: Period? {
            switch self {
                case let .current(period): period
                case .unpaired, .checking, .interrupted: nil
            }
        }
    }

    struct Grant: Sendable {
        let pairing: ReviewPairing
        var endpoint: URL {
            pairing.endpoint
        }

        var scope: String {
            pairing.scope
        }

        let transport: any ReviewTransport
    }

    /// Each generation owns its senders. A late reply releases only the sender
    /// it started with, even if another pairing is already draining the same queue.
    @MainActor final class QueueSenders {
        struct CodeDrain {
            var needsAnotherPass = false
        }

        var code: CodeDrain?
        var inboxRevision: UInt64?
        var sendingInbox = false
        var sendingProgress = false
    }

    @ObservationIgnored private(set) var senders = QueueSenders()
    @ObservationIgnored var notices: ReviewNotices?
    @ObservationIgnored var notificationFailure: (any Error)?
    public internal(set) var notificationsEnabled = false
    public var notificationIssue: String?
    public var inboxTarget: InboxDelivery?
    let store: DeviceStore
    private let vault: any PairingVault
    typealias Redeem = @Sendable (ReviewServer, ReviewPairRequest) async throws -> ReviewPairing
    private let redeem: Redeem
    private let connect: @Sendable (ReviewPairing) -> any ReviewTransport
    private(set) var grant: Grant?
    // A suspended credential may retry the handshake, but no reader or
    // writer can use it to reopen work under the retired generation.
    private var suspended: Grant?
    public var recovering: Bool {
        suspended != nil
    }

    private var library = Library()
    var queues: [String: ReviewOutbox] = [:]
    public private(set) var connection = Connection.unpaired
    public private(set) var generation = UUID()
    public internal(set) var pullRegistrations: Set<UUID>?
    public internal(set) var pullRefresh = UUID()
    public internal(set) var ruleRefresh = UUID()
    @ObservationIgnored var bookmarkMoves = BookmarkMoves()
    public internal(set) var progressRefresh = UUID()
    public internal(set) var pendingProgress = [ProgressWrite]()
    public internal(set) var progressIssues = [UUID: String]()
    public internal(set) var acceptedProgress = [ProgressWrite]()
    // Only a live initiating window needs a receipt to offer a brief Undo.
    // Restoring the persistent queue must not replay a confirmation.
    public internal(set) var latestDecisionReceipt: ProgressReceipt?
    public internal(set) var uncertainProgress = Set<UUID>()
    public internal(set) var decisionPaths = [UUID: String]()
    var progressSnapshots = [ProgressReview: ProgressSnapshot]()
    @ObservationIgnored var displayedProgressRevision: UInt64?
    public internal(set) var pendingInbox = [InboxRequest]()
    var openedPulls = [UUID: Set<PullID>]()
    public internal(set) var supportsOpenReceipts: Bool?
    public internal(set) var inboxIssues = [UUID: String]()
    public internal(set) var recoveredText = [UUID: String]()
    public internal(set) var inboxAccess = UUID()
    var inboxRead = UUID()
    @ObservationIgnored var readingInbox: Task<InboxPage, Error>?
    var refusedCodeSaves = [UUID: CodeDraftProblem]()
    var sourceRead = UUID()
    public internal(set) var inboxPage: InboxPage?
    public internal(set) var inboxFailure: (any Error)?
    public internal(set) var showingSavedInbox = false
    public internal(set) var localCodeRefresh = UUID()
    public internal(set) var savedListings = [PullListing]()
    @ObservationIgnored let ruleReads = SharedReads<RuleRead, PullRuleResult>()
    @ObservationIgnored let listingReads = SharedReads<UUID, [PullListing]>()
    @ObservationIgnored let snippets = SyntaxSnippets()
    @ObservationIgnored let fileReads = SharedReads<PullRowKey, PullPayload>()
    public private(set) var changingPairing = false
    public var paired: Bool {
        grant != nil || recovering
    }

    public var endpoint: URL? {
        (grant ?? suspended)?.endpoint
    }

    public var reviews: [ReviewSummary] {
        library.reviews
    }

    public var checked: Date? {
        library.checked
    }

    @ObservationIgnored private var active = false
    @ObservationIgnored private var polling: Task<Void, Never>?
    @ObservationIgnored private var observing: Task<Void, Never>?
    @ObservationIgnored private var pulling: Task<Void, Never>?
    @ObservationIgnored private var needsAnotherPull = false
    @ObservationIgnored private var requestedScan = false
    @ObservationIgnored private var observed: ReviewVersions?
    @ObservationIgnored private var retryInbox = false
    @ObservationIgnored var clockNow: () -> ContinuousClock.Instant = { .now }
    enum Wakeup: Hashable, Sendable {
        case poll
        case reconnect
    }

    typealias DiscussionWork = @MainActor @Sendable () async -> Void

    /// A saved edit can request a pull after its editor has gone away. The
    /// caller scheduling that work also owns it until the pull completes.
    @ObservationIgnored var scheduleDiscussion: (@escaping DiscussionWork) -> Void = { work in
        Task { await work() }
    }

    @ObservationIgnored var waitForWakeup: @Sendable (Wakeup, Duration) async throws
        -> Void = { _, delay in
            try await Task.sleep(for: delay)
        }

    @ObservationIgnored private var lastReconciliation: ContinuousClock.Instant?
    private static let log = Logger(subsystem: "com.stuff.mrreview", category: "connection")

    init(
        store: DeviceStore,
        vault: any PairingVault,
        redeem: @escaping Redeem,
        connect: @escaping @Sendable (ReviewPairing) -> any ReviewTransport,
    ) {
        self.store = store
        self.vault = vault
        self.redeem = redeem
        self.connect = connect
    }

    public static func open() async throws -> ReviewSession {
        // Keychain can survive removing the app or its private directory. Never
        // silently reuse the previous device identity for a newly created store.
        let vault = KeychainVault()
        do {
            _ = try FileManager.default.attributesOfItem(atPath: ReviewStorage.storeURL.path)
        } catch let error as CocoaError
            where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile
        {
            if let saved = try vault.load(), saved.pendingDevice == nil {
                try vault.replace(with: saved.preparingReset())
            }
        }
        let store = try await openStore()
        let session = ReviewSession(
            store: store,
            vault: vault,
            redeem: PairedTransport.redeem(server:request:),
            connect: { PairedTransport($0) },
        )
        try await session.restore()
        ReviewNotices.live.attach(session)
        return session
    }

    @concurrent private static func openStore() async throws -> DeviceStore {
        try DeviceStore(modelContainer: ReviewStorage.makeContainer())
    }

    func restore() async throws {
        guard let saved = try vault.load() else { return }
        if try await store.needsRecovery(saved) {
            suspended = Grant(pairing: saved, transport: connect(saved))
            recoveredText = try await store.suspend(saved)
            connection = .checking
            return
        }
        library = try await store.load(scope: saved.scope)
        queues = try await store.queues(scope: saved.scope)
        let inbox = try await store.inboxQueue(saved.scope)
        try presentQueue(inbox, epoch: generation)
        recoveredText = try await store.recovered(saved.scope)
        let progress = try await store.progressQueue(saved.scope)
        try displayProgress(progress, epoch: generation)
        pullRegistrations = try await Set(store.pullSources(scope: saved.scope).map(\.registration))
        if let page = retainedInbox(inbox) {
            inboxPage = page
            showingSavedInbox = true
        }
        // A malformed disposable listing must not prevent pairing recovery.
        savedListings = await (try? store.savedListings(scope: saved.scope)) ?? []
        grant = Grant(pairing: saved, transport: connect(saved))
        connection = .checking
    }

    public func pair(server: ReviewServer, request: ReviewPairRequest) async throws {
        guard !changingPairing, !paired else { throw ReviewClientError.superseded }
        changingPairing = true
        defer { changingPairing = false }
        let epoch = generation
        do {
            let pairing = try await redeem(server, request)
            try Task.checkCancellation()
            guard epoch == generation else { throw ReviewClientError.superseded }
            // Redemption consumes the code. Save the verified credential before
            // the first pull so a dropped connection can resume without pairing again.
            try vault.replace(with: pairing)
            grant = Grant(
                pairing: pairing,
                transport: connect(pairing),
            )
            generation = UUID()
            notices?.attach(self)
            connection = .checking
            startIfNeeded()
        } catch {
            Self.log.error("Could not finish pairing. No private request data was logged.")
            throw error
        }
    }

    public func disconnect() async throws {
        guard !changingPairing else { throw ReviewClientError.superseded }
        changingPairing = true
        defer { changingPairing = false }
        let scope = (grant ?? suspended)?.scope
        retire()
        do { try vault.replace(with: nil) }
        catch {
            // Even if Keychain is locked, a revoked grant must not reopen
            // private bytes from the previous checkpoint at cold launch.
            try await store.clear(retiring: scope)
            throw error
        }
        ReviewStorage.cancelScheduledReset()
        try await store.clear(retiring: scope)
    }

    public func setActive(_ value: Bool) {
        active = value
        if value {
            notices?.foreground(self)
            startIfNeeded()
        } else {
            stopObservers()
        }
    }

    public func shutdown() async {
        let tasks = [polling, observing, pulling].compactMap(\.self)
        retire()
        for task in tasks {
            await task.value
        }
    }

    private func retire() {
        observed = nil
        lastReconciliation = nil
        retryInbox = false
        requestedScan = false
        notices?.retire(self)
        generation = UUID()
        bookmarkMoves = BookmarkMoves()
        inboxAccess = UUID()
        invalidateInbox()
        pendingInbox = []
        openedPulls = [:]
        inboxIssues = [:]
        recoveredText = [:]
        pendingProgress = []
        progressIssues = [:]
        refusedCodeSaves = [:]
        acceptedProgress = []
        latestDecisionReceipt = nil
        uncertainProgress = []
        decisionPaths = [:]
        progressSnapshots = [:]
        displayedProgressRevision = nil
        senders = QueueSenders()
        progressRefresh = UUID()
        pullRegistrations = nil
        ruleReads.cancel()
        listingReads.cancel()
        fileReads.cancel()
        snippets.clear()
        savedListings = []
        pullRefresh = UUID()
        grant = nil
        suspended = nil
        library = Library()
        queues.removeAll()
        connection = .unpaired
        stopObservers()
        pulling?.cancel()
        pulling = nil
        needsAnotherPull = false
    }

    private func stopObservers() {
        polling?.cancel()
        polling = nil
        observing?.cancel()
        observing = nil
    }

    private func startIfNeeded(afterFailure: Bool = false) {
        // Foregrounding during recovery would start polling without a socket.
        // Let the handshake finish and start both against the replacement.
        guard active, paired, polling == nil, !(recovering && changingPairing) else { return }
        let epoch = generation
        let wait = waitForWakeup
        polling = Task { [weak self] in
            if afterFailure {
                do { try await wait(.poll, .seconds(15)) } catch { return }
            }
            while !Task.isCancelled, self?.generation == epoch {
                await self?.checkForChanges()
                do { try await wait(.poll, .seconds(15)) } catch { return }
            }
        }
        guard let grant else { return }
        observing = Task { [weak self] in
            var delay = 1
            while !Task.isCancelled, self?.generation == epoch {
                do {
                    try await grant.transport.observe { [weak self] in
                        await self?.hint(for: epoch)
                    }
                } catch {
                    if Task.isCancelled {
                        return
                    }
                    Self.log.debug("Live updates unavailable. Continuing REST refresh.")
                }
                do { try await wait(.reconnect, .seconds(delay)) } catch { return }
                delay = min(30, delay * 2)
            }
        }
    }

    private func hint(for epoch: UUID) async {
        guard active, generation == epoch else { return }
        await checkForChanges()
    }

    public func refresh() async {
        requestedScan = true
        await checkForChanges()
    }

    func checkForChanges() async {
        guard !changingPairing, let grant = grant ?? suspended else { return }
        if let pulling {
            needsAnotherPull = true
            await pulling.value
            return
        }
        let epoch = generation
        let task = Task {
            defer {
                if generation == epoch {
                    pulling = nil
                }
            }
            guard generation == epoch else { return }
            if recovering {
                await replaceStores(grant)
                return
            }
            repeat {
                needsAnotherPull = false
                do {
                    let scan = requestedScan
                    requestedScan = false
                    do {
                        try await reconcile(grant, epoch: epoch, scan: scan)
                    } catch ReviewClientError.replacedStore {
                        guard generation == epoch else { return }
                        await replaceStores(grant)
                        return
                    }
                    guard generation == epoch else { return }
                    if connection.currentPeriod == nil {
                        connection = .current(.init())
                    }
                } catch {
                    guard generation == epoch else { return }
                    await handle(error)
                }
            } while generation == epoch && needsAnotherPull
        }
        pulling = task
        await task.value
    }

    /// Only a confirmed reset (or this device's saved replacement request)
    /// enters here. A mismatch, unknown token or transport failure leaves all
    /// queues alone. Fetch through a separate transport so cached 304 bodies
    /// from the previous store cannot enter the new inventory.
    private func replaceStores(_ previous: Grant) async {
        guard !changingPairing else { return }
        changingPairing = true
        let original = previous.pairing
        let copies = recoveredText

        // Retire before the first suspension. Even a completed inbox save may
        // still be waiting to publish on the main actor. Detach the current pull
        // so retirement cannot cancel its own replacement handshake.
        if recovering {
            stopObservers()
        } else {
            pulling = nil
            retire()
            suspended = previous
            recoveredText = copies
        }
        connection = .checking
        let transition = generation
        do {
            let text = try await store.suspend(original)
            guard generation == transition else { throw ReviewClientError.superseded }
            // Keep expanded copies stable during background retries.
            if recoveredText.values.sorted() != text.values.sorted() {
                recoveredText = text
            }
            let replacement = try await previous.transport.recoverGeneration()
            guard replacement.device == (original.pendingDevice ?? original.generation.device),
                  replacement != original.generation
            else { throw ReviewClientError.invalidResponse }
            guard generation == transition else { throw ReviewClientError.superseded }
            let pairing = ReviewPairing(
                server: original.server,
                token: original.token,
                generation: replacement,
            )
            let next = Grant(pairing: pairing, transport: connect(pairing))
            let snapshot = try await Self.collect(Library(), from: next.transport, scan: true)
            guard generation == transition else { throw ReviewClientError.superseded }
            let recovered = try await store.replace(
                previous: original,
                pairing: pairing,
                snapshot: snapshot,
            )
            guard generation == transition else { throw ReviewClientError.superseded }
            try vault.replace(with: pairing)
            recoveredText = recovered
            library = snapshot
            suspended = nil
            grant = next
            notices?.attach(self)
            connection = .checking
            changingPairing = false
            startIfNeeded()
        } catch {
            changingPairing = false
            guard generation == transition else { return }
            await handle(error)
            startIfNeeded(afterFailure: true)
        }
    }

    /// Sample before reading. A change during any await remains visible on
    /// the next poll even if its socket hint was lost. A failed pass never
    /// advances the checkpoint. Clock-driven reminders and access expiry
    /// still need reconciliation when no stored object changed.
    private func reconcile(_ grant: Grant, epoch: UUID, scan: Bool) async throws {
        let versions = try await grant.transport.versions()
        guard generation == epoch else { throw ReviewClientError.superseded }
        let due = lastReconciliation.map { $0.duration(to: clockNow()) >= .seconds(60) } ?? true
        let reconnecting = if case .interrupted = connection {
            true
        } else {
            false
        }
        let full = scan || due || reconnecting || versions == nil || observed == nil
        let plans = full || versions?.plans != observed?.plans
        let pulls = full || versions?.pulls != observed?.pulls
        if plans {
            try await reconcilePlans(grant, epoch: epoch, scan: scan)
        }
        if plans || queues.values
            .contains(where: { !$0.sends.isEmpty || !$0.changes.isEmpty || $0.syncIssue != nil }),
           try await synchronizeDiscussion(
               grant,
               epoch: epoch,
           )
        {
            needsAnotherPull = true
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
        if pulls || versions?.rules != observed?.rules {
            try await refreshPullSources(grant, epoch: epoch)
            guard generation == epoch else { throw ReviewClientError.superseded }
            // Retry visible readers on reconnect and on the safety pass.
            // A failed window read need not change any server version.
            if pulls {
                pullRefresh = UUID()
            }
        }
        // Pending code work is stored on disk and can survive a relaunch.
        try await drainCode(grant, epoch: epoch)
        if plans || pulls || versions?.progress != observed?.progress || !pendingProgress.isEmpty {
            try await refreshProgress(grant, epoch: epoch)
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
        if full || retryInbox || versions?.inbox != observed?.inbox || !pendingInbox.isEmpty {
            // A read started before our version sample could describe the
            // previous Home. Finish its pending writes before reading again.
            if let older = readingInbox {
                _ = try? await older.value
            }
            guard generation == epoch else { throw ReviewClientError.superseded }
            do {
                _ = try await freshInbox()
                guard generation == epoch else { throw ReviewClientError.superseded }
                retryInbox = false
            } catch {
                guard generation == epoch else { throw ReviewClientError.superseded }
                if let client = error as? ReviewClientError {
                    switch client {
                        case .rejected, .differentBuild, .replacedStore: throw client
                        default: break
                    }
                }
                // Retry Home independently. A failed projection must not
                // disable the plan reader or hide a future invalidation.
                retryInbox = true
            }
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
        observed = versions
        if full {
            lastReconciliation = clockNow()
        }
    }

    private func reconcilePlans(_ grant: Grant, epoch: UUID, scan: Bool) async throws {
        let next = try await Self.collect(library, from: grant.transport, scan: scan) { removals in
            try await self.removeAccess(removals, epoch: epoch, scope: grant.scope)
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
        try await store.save(next, scope: grant.scope)
        guard generation == epoch else { throw ReviewClientError.superseded }
        let lost = !Set(reviews.map(\.id)).isSubset(of: Set(next.reviews.map(\.id)))
        library = next
        if lost {
            try await restrictInbox(grant, epoch: epoch)
        }
        let recovered = try await store.recovered(grant.scope)
        guard generation == epoch else { throw ReviewClientError.superseded }
        recoveredText = recovered
        pruneQueues()
    }

    /// A later page can fail after an explicit removal. Hide and purge the
    /// inaccessible rows immediately, keeping the last complete cursor so
    /// the uncommitted additions will be replayed on the next pull.
    private func removeAccess(_ ids: Set<String>, epoch: UUID, scope: String) async throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        guard reviews.contains(where: { ids.contains($0.id) }) else { return }
        library.reviews.removeAll { ids.contains($0.id) }
        pruneQueues()
        if let grant {
            try await restrictInbox(grant, epoch: epoch)
        }
        try await store.save(library, scope: scope)
        let recovered = try await store.recovered(scope)
        guard generation == epoch else { throw ReviewClientError.superseded }
        recoveredText = recovered
    }

    private nonisolated static func collect(
        _ previous: Library,
        from transport: any ReviewTransport,
        scan: Bool,
        removing: @Sendable (Set<String>) async throws -> Void = { _ in },
    ) async throws -> Library {
        var next = previous
        var visited = Set<String>()
        while true {
            try Task.checkCancellation()
            let page: ReviewChanges = if scan, visited.isEmpty {
                try await transport.changes(since: next.cursor)
            } else {
                try await transport.indexedChanges(since: next.cursor)
            }
            if !page.removed.isEmpty {
                try await removing(Set(page.removed))
            }
            try next.apply(page)
            if !page.more {
                return next
            }
            guard visited.insert(page.cursor).inserted,
                  visited.count <= 4096 else { throw ReviewClientError.invalidResponse }
        }
    }

    public func history(_ reviewID: String) async throws -> [ReviewRevision] {
        guard let grant,
              let review = reviews.first(where: { $0.id == reviewID })
        else { throw ReviewClientError.unavailable }
        guard let digest = review.historyDigest else { return [] }
        let epoch = generation
        do {
            let revisions: [ReviewRevision]
            if let cached = try await store.history(
                scope: grant.scope,
                review: reviewID,
                digest: digest,
            ) {
                revisions = cached
            } else {
                revisions = try await grant.transport.history(reviewID: reviewID, digest: digest)
                try check(epoch, reviewID)
                try await store.saveHistory(
                    revisions,
                    scope: grant.scope,
                    review: reviewID,
                    digest: digest,
                )
            }
            try check(epoch, reviewID)
            guard reviews.first(where: { $0.id == reviewID })?.historyDigest == digest
            else { throw ReviewClientError.changed }
            return revisions
        } catch {
            try check(epoch, reviewID)
            await handle(error)
            throw error
        }
    }

    /// A saved draft link may still be readable after the mini has moved on.
    /// Only an explicit request for the latest draft can substitute other bytes.
    public func linkedDraft(_ reviewID: String, digest: String) async throws -> ReviewContent {
        guard let grant, let review = reviews.first(where: { $0.id == reviewID }), !review.paused
        else { throw ReviewClientError.unavailable }
        let epoch = generation
        if let saved = try await store.content(
            scope: grant.scope,
            review: reviewID,
            digest: digest,
        ) {
            try check(epoch, reviewID)
            return saved
        }
        try check(epoch, reviewID)
        guard reviews.first(where: { $0.id == reviewID })?.digest == digest else {
            throw ReviewClientError.changed
        }
        let content = try await read(reviewID, allowOlderCopy: false)
        try check(epoch, reviewID)
        guard content.digest == digest else { throw ReviewClientError.changed }
        return content
    }

    public func read(
        _ reviewID: String,
        allowOlderCopy: Bool,
        revision: ReviewRevision? = nil,
    ) async throws -> ReviewContent {
        guard let grant,
              let review = reviews.first(where: { $0.id == reviewID })
        else { throw ReviewClientError.unavailable }
        let epoch = generation
        let digest = revision?.digest ?? review.digest
        // An exact digest is already the requested immutable input. Reopening
        // a second section of this plan must work while the service is down.
        if let exact = try await store.content(
            scope: grant.scope,
            review: reviewID,
            digest: digest,
            revision: revision?.id,
        ) {
            try check(epoch, reviewID)
            return exact
        }
        try check(epoch, reviewID)
        do {
            let value = try await grant.transport.content(
                reviewID: reviewID,
                digest: digest,
                revision: revision?.id,
            )
            try check(epoch, reviewID)
            try await store.save(
                value,
                scope: grant.scope,
                review: reviewID,
                revision: revision?.id,
            )
            try check(epoch, reviewID)
            return value
        } catch {
            try check(epoch, reviewID)
            if error is CancellationError || Task.isCancelled {
                throw error
            }
            await handle(error)
            try check(epoch, reviewID)
            if revision == nil, allowOlderCopy, error is URLError,
               let saved = try await store.content(
                   scope: grant.scope,
                   review: reviewID,
                   digest: nil,
               )
            {
                try check(epoch, reviewID)
                return saved
            }
            throw error
        }
    }

    public func image(
        reviewID: String,
        digest: String,
        assetID: String,
        revision: String? = nil,
    ) async throws -> Data {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try check(epoch, reviewID)
        if let bytes = try await store.image(
            scope: grant.scope,
            review: reviewID,
            digest: digest,
            asset: assetID,
        ) {
            try check(epoch, reviewID)
            return bytes
        }
        do {
            let bytes = try await grant.transport.image(
                reviewID: reviewID,
                digest: digest,
                assetID: assetID,
                revision: revision,
            )
            try check(epoch, reviewID)
            try await store.saveImage(
                bytes,
                scope: grant.scope,
                review: reviewID,
                digest: digest,
                asset: assetID,
            )
            try check(epoch, reviewID)
            return bytes
        } catch {
            try check(epoch, reviewID)
            if (error as? ReviewClientError) == .rejected {
                await handle(error)
            }
            throw error
        }
    }

    func check(_ epoch: UUID, _ reviewID: String) throws {
        try Task.checkCancellation()
        guard epoch == generation,
              reviews.contains(where: { $0.id == reviewID })
        else { throw ReviewClientError.superseded }
    }

    func handle(_ error: any Error) async {
        Self.log.error("A review request failed. No private request data was logged.")
        if (error as? ReviewClientError) == .rejected {
            do { try await disconnect() } catch { connection = .interrupted(error); return }
        }
        connection = .interrupted(error)
    }
}
