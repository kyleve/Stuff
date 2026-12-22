import Foundation

public struct CodeOrigin: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public init(id: String, label: String) {
        self.id = id; self.label = label
    }
}

public struct CodeQuestion: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let anchor: CodeAnchor
    public let origin: CodeOrigin
    public let previous: UUID?
    public let text: String
    public init(id: UUID, anchor: CodeAnchor, origin: CodeOrigin, previous: UUID?, text: String) {
        self.id = id; self.anchor = anchor; self.origin = origin; self.previous = previous; self
            .text = text
    }
}

public struct CodeExchange: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID {
        question.id
    }

    public let question: CodeQuestion
    public let answer: String?
    public let issue: String?
    public init(question: CodeQuestion, answer: String?, issue: String?) {
        self.question = question; self.answer = answer; self.issue = issue
    }
}

public struct CodeWorkspace: Codable, Hashable, Sendable {
    public var captureOrder: DiscussionOrder?
    /// Saved drafts are shared across comparisons. Linked conversations are not.
    public var originComparison: String?
    public let unsynced: Set<UUID>
    public let drafts: [CodeDraft]
    public let origins: [CodeOrigin]
    public let questions: [CodeExchange]
    public let feedback: CodeFeedback?
    public let issue: String?
    public let submissions: [CodeSubmission]
    public let actions: [CodeThreadAction]

    public init(
        drafts: [CodeDraft],
        origins: [CodeOrigin],
        questions: [CodeExchange],
        feedback: CodeFeedback?,
        issue: String?,
        submissions: [CodeSubmission],
        actions: [CodeThreadAction],
        unsynced: Set<UUID> = [],
    ) {
        self.unsynced = unsynced
        self.drafts = drafts; self.origins = origins; self.questions = questions; self
            .feedback = feedback; self.issue = issue; self.submissions = submissions; self
            .actions = actions
    }
}

/// Only a private save can enter the device outbox. The other operations need
/// a live response. In particular, reconnecting must never submit a review.
public enum CodeOperation: Codable, Sendable {
    case read
    case save(CodeDraft)
    case discard(UUID)
    case ask(CodeQuestion)
    case preview([UUID])
    case submit(UUID, CodePreview)
    case reconcile(UUID)
    case confirmDiscard(UUID)
    case thread(UUID, CodeThread, resolve: Bool)
}
