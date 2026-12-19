import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Observation
import Synchronization
import Testing

final class WorldVault: PairingVault {
    private let pairing = Mutex<ReviewPairing?>(nil)
    func load() -> ReviewPairing? {
        pairing.withLock { $0 }
    }

    func replace(with value: ReviewPairing?) {
        pairing.withLock { $0 = value }
    }
}

@MainActor final class WorldDevice {
    typealias Name = WorldRecording.Device
    enum Fault {
        case loseRequest
        case loseReply
        case cutReply
    }

    private enum Delivery {
        case connected
        case offline
        case hold
        case drop
    }

    let session: ReviewSession
    let vault: WorldVault
    let clock: WorldClock
    let name: Name
    private let trace: WorldRecording
    private let activity: WorldActivity
    private let network: WorldConnection
    var posts: WorldPosts?
    private var delivery = Delivery.connected
    private var draftGate: AsyncStream<Void>.Continuation?
    private var blockDraft = false
    enum HeldRead {
        case code
        case discussion
    }

    private var heldRead: HeldRead?
    private var readGate: AsyncStream<Void>.Continuation?

    func holdNextCodeRead() {
        precondition(heldRead == nil && readGate == nil)
        heldRead = .code
    }

    func holdNextDiscussion() {
        precondition(heldRead == nil && readGate == nil)
        heldRead = .discussion
    }

    func waitForHeldRead() async throws {
        try await activity.until { self.readGate != nil }
    }

    func releaseHeldRead() {
        readGate?.finish()
    }

    private func shouldHold(_ request: URLRequest) throws -> Bool {
        switch heldRead {
            case nil: return false
            case .discussion: return request.httpMethod == "GET" && request.url?
            .lastPathComponent == "discussion"
            case .code: break
        }
        if request.httpMethod == "GET" {
            return request.url?.lastPathComponent == "threads"
        }
        guard request.httpMethod == "POST", request.url?.lastPathComponent == "pulls",
              let body = request.httpBody else { return false }
        if case .code(_, .read) = try JSONDecoder()
            .decode(PullQuery.self, from: body)
        {
            return true
        }
        return false
    }

    private var subject: WorldRecording.Operation {
        switch trace.scenario {
            case .missedUpdate, .unchangedCatalog: .catalog
            default: .comment
        }
    }

    private var held: (@Sendable () async -> Void)?
    private var ready = false
    private var fault: (id: String, effect: Fault)?
    private var lastRefresh: UUID?
    private var lastSummary: ReviewSummary?
    private(set) var discussion: ReviewDiscussion? {
        didSet {
            if let discussion {
                posts?.published(discussion.threads.flatMap(\.events), on: name)
            }
        }
    }

    /// Publish through the same property as every ordinary read. Two
    /// back-to-back assignments must both be observed, even without a yield.
    func publish(_ value: ReviewDiscussion, duplicate: Bool = false) {
        if duplicate {
            discussion = ReviewDiscussion(threads: value.threads + value.threads)
        }
        discussion = value
    }

    private(set) var droppedHints = 0
    private(set) var consumedFault = false
    private(set) var deliveredPosts = [String]()
    private(set) var offlineAttempts = 0
    private(set) var retryWasComplete = false
    var head: String? {
        session.savedListings.first?.pulls.first?.head
    }

    private var scheduled = [UUID: Task<Void, Never>]()
    var idle: Bool {
        let listening = delivery == .offline ? clock.waiting(.reconnect) : ready
        return listening && scheduled.isEmpty && clock.waiting(.poll)
    }

    private final class Hooks: Sendable {
        @MainActor weak var device: WorldDevice?
        @MainActor func owner() throws -> WorldDevice {
            guard let device else { throw CancellationError() }
            return device
        }
    }

