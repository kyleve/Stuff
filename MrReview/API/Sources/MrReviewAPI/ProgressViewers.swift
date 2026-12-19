import Foundation

/// A selection offered by the server for one retained mark. The client sends
/// its ID back with the current progress generation before loading source.
public struct ProgressViewerChoice: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let target: PullViewerTarget
    public let baseline: String
    public let before: String
    public let after: String
    public let files: Int
    public let examplePath: String

    public init(
        id: String,
        target: PullViewerTarget,
        baseline: String,
        before: String,
        after: String,
        files: Int,
        examplePath: String,
    ) {
        self.id = id
        self.target = target
        self.baseline = baseline
        self.before = before
        self.after = after
        self.files = files
        self.examplePath = examplePath
    }
}

public struct ProgressViewerOptions: Codable, Hashable, Sendable {
    public let target: ProgressTarget
    public let choices: [ProgressViewerChoice]
    public let issue: String?

    public init(target: ProgressTarget, choices: [ProgressViewerChoice], issue: String?) {
        self.target = target
        self.choices = choices
        self.issue = issue
    }
}
