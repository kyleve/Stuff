import Foundation

public enum ImmediateAnswerState: String, Codable, Sendable {
    case queued
    case answering
    case answered
    case failed
    case cancelled
    case needsPermission
}

public struct ImmediateAnswer: Codable, Hashable, Sendable {
    public let threadID: String
    public let requestID: String
    public let assignmentID: String
    public let openingID: String
    public let state: ImmediateAnswerState
    public let message: String

    public init(
        threadID: String,
        requestID: String,
        assignmentID: String,
        openingID: String,
        state: ImmediateAnswerState,
        message: String,
    ) {
        self.threadID = threadID
        self.requestID = requestID
        self.assignmentID = assignmentID
        self.openingID = openingID
        self.state = state
        self.message = message
    }
}

/// Describes the context the owner can share. The opaque ID changes when
/// the Mac changes the binding, even if both agents would look the same.
public struct ReviewAgent: Codable, Hashable, Sendable {
    public let id: String
    public let forksConversation: Bool

    public init(id: String, forksConversation: Bool) {
        self.id = id
        self.forksConversation = forksConversation
    }
}

public struct ImmediateAnswers: Codable, Hashable, Sendable {
    public let available: Bool
    public let jobs: [ImmediateAnswer]
    public let agent: ReviewAgent?

    public init(available: Bool, jobs: [ImmediateAnswer], agent: ReviewAgent? = nil) {
        self.available = available
        self.jobs = jobs
        self.agent = agent
    }
}

/// Retry grants permission for the one assignment the owner just inspected.
/// An operation ID makes a lost response safe to retry after a later failure.
public struct ImmediateRetry: Codable, Hashable, Sendable {
    public let association: PullAssociation?
    public let threadID: String
    public let requestID: String
    public let assignmentID: String
    public let openingID: String
    public let id: String
    public let discussionDigest: String
    public let agentID: String?

    public init(
        threadID: String,
        requestID: String,
        assignmentID: String,
        openingID: String,
        id: String,
        discussionDigest: String,
        agentID: String? = nil,
        association: PullAssociation? = nil,
    ) {
        self.threadID = threadID
        self.requestID = requestID
        self.assignmentID = assignmentID
        self.openingID = openingID
        self.id = id
        self.discussionDigest = discussionDigest
        self.association = association
        self.agentID = agentID
    }
}