    init(
        name: Name,
        root: URL,
        listener: Listener,
        trace: WorldRecording,
        activity: WorldActivity,
        vault: WorldVault = WorldVault(),
    ) throws {
        self.vault = vault
        self.name = name
        self.trace = trace
        self.activity = activity
        let clock = WorldClock(activity)
        self.clock = clock
        let hooks = Hooks()
        let connection = WorldConnection(
            listener: listener,
            prepare: { request in
                activity.begin()
                return try await hooks.owner().prepare(request)
            },
            received: { request in try await hooks.owner().received(request) },
            deliver: { request, response, bytes in
                try await hooks.owner().deliver(request, response, bytes)
            },
            finished: { activity.end() },
            signal: { initial, changed in
                defer { activity.end() }
                try await hooks.owner().hint(initial: initial, changed: changed)
            },
        )
        network = connection
        let folder = root.appending(path: name.rawValue)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let container = try ReviewStorage.makeContainer(at: folder.appending(path: "cache.store"))
        session = ReviewSession(
            store: DeviceStore(modelContainer: container),
            vault: vault,
            redeem: { try await PairedTransport.redeem(
                server: $0,
                request: $1,
                connection: connection,
            ) },
            connect: { PairedTransport($0, connection: connection) },
        )
        session.clockNow = clock.now
        session.waitForWakeup = clock.wait
        hooks.device = self
        observePublications()
        session.scheduleDiscussion = { [weak self] work in
            self?.schedule(work)
        }
    }

    /// Count the entire pull, starting before its task runs. HTTP alone can
    /// look idle between the version check and a pending draft write.
    private func schedule(_ work: @escaping ReviewSession.DiscussionWork) {
        let id = UUID()
        activity.begin()
        scheduled[id] = Task {
            await work()
            scheduled[id] = nil
            activity.end()
        }
    }

