import Foundation

/// A local, data-only trace. Executable replay and all fault injection live in host tests.
public struct TestRecording: Codable, Sendable, Equatable {
    public static let maximumSteps = 1024
    public static let maximumBytes = 256 * 1024

    public private(set) var format = 2
    public private(set) var fixture = 1
    public private(set) var build = ReviewBuild.id
    public let scenario: Scenario
    public let steps: [Step]
    public let failure: Failure?
    public let truncated: Bool
    public let control: Bool

    public init(
        scenario: Scenario,
        steps: [Step],
        failure: Failure?,
        truncated: Bool,
        control: Bool,
    ) {
        self.scenario = scenario
        self.steps = steps
        self.failure = failure
        self.truncated = truncated
        self.control = control
    }

    public enum Scenario: String, Codable, Sendable {
        case lostReply
        case lostRequest
        case cutReply
        case missedUpdate
        case unchangedCatalog
        case control
        case interleaved
        case duplicate
    }

    public enum Device: String, Codable, Sendable {
        case phone
        case mac
        case mini
        case github
    }

    public enum Operation: String, Codable, Sendable {
        case comment
        case catalog
        case versions
        case createReview
        case reconcileReview
        case codeDiscussion
        case addComment
        case submitReview
        case resolveThread
        case reopenThread
        case other
    }

    public enum Decision: String, Codable, Sendable {
        case offline
        case dropReply
        case dropRequest
        case cutReply
        case reconnect
        case missHints
        case push
        case check
        case poll
        case resume
        case retry
    }

    public enum Observation: String, Codable, Sendable {
        case signal
        case read
        case write
        case checkpoint
        case publication
        case pending
        case attempt
        case saved
        case visible
        case receipt
        case head
        case dropped
        case scheduled
        case registered
        case started
        case catalogEnabled
        case paired
        case timedOut
        case ready
        case deadline
        case blocked
        case waiting
        case held
        case timers
        case heldReplies
        case teardown
        case cleanupFailed
    }

    /// Different assertions between the same two actions must not replay as a match.
    /// Record coordinates only. The absolute file path can contain the user's name.
    public struct Site: Codable, Equatable, Sendable {
        public let line: Int
        public let column: Int

        public init(line: Int, column: Int) {
            self.line = line
            self.column = column
        }
    }

    /// These small numbers are assigned inside one scenario. Nothing identifies
    /// a real account, review or device outside the recording.
    public struct Alias: Hashable, Codable, Sendable {
        public let operation: Int
        public let draft: Int?
        public let version: Int?

        public init(operation: Int, draft: Int? = nil, version: Int? = nil) {
            self.operation = operation
            self.draft = draft
            self.version = version
        }
    }

    public struct Step: Codable, Equatable, Sendable {
        public enum Kind: Codable, Equatable, Sendable {
            case decision(Decision)
            case event(Observation)
            case measurement(Observation, value: Int)
            case request(bytes: Int)
            case response(status: Int, bytes: Int)
            case check(Observation, actual: Int, expected: Int)
            case issue(Failure.Reason, Site?)
        }

        public let device: Device
        public let operation: Operation
        public let tick: Int
        public let kind: Kind
        public let alias: Alias?

        public init(
            device: Device,
            operation: Operation,
            tick: Int,
            kind: Kind,
            alias: Alias? = nil,
        ) {
            self.device = device
            self.operation = operation
            self.tick = tick
            self.kind = kind
            self.alias = alias
        }

        public var failure: Failure.Reason? {
            switch kind {
                case let .issue(reason, _): reason
                case let .check(_, actual, expected) where actual != expected: .check
                case .check, .decision, .event, .measurement, .request, .response: nil
            }
        }

        public var controlled: Bool {
            switch kind {
                case .decision, .check, .issue: true
                case .event(.receipt): alias != nil
                case .event, .request, .response, .measurement: false
            }
        }
    }

    public struct Failure: Codable, Equatable, Sendable {
        public enum Reason: String, Codable, Sendable {
            case check
            case assertion
            case thrown
        }

        public let reason: Reason
        public let step: Int
        /// Only needed when the first failure falls outside the retained prefix.
        public let detail: Step?

        public init(reason: Reason, step: Int, detail: Step? = nil) {
            self.reason = reason
            self.step = step
            self.detail = detail
        }
    }

    public enum Problem: Error {
        case tooLarge
        case incompatible
        case incomplete
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        guard data.count <= Self.maximumBytes else { throw Problem.incomplete }
        return data
    }

    public static func read(_ url: URL) throws -> Self {
        guard url.isFileURL,
              try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true
        else {
            throw Problem.incomplete
        }
        let file = try FileHandle(forReadingFrom: url)
        let data: Data?
        do {
            data = try file.read(upToCount: maximumBytes + 1)
        } catch {
            try file.close()
            throw error
        }
        try file.close()
        guard let data else { throw Problem.incomplete }
        return try decode(data)
    }

    public static func decode(_ data: Data) throws -> Self {
        guard data.count <= maximumBytes else { throw Problem.tooLarge }
        let report = try JSONDecoder().decode(Self.self, from: data)
        // Only the bounded vocabulary produced by this version is admitted.
        // Re-encoding rejects unknown keys and ambiguous duplicate fields.
        guard report.format == 2, report.fixture == 1, report.build == ReviewBuild.id,
              try report.encoded() == data else { throw Problem.incompatible }
        try report.validate()
        return report
    }

    private func validate() throws {
        guard !steps.isEmpty, steps.count <= Self.maximumSteps else { throw Problem.incomplete }
        let first = steps.firstIndex { $0.failure != nil }
        if let failure, let detail = failure.detail {
            guard truncated, first == nil, failure.step > steps.count,
                  detail.failure == failure.reason else { throw Problem.incomplete }
        } else {
            guard failure?.step == first.map({ $0 + 1 }),
                  failure?.reason == first.flatMap({ steps[$0].failure })
            else {
                throw Problem.incomplete
            }
        }

        var aliases = [Int: Alias]()
        for step in steps + (failure?.detail.map { [$0] } ?? []) {
            guard step.tick >= 0, step.tick <= Int(Int32.max) else { throw Problem.incomplete }
            if let alias = step.alias {
                let range = 1 ... Self.maximumSteps
                guard range.contains(alias.operation),
                      (alias.draft == nil) == (alias.version == nil),
                      alias.draft.map(range.contains) ?? true,
                      alias.version.map(range.contains) ?? true,
                      aliases[alias.operation].map({ $0 == alias }) ?? true
                else { throw Problem.incomplete }
                aliases[alias.operation] = alias
            }
            switch step.kind {
                case let .response(status, bytes):
                    guard (100 ... 599).contains(status),
                          bytes >= 0 else { throw Problem.incomplete }
                case let .request(bytes):
                    guard bytes >= 0 else { throw Problem.incomplete }
                case let .issue(_, site?):
                    guard site.line > 0, site.column > 0 else { throw Problem.incomplete }
                case let .measurement(_, value):
                    guard value >= 0 else { throw Problem.incomplete }
                case let .check(_, actual, expected):
                    guard actual >= 0, expected >= 0 else { throw Problem.incomplete }
                case .issue, .event, .decision: break
            }
        }
    }
}
