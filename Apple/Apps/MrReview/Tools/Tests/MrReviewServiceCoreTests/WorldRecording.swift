import Foundation
import MrReviewAPI
import Synchronization
import Testing

/// One recording per isolated world. The vocabulary is intentionally closed to exclude
/// raw failures, review contents, URLs, credentials and real operation identifiers.
final class WorldRecording: Sendable {
    typealias Scenario = TestRecording.Scenario
    typealias Device = TestRecording.Device
    typealias Operation = TestRecording.Operation
    typealias Decision = TestRecording.Decision
    typealias Observation = TestRecording.Observation
    typealias Site = TestRecording.Site
    typealias Step = TestRecording.Step
    typealias Failure = TestRecording.Failure
    typealias Alias = TestRecording.Alias
    typealias Report = TestRecording

    private struct State {
        var steps = [Step]()
        var labels = [String: Alias]()
        var ticks = [Device: Int]()
        var truncated = false
        var count = 0
        var failure: Failure?
        var next = 0
        var divergence: Problem?
        var deliberate = false
    }

    let scenario: Scenario
    private let state = Mutex(State())
    private let source: Report?
    private let script: [Step]
    private let output: String?
    private let capture: Bool
    private let probe: Bool

    init(
        _ scenario: Scenario,
        environment: [String: String] = ProcessInfo.processInfo.environment,
    ) throws {
        self.scenario = scenario
        output = environment["MR_REVIEW_RECORDINGS"]
        capture = environment["MR_REVIEW_WORLD_CAPTURE"] == "1"
        probe = environment["MR_REVIEW_WORLD_CONTROL"] == "1"
        if let path = environment["MR_REVIEW_WORLD_REPLAY"] {
            let report = try Report.read(URL(fileURLWithPath: path), scenario: scenario)
            source = report
            script = report.steps.filter(\.controlled)
        } else {
            source = nil
            script = []
        }
    }

    private func append(
        _ device: Device,
        _ operation: Operation,
        _ tick: Int?,
        _ kind: Step.Kind,
        alias: Alias? = nil,
    ) {
        state.withLock { state in
            if case .issue = kind, state.failure != nil {
                return
            }
            if let tick {
                state.ticks[device] = tick
            }
            let step = Step(
                device: device,
                operation: operation,
                tick: state.ticks[device] ?? 0,
                kind: kind,
                alias: alias,
            )
            state.count += 1
            guard state.steps.count < Report.maximumSteps else {
                state.truncated = true
                if state.failure == nil, let reason = step.failure {
                    state.failure = Failure(reason: reason, step: state.count, detail: step)
                }
                return
            }
            state.steps.append(step)
            if state.failure == nil, let reason = step.failure {
                state.failure = Failure(reason: reason, step: state.steps.count)
            }
            // Delivery callbacks can commute. Compare the choices and their observable
            // checkpoints, never the incidental order in which different actors ran.
            if source != nil, step.controlled, state.divergence == nil {
                guard state.next < script.count, script[state.next] == step else {
                    state.divergence = .diverged(at: state.next + 1)
                    return
                }
                state.next += 1
            }
        }
    }

    func decide(
        _ device: Device,
        _ action: Decision,
        operation: Operation = .other,
        tick: Int? = nil,
        alias: Alias? = nil,
    ) throws {
        append(device, operation, tick, .decision(action), alias: alias)
        // Reject an unexpected action before the caller delivers it.
        if let problem = state.withLock({ $0.divergence }) {
            throw problem
        }
        // Exercise an ordinary, nonthrowing assertion early enough to verify that
        // the remaining decisions and teardown are still recorded after it fails.
        if source?.control ?? probe {
            switch (scenario, action) {
                case (.lostRequest, .dropRequest), (.cutReply, .cutReply):
                    guard beginControl() else { return }
                    #expect(device == .mini)
                default: break
            }
        }
    }

    /// In the expected-failure child, prove the one-read budget catches a redundant fetch.
    func verifyBudget(_ count: Int) {
        guard scenario == .unchangedCatalog, source?.control ?? probe,
              beginControl() else { return }
        expect(.mac, .attempt, actual: count, expected: 1, operation: .catalog)
    }

    func event(
        _ device: Device,
        _ observation: Observation,
        operation: Operation = .other,
        tick: Int? = nil,
        alias: Alias? = nil,
    ) {
        append(device, operation, tick, .event(observation), alias: alias)
    }

    func measure(
        _ device: Device,
        _ observation: Observation,
        value: Int,
        operation: Operation = .other,
        tick: Int? = nil,
        alias: Alias? = nil,
    ) {
        append(device, operation, tick, .measurement(observation, value: value), alias: alias)
    }

    func expect(
        _ device: Device,
        _ observation: Observation,
        actual: Int,
        expected: Int,
        operation: Operation = .other,
        tick: Int? = nil,
        alias: Alias? = nil,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) {
        append(
            device,
            operation,
            tick,
            .check(observation, actual: actual, expected: expected),
            alias: alias,
        )
        #expect(actual == expected, sourceLocation: sourceLocation)
    }

    func request(_ device: Device, _ operation: Operation, bytes: Int, alias: Alias? = nil) {
        append(device, operation, nil, .request(bytes: bytes), alias: alias)
    }