    private func observePublications() {
        // Capture each mutation synchronously. A later sample could miss two
        // assignments that ended with the original rows.
        withObservationTracking {
            _ = session.savedListings
        } onChange: { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.trace.event(self.name, .publication, operation: .catalog)
                self.observePublications()
            }
        }
    }

    func pair(with mini: MrReviewServiceCore.Library) async throws {
        let data = try await mini.perform(.pair(local: true))
        let offer = try JSONDecoder().decode(PairingOffer.self, from: data)
        try await session.pair(
            server: ReviewServer(address: offer.address),
            request: ReviewPairRequest(code: offer.code, deviceName: name.rawValue),
        )
        session.setActive(true)
    }

    private func operation(_ request: URLRequest) -> WorldRecording.Operation {
        switch request.url?.lastPathComponent {
            case "discussion": .comment
            case "pulls":
                if let body = request.httpBody {
                    if case let .code(_, action) = try? JSONDecoder().decode(
                        PullQuery.self,
                        from: body,
                    ) {
                        switch action {
                            case .submit: .submitReview
                            case .reconcile: .reconcileReview
                            case let .thread(_, _, resolve): resolve ? .resolveThread :
                            .reopenThread
                            case .read, .save, .discard, .ask, .preview,
                                 .confirmDiscard: .codeDiscussion
                        }
                    } else {
                        .other
                    }
                } else {
                    .catalog
                }
            case "changes": .versions
            default: .other
        }
    }

    func blockDraftDelivery() {
        blockDraft = true
    }

    func waitForBlockedDraft() async throws {
        try await activity.until { self.draftGate != nil }
    }

    private func alias(_ request: URLRequest) throws -> WorldRecording.Alias? {
        if request.url?.lastPathComponent == "pulls", let data = request.httpBody,
           case let .code(_, action) = try? JSONDecoder().decode(PullQuery.self, from: data)
        {
            switch action {
                case let .submit(id, _), let .thread(id, _, _), let .reconcile(id),
                     let .confirmDiscard(id):
                    return trace.label(id.uuidString)
                case .read, .save, .discard, .ask, .preview: return nil
            }
        }
        guard let posts, operation(request) == .comment, request.httpMethod == "POST",
              let body = request.httpBody else { return nil }
        return try posts.alias(JSONDecoder().decode(DiscussionMutation.self, from: body))
    }

    private func prepare(_ request: URLRequest) async throws -> URLRequest {
        let operation = operation(request)
        let label = try alias(request)
        trace.request(name, operation, bytes: request.httpBody?.count ?? 0, alias: label)
        if delivery == .offline {
            offlineAttempts += 1
            throw URLError(.notConnectedToInternet)
        }
        if blockDraft, request.url?.lastPathComponent == "drafts", request.httpMethod == "POST" {
            let gate = AsyncStream.makeStream(of: Void.self)
            blockDraft = false
            draftGate = gate.continuation
            defer { draftGate = nil }
            activity.pulse()
            for await _ in gate.stream {}
            throw CancellationError()
        }
        if operation == .comment, request.httpMethod == "POST", let bytes = request.httpBody {
            let send = try JSONDecoder().decode(DiscussionMutation.self, from: bytes)
            if let fault, fault.id == send.id, fault.effect == .loseRequest {
                self.fault = nil
                consumedFault = true
                trace.event(name, .dropped, operation: .comment, alias: label)
                throw URLError(.networkConnectionLost)
            }
        }
        return request
    }

    private func received(_ request: URLRequest) throws {
        guard operation(request) == .comment, request.httpMethod == "POST",
              let body = request.httpBody else { return }
        let send = try JSONDecoder().decode(DiscussionMutation.self, from: body)
        deliveredPosts.append(send.id)
        try trace.event(.mini, .attempt, operation: .comment, alias: posts?.alias(send))
    }

    private func deliver(
        _ request: URLRequest,
        _ response: HTTPURLResponse,
        _ bytes: Data,
    ) async throws -> (HTTPURLResponse, Data) {
        if try shouldHold(request) {
            // Capture the completed read at delivery, before the session can publish it.
            let gate = AsyncStream.makeStream(of: Void.self)
            heldRead = nil
            readGate = gate.continuation
            defer { readGate = nil }
            activity.pulse()
            for await _ in gate.stream {}
            try Task.checkCancellation()
        }
        let operation = operation(request)
        let label = try alias(request)
        var received = bytes
        if operation == .comment, request.httpMethod == "POST", let body = request.httpBody {
            let send = try JSONDecoder().decode(DiscussionMutation.self, from: body)
            if response.statusCode == 200 {
                let receipt = try JSONDecoder().decode(DiscussionReceipt.self, from: bytes)
                // A shared draft may already have landed under the other
                // device’s operation ID. Check it against the saved post.
                if let posts {
                    try posts.acknowledged(send, receipt: receipt)
                } else if !receipt.replayed {
                    guard receipt.eventID == send.id
                    else { throw WorldActivity.Failure.unexpectedWork }
                }
                trace.event(.mini, .receipt, operation: .comment, alias: label)
            }
            if let fault, fault.id == send.id, response.statusCode == 200 {
                self.fault = nil
                consumedFault = true
                trace.event(name, .dropped, operation: .comment, alias: label)
                switch fault.effect {
                    case .loseReply: throw URLError(.networkConnectionLost)
                    case .cutReply:
                        received = bytes.prefix(bytes.count / 2)
                        guard !received.isEmpty, received.count < bytes.count else {
                            throw WorldActivity.Failure.unexpectedWork
                        }
                    case .loseRequest: throw WorldActivity.Failure.unexpectedWork
                }
            } else if response.statusCode == 200 {
                retryWasComplete = true
            }
        }
        trace.response(
            name,
            operation,
            status: response.statusCode,
            bytes: received.count,
            alias: label,
        )
        return (response, received)
    }

    private func hint(initial: Bool, changed: @escaping @Sendable () async -> Void) async throws {
        trace.event(name, .signal, operation: subject, tick: clock.tick)
        switch delivery {
            case .offline: throw URLError(.notConnectedToInternet)
            case .drop:
                droppedHints += 1
                trace.event(name, .dropped)
            case .hold where !initial:
                held = changed
            case .connected, .hold:
                await changed()
                ready = true
        }
    }

    func goOffline() async throws {
        try trace.decide(name, .offline, tick: clock.tick)
        delivery = .offline
        ready = false
        network.disconnect()
        try await activity.until { self.clock.waiting(.reconnect) }
    }

    func interrupt(_ send: DiscussionMutation, with effect: Fault) throws {
        guard fault == nil else { throw WorldActivity.Failure.unusedFault }
        let action: WorldRecording.Decision = switch effect {
            case .loseReply: .dropReply
            case .loseRequest: .dropRequest
            case .cutReply: .cutReply
        }
        try trace.decide(name, action, operation: .comment, alias: posts?.alias(send))
        fault = (send.id, effect)
    }

    func switchServer(to listener: Listener) async throws {
        network.reconnect(to: listener)
        delivery = .connected
        try await advance(to: .reconnect)
    }

    func reconnectThroughFirstSignal() async throws {
        try trace.decide(name, .reconnect, operation: .comment)
        delivery = .hold
        try await advance(to: .reconnect)
    }

    func missChangeHints() throws {
        try trace.decide(name, .missHints, operation: .catalog)
        delivery = .drop
    }

    func resumeChangeHints() async throws {
        try trace.decide(name, .resume, tick: clock.tick)
        delivery = .connected
        let next = held
        held = nil
        await next?()
    }

    func advance(to kind: ReviewSession.Wakeup) async throws {
        let deadline = try clock.deadline(kind)
        while let fired = try clock.fire(through: deadline, before: recordWakeup) {
            switch fired {
                case .poll: try await activity.until { self.clock.waiting(.poll) }
                case .reconnect: try await activity
                .until { self.ready || self.clock.waiting(.reconnect) }
            }
        }
    }

    private func recordWakeup(_ kind: ReviewSession.Wakeup) throws {
        switch kind {
            case .poll:
                let operation: WorldRecording.Operation = subject
                try trace.decide(name, .poll, operation: operation, tick: clock.tick)
            case .reconnect:
                try trace.decide(name, .retry, tick: clock.tick)
        }
    }

    /// Mirror the open reader. Tests inspect these values without causing reads.
    func follow(_ id: String, catalog: Bool) async throws {
        if catalog, lastRefresh != session.pullRefresh {
            lastRefresh = session.pullRefresh
            try await refreshCatalog()
        }
        if let summary = session.reviews.first(where: { $0.id == id }), summary != lastSummary {
            lastSummary = summary
            let value = try await session.discussion(id)
            publish(value)
        }
    }

    func refreshCatalog() async throws {
        _ = try await session.pullListings()
    }

    func recordWaits() {
        trace.measure(name, .waiting, value: clock.timers, tick: clock.tick)
        for kind in [ReviewSession.Wakeup.poll, .reconnect] {
            if let deadline = try? clock.deadline(kind) {
                trace.measure(name, .deadline, value: WorldClock.milliseconds(deadline))
            }
        }
        trace.measure(name, .held, value: held == nil ? 0 : 1)
    }

    func releaseBlockedDraft() {
        draftGate?.finish()
    }

    func stop() async {
        held = nil
        releaseBlockedDraft()
        releaseHeldRead()
        await session.shutdown()
        #expect(heldRead == nil)
        #expect(readGate == nil)
        for task in scheduled.values {
            await task.value
        }
        #expect(scheduled.isEmpty)
        #expect(draftGate == nil)
        #expect(!blockDraft)
        #expect(network.observerCount == 0)
        trace.expect(name, .timers, actual: clock.timers, expected: 0)
        trace.expect(name, .heldReplies, actual: fault == nil ? 0 : 1, expected: 0)
    }
}
