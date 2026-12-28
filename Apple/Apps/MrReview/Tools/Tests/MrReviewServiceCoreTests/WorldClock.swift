import Foundation
@testable import MrReviewCore
import Synchronization

/// Each transition wakes the single driver. A coalesced pulse is enough since
/// the driver checks outstanding work, not how many times it woke.
final class WorldActivity: Sendable {
    enum Failure: Error {
        case stalled
        case stepLimit
        case missingDeadline
        case unusedFault
        case unexpectedWork
    }

    let changes = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
    private let count = Mutex(0)
    var outstanding: Int {
        count.withLock { $0 }
    }

    var idle: Bool {
        outstanding == 0
    }

    func pulse() {
        changes.continuation.yield()
    }

    func begin() {
        count.withLock { $0 += 1 }; pulse()
    }

    func end() {
        count.withLock { $0 -= 1 }; pulse()
    }

    @MainActor func until(timeout: Duration = .seconds(15), _ ready: () -> Bool) async throws {
        if ready() {
            return
        }
        // Only a watchdog uses real time. Never advance a simulated clock here.
        let watchdog = Task {
            try await Task.sleep(for: timeout)
            changes.continuation.finish()
        }
        defer { watchdog.cancel() }
        var steps = 0
        for await _ in changes.stream {
            try Task.checkCancellation()
            if ready() {
                return
            }
            steps += 1
            guard steps < 2000 else { throw Failure.stepLimit }
        }
        try Task.checkCancellation()
        throw Failure.stalled
    }
}

final class WorldClock: Sendable {
    typealias Wakeup = ReviewSession.Wakeup
    private struct Waiter {
        let id: UUID
        let due: Duration
        let continuation: CheckedContinuation<Void, any Error>
    }

    private struct State {
        var elapsed = Duration.zero
        var pending = [Wakeup: Waiter]()
    }

    private let origin = ContinuousClock.now
    private let state = Mutex(State())
    private let activity: WorldActivity

    init(_ activity: WorldActivity) {
        self.activity = activity
    }

    func now() -> ContinuousClock.Instant {
        origin.advanced(by: state.withLock { $0.elapsed })
    }

    var tick: Int {
        Self.milliseconds(state.withLock { $0.elapsed })
    }

    static func milliseconds(_ duration: Duration) -> Int {
        let value = duration.components
        return Int(value.seconds) * 1000 + Int(value.attoseconds / 1_000_000_000_000_000)
    }

    var timers: Int {
        state.withLock { $0.pending.count }
    }

    func waiting(_ kind: Wakeup) -> Bool {
        state.withLock { $0.pending[kind] != nil }
    }

    func wait(_ kind: Wakeup, _ delay: Duration) async throws {
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let installed = state.withLock { state in
                    guard !Task.isCancelled, state.pending[kind] == nil else { return false }
                    state.pending[kind] = Waiter(
                        id: id,
                        due: state.elapsed + delay,
                        continuation: continuation,
                    )
                    return true
                }
                if !installed {
                    continuation.resume(throwing: CancellationError())
                }
                activity.pulse()
            }
        } onCancel: {
            let waiter = state.withLock { state -> Waiter? in
                guard state.pending[kind]?.id == id else { return nil }
                return state.pending.removeValue(forKey: kind)
            }
            waiter?.continuation.resume(throwing: CancellationError())
            activity.pulse()
        }
    }

    func advance(by duration: Duration) {
        state.withLock { state in
            precondition(state.pending.isEmpty)
            state.elapsed += duration
        }
    }

    func deadline(_ kind: Wakeup) throws -> Duration {
        guard let due = state.withLock({ $0.pending[kind]?.due })
        else { throw WorldActivity.Failure.missingDeadline }
        return due
    }

    /// Resume only the earliest deadline. The caller drains its work before
    /// advancing again, since a reconnect can arm another timer.
    func fire(through target: Duration, before: (Wakeup) throws -> Void) rethrows -> Wakeup? {
        let next = state.withLock { state -> (Wakeup, Waiter)? in
            let ordered: [Wakeup] = [.reconnect, .poll]
            let ready = ordered.compactMap { key in state.pending[key].map { (key, $0) } }
            guard let first = ready.min(by: { $0.1.due < $1.1.due }),
                  first.1.due <= target else { return nil }
            state.elapsed = first.1.due
            state.pending.removeValue(forKey: first.0)
            return first
        }
        guard let (kind, waiter) = next else { return nil }
        do { try before(kind) } catch {
            waiter.continuation.resume(throwing: error)
            throw error
        }
        waiter.continuation.resume()
        return kind
    }
}
