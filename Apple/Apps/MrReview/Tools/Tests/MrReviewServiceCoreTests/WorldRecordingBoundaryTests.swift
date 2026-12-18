import Foundation
import MrReviewAPI
import Testing

struct ReviewTestWorldTestsRecordingBoundaries {
    @Test func firstFailureBeyondTheLimitIsInspectableButCannotReplay() async throws {
        try await WorldDirectory.run { directory in
            let trace = try WorldRecording(
                .duplicate,
                environment: ["MR_REVIEW_RECORDINGS": directory.url.path],
            )
            await #expect(throws: WorldRecording.Problem.incomplete) {
                try await trace.run {
                    for _ in 0 ..< TestRecording.maximumSteps {
                        trace.event(.mac, .signal)
                    }
                    trace.recordThrown()
                    trace.event(.mini, .teardown)
                }
            }
            let file = directory.url.appending(path: "duplicate.json")
            let partial = try TestRecording.read(file)
            #expect(partial.truncated)
            #expect(partial.steps.count == TestRecording.maximumSteps)
            #expect(partial.failure?.step == TestRecording.maximumSteps + 1)
            #expect(partial.failure?.detail?.failure == .thrown)
            #expect(throws: WorldRecording.Problem.incomplete) {
                try TestRecording.read(file, scenario: .duplicate)
            }
        }
    }

    @Test @MainActor func setupFailureBeforeTheFirstActionCanBeOpened() async throws {
        try await WorldDirectory.run { directory in
            let trace = try WorldRecording(
                .lostReply,
                environment: ["MR_REVIEW_RECORDINGS": directory.url.path],
            )
            let gate = AsyncStream.makeStream(of: Void.self)
            defer { gate.continuation.finish() }
            do {
                try await trace.run {
                    try await ReviewTestWorld.withResources(
                        trace,
                        parent: directory.url,
                        startupTimeout: .zero,
                        beforeStart: {
                            for await _ in gate.stream {}
                            try Task.checkCancellation()
                        },
                    ) { _ in Issue.record("Setup unexpectedly reached the scenario.") }
                }
                Issue.record("The suspended start did not time out.")
            } catch WorldActivity.Failure.stalled {}
            let report = try TestRecording.read(directory.url.appending(path: "lostReply.json"))
            let failure = try #require(report.failure)
            #expect(failure.reason == .thrown)
            #expect(report.steps.prefix(failure.step - 1).map(\.kind) == [
                .event(.registered),
                .event(.timedOut),
                .measurement(.blocked, value: 1),
            ])
            try report.requireTeardown()
            #expect(report.steps.last?.kind == .event(.teardown))
            #expect(try FileManager.default
                .contentsOfDirectory(atPath: directory.url.path) == ["lostReply.json"])
        }
    }

    @Test func playbackRejectsReassignedAliasesAndFalseFailurePointers() throws {
        func event(_ alias: TestRecording.Alias) -> TestRecording.Step {
            .init(
                device: .phone,
                operation: .comment,
                tick: 0,
                kind: .event(.attempt),
                alias: alias,
            )
        }
        let first = event(.init(operation: 1, draft: 1, version: 1))
        for other in [
            event(.init(operation: 1, draft: 2, version: 2)),
            event(.init(operation: 0)),
            event(.init(operation: 2, draft: 1)),
        ] {
            let report = TestRecording(
                scenario: .control,
                steps: [first, other],
                failure: nil,
                truncated: false,
                control: false,
            )
            #expect(throws: TestRecording.Problem.incomplete) {
                try TestRecording.decode(report.encoded())
            }
        }
        let broken = TestRecording.Step(
            device: .mac,
            operation: .comment,
            tick: 0,
            kind: .check(
                .visible,
                actual: 2,
                expected: 1,
            ),
        )
        for index in [0, 1, 3, 4, Int.max] {
            let report = TestRecording(
                scenario: .control,
                steps: [first, broken, broken],
                failure: .init(
                    reason: .check,
                    step: index,
                ),
                truncated: false,
                control: false,
            )
            #expect(throws: TestRecording.Problem.incomplete) {
                try TestRecording.decode(report.encoded())
            }
        }
    }

    @Test func reversingTwoReceiptsFailsEvenWhenCountsMatch() async throws {
        try await WorldDirectory.run { directory in
            let file = directory.url.appending(path: "interleaved.json")
            let x = TestRecording.Alias(operation: 1, draft: 1, version: 1)
            let y = TestRecording.Alias(operation: 2, draft: 2, version: 2)
            let recording = try WorldRecording(.interleaved, environment: [
                "MR_REVIEW_RECORDINGS": directory.url.path,
                "MR_REVIEW_WORLD_CAPTURE": "1",
            ])
            try await recording.run {
                recording.event(.mini, .receipt, operation: .comment, alias: x)
                recording.event(.mini, .receipt, operation: .comment, alias: y)
                recording.event(.mini, .teardown)
            }
            let replay = try WorldRecording(
                .interleaved,
                environment: ["MR_REVIEW_WORLD_REPLAY": file.path],
            )
            await #expect(throws: WorldRecording.Problem.diverged(at: 1)) {
                try await replay.run {
                    replay.event(.mini, .receipt, operation: .comment, alias: y)
                    replay.event(.mini, .receipt, operation: .comment, alias: x)
                    replay.event(.mini, .teardown)
                }
            }
        }
    }
}
