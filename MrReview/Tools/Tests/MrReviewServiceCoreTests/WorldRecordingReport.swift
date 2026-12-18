import Foundation
import MrReviewAPI
import Testing

extension WorldRecording {
    enum Problem: Error, Equatable {
        case incompatible
        case incomplete
        case exportFailed
        case diverged(at: Int)
        case unconsumed(at: Int)
        case countChanged(Device, Operation, Observation, expected: Int, observed: Int)
        case outcomeChanged
        case syntheticFailure
    }
}

extension TestRecording {
    private typealias ReplayProblem = WorldRecording.Problem
    /// A failure between two decisions can have different numbers of incidental reads.
    var failureStep: Int? {
        failure.map { steps.prefix($0.step).count(where: \.controlled) }
    }

    static func read(_ url: URL, scenario: Scenario) throws -> Self {
        let report: Self
        do {
            report = try read(url)
        } catch Problem.incomplete, Problem.tooLarge {
            throw ReplayProblem.incomplete
        } catch {
            throw ReplayProblem.incompatible
        }
        guard report.scenario == scenario,
              scenario != .control else { throw ReplayProblem.incompatible }
        guard !report.truncated,
              report.steps.contains(where: \.controlled) else { throw ReplayProblem.incomplete }
        try report.requireTeardown()
        return report
    }

    /// A thrown error or a failed assertion may be recorded after cleanup.
    /// A complete recording still has exactly one teardown outcome.
    func requireTeardown() throws {
        let outcomes = steps.filter {
            $0.kind == .event(.teardown) || $0.kind == .event(.cleanupFailed)
        }
        guard outcomes.count == 1, outcomes.first?.device == .mini,
              outcomes.first?.operation == .other else { throw ReplayProblem.incomplete }
    }

    private struct Effect: Hashable {
        let device: Device
        let operation: Operation
        let observation: Observation
        let alias: Alias?
    }

    /// Bootstrap reads and coalesced notifications can vary. The selected fault
    /// deliveries must recur on the same device even if callbacks commute.
    private var effects: [Effect] {
        steps.compactMap { step in
            guard case let .event(event) = step.kind else { return nil }
            switch event {
                case .attempt, .dropped, .receipt, .teardown, .cleanupFailed:
                    return Effect(
                        device: step.device,
                        operation: step.operation,
                        observation: event,
                        alias: step.alias,
                    )
                default: return nil
            }
        }
    }

    func verifyEffects(from source: Self) throws {
        let recorded = source.effects
        let observed = effects
        let before = Dictionary(recorded.map { ($0, 1) }, uniquingKeysWith: +)
        let after = Dictionary(observed.map { ($0, 1) }, uniquingKeysWith: +)
        for event in recorded + observed where before[event] != after[event] {
            let expected = before[event, default: 0]
            let actual = after[event, default: 0]
            print(
                "Different \(event.device.rawValue) \(event.operation.rawValue) \(event.observation.rawValue) count. Expected \(expected), observed \(actual).",
            )
            throw ReplayProblem.countChanged(
                event.device,
                event.operation,
                event.observation,
                expected: expected,
                observed: actual,
            )
        }
    }

    var summary: String {
        var lines = ["Mr Review · \(scenario.rawValue) · fixture \(fixture) · \(build)"]
        if let failure {
            lines.append("First failure at step \(failure.step) (\(failure.reason.rawValue))")
        }
        for (index, step) in steps.enumerated() {
            let marker = index + 1 == failure?.step ? "!" : " "
            lines.append("\(marker)\(index + 1) \(step.summary)")
        }
        if truncated {
            lines.append("Recording truncated after step \(steps.count). Replay unavailable.")
            if let detail = failure?.detail {
                lines.append(detail.summary)
            }
        }
        return lines.joined(separator: "\n")
    }

    func export(to directory: String?) throws {
        if steps.count > 160 {
            // The attachment retains every event. Keep CI logs readable
            // even when a test deliberately reaches the recording limit.
            print(summary.split(separator: "\n").prefix(2).joined(separator: "\n"))
            print("See the attached recording for all \(steps.count) events.")
        } else {
            print(summary)
        }
        let bytes = try encoded()
        let name = scenario.rawValue + ".json"
        Attachment.record(Attachment(Array(bytes), named: name))
        if let directory {
            // Each runner creates its own export directory outside the test checkout.
            let root = URL(fileURLWithPath: directory, isDirectory: true)
            do {
                try FileManager.default.createDirectory(
                    at: root,
                    withIntermediateDirectories: true,
                )
                let file = scenario == .control ? "control-\(UUID().uuidString).json" : name
                try bytes.write(
                    to: root.appendingPathComponent(file),
                    options: .withoutOverwriting,
                )
            } catch {
                // File errors may include a private export path.
                throw ReplayProblem.exportFailed
            }
        }
    }
}

extension WorldRecording {
    struct Work {
        struct Traffic {
            var requests = 0
            var requestBodyBytes = 0
            var responseBodyBytes = 0
            var catalogRequests = 0
            var catalogStatus: Int?
            var catalogPublications = 0
        }

        var phone: Traffic {
            traffic[.phone] ?? Traffic()
        }

        var mac: Traffic {
            traffic[.mac] ?? Traffic()
        }

        private var traffic = [Device: Traffic]()
        private(set) var githubReads = 0
        private(set) var githubWrites = 0
        private(set) var saves = 0

        init(_ steps: ArraySlice<Step>, operation: Operation?) {
            for step in steps where operation == nil || operation == step.operation {
                switch step.kind {
                    case let .request(bytes):
                        traffic[step.device, default: Traffic()].requests += 1
                        traffic[step.device, default: Traffic()].requestBodyBytes += bytes
                        if step.operation == .catalog {
                            traffic[step.device, default: Traffic()].catalogRequests += 1
                        }
                    case let .response(status, bytes):
                        traffic[step.device, default: Traffic()].responseBodyBytes += bytes
                        if step.operation == .catalog {
                            traffic[step.device, default: Traffic()].catalogStatus = status
                        }
                    case .event(.publication):
                        traffic[step.device, default: Traffic()].catalogPublications += 1
                    case .event(.checkpoint) where step.device == .mini: saves += 1
                    case .event(.read) where step.device == .github: githubReads += 1
                    case .event(.write) where step.device == .github: githubWrites += 1
                    case .decision, .event, .check, .issue, .measurement: break
                }
            }
        }
    }
}

extension WorldRecording.Step {
    var summary: String {
        let detail: String = switch kind {
            case let .issue(reason, site):
                "Failure (\(reason.rawValue))" +
                    (site.map { " at line \($0.line), column \($0.column)" } ?? "")
            case let .measurement(event, value): "\(event.rawValue) \(value)"
            case let .decision(action): "do \(action.rawValue)"
            case let .event(event): event.rawValue
            case let .request(bytes): "send \(bytes) B"
            case let .response(status, bytes): "HTTP \(status), received \(bytes) B"
            case let .check(event, actual, expected):
                "\(event.rawValue) expected \(expected), observed \(actual)"
        }
        var identity = alias.map { " #\($0.operation)" } ?? ""
        if let draft = alias?.draft, let version = alias?.version {
            identity += " draft \(draft) v\(version)"
        }
        return "\(device.rawValue) \(tick)ms · \(operation.rawValue)\(identity) · \(detail)"
    }
}
