#if DEBUG
    import Foundation
    import MrReviewAPI

    struct RecordingEvent: Identifiable {
        struct Operation: Hashable {
            let action: TestRecording.Operation
            let number: Int?

            var title: String {
                let name = switch action {
                    case .comment: "Comment"
                    case .catalog: "Catalog"
                    case .versions: "Versions"
                    case .other: "Other"
                    case .createReview: "Create review"
                    case .addComment: "Add comment"
                    case .submitReview: "Submit review"
                    case .reconcileReview: "Check submission"
                    case .codeDiscussion: "Code discussion"
                    case .resolveThread: "Resolve thread"
                    case .reopenThread: "Reopen thread"
                }
                return number.map { "\(name) #\($0.formatted())" } ?? name
            }
        }

        let number: Int
        let step: TestRecording.Step
        let firstFailure: Bool
        let change: String
        let counts: String
        var id: Int {
            number
        }

        var operation: Operation {
            Operation(action: step.operation, number: step.alias?.operation)
        }

        var metadata: String {
            var parts = [operation.title]
            if let draft = step.alias?.draft, let version = step.alias?.version {
                parts.append("Draft \(draft.formatted()) v\(version.formatted())")
            }
            parts.append("\(step.tick.formatted()) ms")
            return parts.joined(separator: " · ")
        }

        var spoken: String {
            [
                "Step \(number.formatted())",
                firstFailure ? "First failure" : "",
                step.device.name,
                change.replacingOccurrences(of: " → ", with: " to "),
                metadata,
                counts,
            ]
            .filter { !$0.isEmpty }.joined(separator: ". ")
        }

        static func missingFailure(_ failure: TestRecording.Failure) -> Self? {
            guard let detail = failure.detail else { return nil }
            // A gap breaks continuity. Do not carry counts forward into a saved summary.
            var history = History()
            return Self(
                number: failure.step,
                step: detail,
                firstFailure: true,
                change: history.observe(detail),
                counts: "",
            )
        }

        static func timeline(_ recording: TestRecording) -> [Self] {
            var history = [Operation: History]()
            return recording.steps.enumerated().map { offset, step in
                let key = Operation(action: step.operation, number: step.alias?.operation)
                let change = history[key, default: History()].observe(step)
                return Self(
                    number: offset + 1,
                    step: step,
                    firstFailure: offset + 1 == recording.failure?.step,
                    change: change,
                    counts: history[key]?.counts ?? "",
                )
            }
        }

        /// An attempt is an observed event. Saved and visible counts only exist
        /// after a measurement. Never infer a save from a request or an HTTP 200.
        private struct History {
            struct Metric: Hashable {
                let device: TestRecording.Device
                let observation: TestRecording.Observation
            }

            var attempts = 0
            var values = [Metric: Int]()

            var counts: String {
                var parts = [String]()
                if attempts > 0 {
                    parts.append(attempts == 1 ? "1 attempt" : "\(attempts.formatted()) attempts")
                }
                if let saved = values[Metric(device: .mini, observation: .saved)] {
                    parts.append("\(saved.formatted()) saved")
                }
                for device in [TestRecording.Device.phone, .mac] {
                    if let count = values[Metric(device: device, observation: .visible)] {
                        parts.append("\(count.formatted()) visible on \(device.name)")
                    }
                }
                return parts.joined(separator: " · ")
            }

            mutating func observe(_ step: TestRecording.Step) -> String {
                switch step.kind {
                    case let .decision(action):
                        return action.title
                    case .event(.attempt):
                        attempts += 1
                        return "Attempt \(attempts.formatted())"
                    case let .event(observation):
                        return observation.title
                    case let .measurement(observation, value):
                        return update(step.device, observation, value)
                    case let .check(observation, actual, expected):
                        return update(step.device, observation, actual) + " · expected \(expected.formatted())"
                    case let .issue(reason, site):
                        guard let site else { return reason.title }
                        let location = "line \(site.line.formatted()), column \(site.column.formatted())"
                        return "\(reason.title) at \(location)"
                    case let .request(bytes):
                        return "Sent \(bytes.formatted()) B"
                    case let .response(status, bytes):
                        return "HTTP \(status) · received \(bytes.formatted()) B"
                }
            }

            mutating func update(
                _ device: TestRecording.Device,
                _ observation: TestRecording.Observation,
                _ value: Int,
            ) -> String {
                let key = Metric(device: device, observation: observation)
                let previous = values.updateValue(value, forKey: key)
                var result = observation.title + " "
                if let previous, previous != value {
                    result += "\(previous.formatted()) → "
                }
                return result + value.formatted()
            }
        }
    }

    extension TestRecording.Device {
        var name: String {
            switch self {
                case .phone: "iPhone"
                case .mini: "Mac mini"
                case .mac: "MacBook"
                case .github: "GitHub"
            }
        }
    }

    extension TestRecording.Scenario {
        var title: String {
            switch self {
                case .lostReply: "The reply went missing"
                case .lostRequest: "The request went missing"
                case .cutReply: "The reply was incomplete"
                case .missedUpdate: "A device missed an update"
                case .unchangedCatalog: "The catalog stayed the same"
                case .control: "Test control"
                case .interleaved: "Overlapping sends"
                case .duplicate: "A comment appeared twice"
            }
        }
    }

    extension TestRecording.Failure.Reason {
        var title: String {
            switch self {
                case .assertion: "Assertion failed"
                case .check: "Check failed"
                case .thrown: "Test threw an error"
            }
        }
    }

    extension TestRecording.Decision {
        fileprivate var title: String {
            switch self {
                case .offline: "Go offline"
                case .dropReply: "Drop reply"
                case .dropRequest: "Drop request"
                case .cutReply: "Cut reply short"
                case .reconnect: "Reconnect"
                case .missHints: "Miss change hints"
                case .push: "Push a change"
                case .check: "Check for changes"
                case .poll: "Poll"
                case .resume: "Resume change hints"
                case .retry: "Retry"
            }
        }
    }

    extension TestRecording.Observation {
        fileprivate var title: String {
            switch self {
                case .signal: "Signal"
                case .read: "Read"
                case .write: "Write"
                case .checkpoint: "Checkpoint"
                case .publication: "Publication"
                case .pending: "Pending"
                case .attempt: "Attempts"
                case .saved: "Saved"
                case .visible: "Visible"
                case .receipt: "Receipt"
                case .head: "Head"
                case .dropped: "Delivery dropped"
                case .scheduled: "Scheduled"
                case .registered: "Plan registered"
                case .started: "Service started"
                case .catalogEnabled: "Catalog enabled"
                case .paired: "Paired"
                case .timedOut: "Timed out"
                case .ready: "Ready"
                case .deadline: "Deadline (ms)"
                case .blocked: "Blocked"
                case .waiting: "Waiting"
                case .held: "Held"
                case .timers: "Timers"
                case .heldReplies: "Held replies"
                case .teardown: "Cleanup complete"
                case .cleanupFailed: "Cleanup failed"
            }
        }
    }
#endif