    func response(
        _ device: Device,
        _ operation: Operation,
        status: Int,
        bytes: Int,
        alias: Alias? = nil,
    ) {
        append(device, operation, nil, .response(status: status, bytes: bytes), alias: alias)
    }

    /// A phone request, the mini’s GitHub calls and the laptop's later
    /// verification share one local number. Raw IDs never enter a report.
    func label(_ key: String, draft: Int? = nil, version: Int? = nil) -> Alias {
        state.withLock { state in
            if let existing = state.labels[key] {
                return existing
            }
            let label = Alias(operation: state.labels.count + 1, draft: draft, version: version)
            state.labels[key] = label
            return label
        }
    }

    func observed(_ operation: Operation, alias: Alias) -> [Step] {
        state.withLock { $0.steps.filter { $0.operation == operation && $0.alias == alias } }
    }

    func mark() -> Int {
        state.withLock { $0.steps.count }
    }

    func since(_ mark: Int, operation: Operation? = nil) -> Work {
        let steps = state.withLock { $0.steps[mark...] }
        return Work(steps, operation: operation)
    }

    /// Preserve the triggering failure even if stopping a device raises another issue.
    func recordThrown(sourceLocation: SourceLocation = #_sourceLocation) {
        append(.mini, .other, nil, .issue(.thrown, Site(sourceLocation)))
    }

    /// Wrap the complete setup, body and teardown, including cleanup after failed setup.
    func run<Value>(
        isolation: isolated (any Actor)? = #isolation,
        _ body: () async throws -> Value,
    ) async throws -> Value {
        var result: Value?
        do {
            // #expect records issues without throwing. Reject every match to keep
            // Swift Testing's original failure and catch ordinary thrown errors below.
            try await withKnownIssue(isIntermittent: true, isolation: isolation) {
                result = try await body()
                try applyControl()
            } matching: { [self] issue in
                if issue.isFailure {
                    append(.mini, .other, nil, .issue(
                        issue.error == nil ? .assertion : .thrown,
                        issue.sourceLocation.map(Site.init),
                    ))
                }
                return false
            }
        } catch {
            recordThrown()
            do { try finish() }
            catch let secondary {
                if let problem = secondary as? Problem, problem == error as? Problem {
                    throw error
                }
                Issue
                    .record(
                        "The recording could not be verified or exported. Original failure follows.",
                    )
            }
            throw error
        }
        try finish()
        guard let result else { throw Problem.incomplete }
        return result
    }

    /// Only the isolated child of the CI check requests these errors. A real failure
    /// earlier in the scenario must never satisfy the expected-failure control.
    private func beginControl() -> Bool {
        state.withLock { state in
            guard state.failure == nil, !state.deliberate else { return false }
            state.deliberate = true
            return true
        }
    }

    /// Inject at the observation boundary so the next publication can repair
    /// the projection without erasing evidence of the first incorrect count.
    func injectDuplicate() -> Bool {
        scenario == .duplicate && (source?.control ?? probe) && beginControl()
    }

    private func applyControl() throws {
        guard source?.control ?? (probe && scenario != .control) else { return }
        let snapshot = state.withLock { $0 }
        guard snapshot.failure == nil else { return }
        switch scenario {
            case .lostReply:
                guard let shown = snapshot.steps.last(where: {
                    if case .check(.visible, _, _) = $0.kind {
                        return $0.device == .mac
                    }
                    return false
                }), case let .check(_, actual, _) = shown.kind else { throw Problem.incomplete }
                guard beginControl() else { return }
                expect(.mac, .visible, actual: actual, expected: 0, operation: .comment)
            case .missedUpdate:
                guard beginControl() else { return }
                throw Problem.syntheticFailure
            case .lostRequest, .cutReply, .unchangedCatalog:
                throw Problem.incomplete
            case .interleaved:
                guard beginControl() else { return }
                throw Problem.syntheticFailure
            case .control, .duplicate:
                throw Problem.incompatible
        }
    }

    private func finish() throws {
        let snapshot = state.withLock { $0 }
        let report = Report(
            scenario: scenario,
            steps: snapshot.steps,
            failure: snapshot.failure,
            truncated: snapshot.truncated,
            control: snapshot.deliberate,
        )
        if report.failure != nil || capture || snapshot.truncated {
            try report.export(to: output)
        }
        guard !snapshot.truncated else { throw Problem.incomplete }
        try report.requireTeardown()
        if let source {
            if snapshot.divergence != nil || snapshot.next < script.count {
                let expected = script.dropFirst(snapshot.next).first?.summary ?? "end"
                let observed = snapshot.steps.lazy.filter(\.controlled).dropFirst(snapshot.next)
                    .first?.summary ?? "end"
                print(
                    "Difference at controlled step \(snapshot.next + 1). Expected \(expected), observed \(observed).",
                )
                throw snapshot.divergence ?? Problem.unconsumed(at: snapshot.next + 1)
            }
            try report.verifyEffects(from: source)
            guard report.control == source.control,
                  report.failure?.reason == source.failure?.reason,
                  report.failureStep == source.failureStep else { throw Problem.outcomeChanged }
            print("Matched Mr Review recording: \(scenario.rawValue)")
        }
    }
}

extension TestRecording.Site {
    fileprivate init(_ location: SourceLocation) {
        self.init(line: location.line, column: location.column)
    }
}
