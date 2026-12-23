@testable import MrReviewCore
import Testing

@MainActor
struct SharedReadsTests {
    private enum Resource: Sendable {
        case file
    }

    /// A transport can finish after cancellation. Hold its result until the
    /// competing window has joined the read or started a replacement.
    @MainActor
    private final class HeldRead {
        private let started = AsyncStream<Void>.makeStream()
        private let returned = AsyncStream<Void>.makeStream()
        private var completion: CheckedContinuation<Int, Never>?
        private(set) var wasCancelled = false

        func perform() async -> Int {
            let value = await withCheckedContinuation {
                completion = $0
                started.continuation.finish()
            }
            wasCancelled = Task.isCancelled
            returned.continuation.finish()
            return value
        }

        func waitUntilStarted() async {
            for await _ in started.stream {}
        }

        func finish(with value: Int) async throws {
            let waiting = try #require(completion)
            completion = nil
            waiting.resume(returning: value)
            for await _ in returned.stream {}
        }
    }

    @Test func cancellingOneWindowKeepsTheSharedReadAlive() async throws {
        let reads = SharedReads<Resource, Int>()
        let operation = HeldRead()
        let first = Task { try await reads.value(.file, perform: operation.perform) }
        await operation.waitUntilStarted()
        // Immediate execution registers the second waiter before cancellation.
        let other = Task.immediate { try await reads.value(.file) { 2 } }
        first.cancel()
        await #expect(throws: CancellationError.self) { try await first.value }
        try await operation.finish(with: 1)
        #expect(!operation.wasCancelled)
        #expect(try await other.value == 1)
        #expect(try await reads.value(.file) { 3 } == 3)
    }

    @Test func aLateResultCannotSatisfyAReplacementReadForTheSameFile() async throws {
        let reads = SharedReads<Resource, Int>()
        let original = HeldRead()
        let first = Task { try await reads.value(.file, perform: original.perform) }
        await original.waitUntilStarted()
        first.cancel()
        await #expect(throws: CancellationError.self) { try await first.value }

        let replacement = HeldRead()
        let next = Task { try await reads.value(.file, perform: replacement.perform) }
        await replacement.waitUntilStarted()
        try await original.finish(with: 1)
        #expect(original.wasCancelled)
        try await replacement.finish(with: 2)
        #expect(try await next.value == 2)
    }
}
