import Foundation
import Testing

struct ReviewTestWorldTestsRecording {
    @Test func aRecordedIssueSurvivesCleanupWithoutPrivateDetails() async throws {
        try await WorldDirectory.run { directory in
            let output = directory.url
            let environment = ["MR_REVIEW_RECORDINGS": output.path]
            let first = try WorldRecording(.lostReply, environment: environment)
            let secret = "synthetic redaction sentinel"
            try await withKnownIssue {
                try await first.run {
                    #expect(Bool(false), "\(secret)")
                    first.measure(.phone, .deadline, value: 5000)
                    first.measure(.mini, .blocked, value: 2)
                    first.measure(.phone, .heldReplies, value: 1)
                    first.event(.mini, .teardown)
                }
            } matching: { issue in
                issue.comments.contains { $0.rawValue == secret }
            }
            let next = try WorldRecording(.missedUpdate, environment: environment)
            struct Interrupted: Error, Equatable { let body: String }
            let error = Interrupted(body: secret)
            await #expect(throws: error) {
                try await next.run {
                    defer { next.event(.mini, .teardown) }
                    throw error
                }
            }
            for scenario in [WorldRecording.Scenario.lostReply, .missedUpdate] {
                let file = output.appending(path: "\(scenario.rawValue).json")
                let report = try WorldRecording.Report.read(file, scenario: scenario)
                #expect(report.failure?.reason == (scenario == .lostReply ? .assertion : .thrown))
                if scenario == .lostReply {
                    #expect(report.summary.contains("at line"))
                    #expect(report.summary.contains("blocked 2"))
                    #expect(report.summary.contains("heldReplies 1"))
                    #expect(report.summary.contains("deadline 5000"))
                    #expect(report.steps.last?.kind == .event(.teardown))
                }
                #expect(!report.summary.contains(secret))
                #expect(try !String(contentsOf: file, encoding: .utf8).contains(secret))
            }
        }
    }

    @Test func aDifferentCheckAtTheSamePointDoesNotReproduceTheFailure() async throws {
        try await WorldDirectory.run { directory in
            let first = try WorldRecording(
                .cutReply,
                environment: ["MR_REVIEW_RECORDINGS": directory.url.path],
            )
            let path = directory.url.appending(path: "cutReply.json")
            let secret = "another private sentinel"
            try await withKnownIssue {
                try await first.run {
                    #expect(Bool(false), "\(secret)")
                    first.event(.mini, .teardown)
                }
            } matching: { $0.comments.contains { $0.rawValue == secret } }

            let other = try WorldRecording(
                .cutReply,
                environment: ["MR_REVIEW_WORLD_REPLAY": path.path],
            )
            await withKnownIssue {
                await #expect(throws: WorldRecording.Problem.diverged(at: 1)) {
                    try await other.run {
                        #expect(Bool(false), "\(secret)")
                        other.event(.mini, .teardown)
                    }
                }
            } matching: { $0.comments.contains { $0.rawValue == secret } }
        }
    }

    @Test func replayMatchesChoicesAcrossIndependentClocks() async throws {
        try await WorldDirectory.run { directory in
            let path = directory.url.appending(path: "missedUpdate.json")
            let environment = ["MR_REVIEW_RECORDINGS": directory.url.path]
            let ordinary = try WorldRecording(.missedUpdate, environment: environment)
            try await ordinary.run {
                try ordinary.decide(.phone, .poll)
                ordinary.event(.mini, .teardown)
            }
            #expect(!FileManager.default.fileExists(atPath: path.path))

            var capture = environment
            capture["MR_REVIEW_WORLD_CAPTURE"] = "1"
            let original = try WorldRecording(.missedUpdate, environment: capture)
            try await original.run {
                defer { original.event(.mini, .teardown) }
                try original.decide(.phone, .missHints, tick: 5000)
                original.event(.mini, .signal, tick: 20)
                try original.decide(.phone, .poll)
                original.expect(.phone, .head, actual: 2, expected: 2)
            }

            let report = try WorldRecording.Report.read(path, scenario: .missedUpdate)
            #expect(report.steps.map(\.tick) == [5000, 20, 5000, 5000, 20])
            func replay() throws -> WorldRecording {
                try WorldRecording(
                    .missedUpdate,
                    environment: ["MR_REVIEW_WORLD_REPLAY": path.path],
                )
            }

            let reordered = try replay()
            try await reordered.run {
                defer { reordered.event(.mini, .teardown) }
                reordered.event(.mini, .signal, tick: 20)
                try reordered.decide(.phone, .missHints, tick: 5000)
                try reordered.decide(.phone, .poll)
                reordered.expect(.phone, .head, actual: 2, expected: 2)
            }

            let wrong = try replay()
            try wrong.decide(.phone, .missHints, tick: 5000)
            #expect(throws: WorldRecording.Problem.diverged(at: 2)) {
                try wrong.decide(.phone, .resume)
            }

            let missing = try replay()
            await #expect(throws: WorldRecording.Problem.unconsumed(at: 3)) {
                try await missing.run {
                    defer { missing.event(.mini, .teardown) }
                    try missing.decide(.phone, .missHints, tick: 5000)
                    try missing.decide(.phone, .poll)
                }
            }
            let changed = try replay()
            await #expect(throws: WorldRecording.Problem.diverged(at: 3)) {
                try await changed.run {
                    defer { changed.event(.mini, .teardown) }
                    try changed.decide(.phone, .missHints, tick: 5000)
                    try changed.decide(.phone, .poll)
                    changed.expect(.phone, .head, actual: 1, expected: 1)
                }
            }
        }
    }

    @Test func replayRequiresTheSameDeliveryCountsAndCleanup() async throws {
        try await WorldDirectory.run { directory in
            let file = directory.url.appending(path: "lostReply.json")
            typealias Step = WorldRecording.Step
            let choice = Step(
                device: .phone,
                operation: .comment,
                tick: 0,
                kind: .decision(.dropReply),
            )
            let attempt = Step(device: .mini, operation: .comment, tick: 0, kind: .event(.attempt))
            let drop = Step(device: .phone, operation: .comment, tick: 0, kind: .event(.dropped))
            let cleanup = Step(device: .mini, operation: .other, tick: 0, kind: .event(.teardown))

            func replay(_ steps: [Step]) async throws {
                let saved = WorldRecording.Report(
                    scenario: .lostReply,
                    steps: steps,
                    failure: nil,
                    truncated: false,
                    control: false,
                )
                try saved.encoded().write(to: file)
                let trace = try WorldRecording(
                    .lostReply,
                    environment: ["MR_REVIEW_WORLD_REPLAY": file.path],
                )
                try await trace.run {
                    trace.request(.phone, .other, bytes: 0)
                    try trace.decide(.phone, .dropReply, operation: .comment)
                    trace.event(.mini, .attempt, operation: .comment)
                    trace.event(.phone, .dropped, operation: .comment)
                    trace.event(.mini, .teardown)
                }
            }

            try await replay([choice, drop, attempt, cleanup])
            await #expect(throws: WorldRecording.Problem.countChanged(
                .mini,
                .comment,
                .attempt,
                expected: 0,
                observed: 1,
            )) {
                try await replay([choice, drop, cleanup])
            }
            await #expect(throws: WorldRecording.Problem.countChanged(
                .phone,
                .comment,
                .dropped,
                expected: 2,
                observed: 1,
            )) {
                try await replay([choice, attempt, drop, drop, cleanup])
            }
            await #expect(throws: WorldRecording.Problem.incomplete) {
                try await replay([choice, attempt, drop])
            }
        }
    }

    @Test func countOnlyTheSelectedWorkAfterTheMark() throws {
        let trace = try WorldRecording(.control, environment: [:])
        trace.request(.mac, .catalog, bytes: 16)
        let start = trace.mark()
        trace.request(.mac, .comment, bytes: 8)
        trace.event(.mac, .dropped, operation: .comment)
        trace.request(.mac, .catalog, bytes: 0)
        trace.response(.mac, .catalog, status: 304, bytes: 0)
        trace.request(.phone, .catalog, bytes: 0)
        trace.response(.phone, .catalog, status: 200, bytes: 104)
        trace.event(.phone, .publication, operation: .catalog)
        trace.event(.github, .read, operation: .catalog)
        trace.event(.github, .write, operation: .comment)
        let work = trace.since(start, operation: .catalog)
        #expect(work.mac.requests == 1)
        #expect(work.mac.catalogStatus == 304)
        #expect(work.phone.responseBodyBytes == 104)
        #expect(work.phone.catalogPublications == 1)
        #expect(work.githubReads == 1)
        #expect(work.githubWrites == 0)
        let all = trace.since(start)
        #expect(all.githubWrites == 1)
        #expect(all.mac.requests == 2)
        #expect(all.mac.requestBodyBytes == 8)
        #expect(all.mac.responseBodyBytes == 0)
    }

    @Test func rejectIncompatibleAndPartialRecordingsBeforeRunning() async throws {
        try await WorldDirectory.run { directory in
            let path = directory.url.appending(path: "recording.json")
            let report = WorldRecording.Report(
                scenario: .lostReply,
                steps: [.init(
                    device: .phone,
                    operation: .comment,
                    tick: 0,
                    kind: .decision(.dropReply),
                )],
                failure: nil,
                truncated: false,
                control: false,
            )
            try report.encoded().write(to: path)
            #expect(throws: WorldRecording.Problem.incompatible) {
                try WorldRecording.Report.read(path, scenario: .missedUpdate)
            }
            for replacement in [["fixture": 42], ["format": 3], ["unknown": 1]] {
                let data = try report.encoded()
                var input = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
                for (field, value) in replacement {
                    input[field] = value
                }
                try JSONSerialization.data(withJSONObject: input, options: .sortedKeys)
                    .write(to: path)
                #expect(throws: WorldRecording.Problem.incompatible) {
                    try WorldRecording.Report.read(path, scenario: .lostReply)
                }
            }
            try Data(repeating: 0, count: WorldRecording.Report.maximumBytes + 1).write(to: path)
            #expect(throws: WorldRecording.Problem.incomplete) {
                try WorldRecording.Report.read(path, scenario: .lostReply)
            }
            let short = WorldRecording.Report(
                scenario: .lostReply,
                steps: report.steps,
                failure: nil,
                truncated: true,
                control: false,
            )
            #expect(short.summary.contains("truncated"))
            try short.encoded().write(to: path)
            #expect(throws: WorldRecording.Problem.incomplete) {
                try WorldRecording.Report.read(path, scenario: .lostReply)
            }
        }
    }
}
