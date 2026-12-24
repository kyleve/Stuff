@testable import NorthGower
import Testing

@MainActor
struct GameHostTests {
    @Test func aSupersededLoadCannotChangeProgressOrReportFailure() async throws {
        let host = GameHost()
        let gate = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
        let previous = Task {
            defer { gate.continuation.finish() }
            await host.load { progress in
                try progress(.landscape)
                await withCheckedContinuation { pause in
                    gate.continuation.yield(pause)
                }
                #expect(throws: CancellationError.self) { try progress(.lighting) }
                throw SceneError.invalidCatalog
            }
        }
        var stops = gate.stream.makeAsyncIterator()
        let finish = try #require(await stops.next())
        // SwiftUI can run the task a second time with the same retry ID.
        await host.load { progress in
            let stage = LoadingStage.textures(loaded: 2, total: 10)
            try progress(stage)
            finish.resume()
            await previous.value
            guard case .loading(stage) = host.phase else {
                Issue.record("The previous load displaced the active one.")
                throw SceneError.invalidCatalog
            }
            throw SceneError.unavailableMetal
        }
        guard case let .failed(.preparing(error)) = host.phase,
              case .unavailableMetal = error as? SceneError
        else {
            Issue.record("The active load did not report its own error.")
            return
        }
        let attempt = host.attempt
        host.retry()
        #expect(host.attempt != attempt)
        guard case .loading(.survey) = host.phase else {
            Issue.record("Retry did not return to the survey.")
            return
        }
    }

    @Test func cancellingPreparationRejectsItsLastProgressAndError() async {
        let host = GameHost()
        let load = Task {
            await host.load { progress in
                try progress(.vehicle)
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(throws: CancellationError.self) { try progress(.lighting) }
                throw SceneError.invalidCatalog
            }
        }
        await load.value
        guard case .loading(.vehicle) = host.phase else {
            Issue.record("A cancelled load updated the window.")
            return
        }
    }
}
