import Foundation

/// Preserve the quoted source on its original side, even when a later push
/// makes the line impossible to place. A file comment has no side or range.
public struct CodeAnchor: Codable, Hashable, Sendable {
    public let target: PullRead
    public let commit: String
    public let path: String
    public let side: PullSide?
    public let lines: ClosedRange<Int>?
    public let quote: String

    public init(
        target: PullRead,
        commit: String,
        path: String,
        side: PullSide?,
        lines: ClosedRange<Int>?,
        quote: String,
    ) {
        self.target = target
        self.commit = commit
        self.path = path
        self.side = side
        self.lines = lines
        self.quote = quote
    }
}

public struct CodeDraft: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let version: UUID
    public let parent: UUID?
    public let anchor: CodeAnchor
    public let threadID: String?
    public let body: String
    public let includesAgentText: Bool

    public init(
        id: UUID,
        version: UUID,
        parent: UUID?,
        anchor: CodeAnchor,
        threadID: String?,
        body: String,
        includesAgentText: Bool,
    ) {
        self.id = id
        self.version = version
        self.parent = parent
        self.anchor = anchor
        self.threadID = threadID
        self.body = body
        self.includesAgentText = includesAgentText
    }

    /// The preview and GitHub must use exactly the same text, including
    /// attribution for excerpts deliberately copied from a private answer.
    public var publicationBody: String {
        includesAgentText ? body + "\n\nIncludes text written by the review agent." : body
    }
}

public struct CodeMessage: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let author: String?
    public let mine: Bool
    public let body: String
    public let url: URL
    public let updated: String
    public let reviewID: String?
    public let replyTo: String?
    public let state: String?

    public init(
        id: String,
        author: String?,
        mine: Bool,
        body: String,
        url: URL,
        updated: String,
        reviewID: String?,
        replyTo: String?,
        state: String?,
    ) {
        self.id = id
        self.author = author
        self.mine = mine
        self.body = body
        self.url = url
        self.updated = updated
        self.reviewID = reviewID
        self.replyTo = replyTo
        self.state = state
    }
}

public struct CodeThread: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let path: String
    public let side: PullSide?
    public let startSide: PullSide?
    public let lines: ClosedRange<Int>?
    public let originalLines: ClosedRange<Int>?
    public let originalCommit: String?
    public let quote: String
    public let resolved: Bool
    public let outdated: Bool
    public let canReply: Bool
    public let canResolve: Bool
    public let canReopen: Bool
    public let messages: [CodeMessage]
    public var url: URL? {
        messages.first?.url
    }

    public init(
        id: String,
        path: String,
        side: PullSide?,
        startSide: PullSide?,
        lines: ClosedRange<Int>?,
        originalLines: ClosedRange<Int>?,
        originalCommit: String?,
        quote: String,
        resolved: Bool,
        outdated: Bool,
        canReply: Bool,
        canResolve: Bool,
        canReopen: Bool,
        messages: [CodeMessage],
    ) {
        self.id = id
        self.path = path
        self.side = side
        self.startSide = startSide
        self.lines = lines
        self.originalLines = originalLines
        self.originalCommit = originalCommit
        self.quote = quote
        self.resolved = resolved
        self.outdated = outdated
        self.canReply = canReply
        self.canResolve = canResolve
        self.canReopen = canReopen
        self.messages = messages
    }
}

public struct CodeReview: Codable, Hashable, Sendable, Identifiable {
    public let summary: CodeMessage
    public let commit: String?
    public let messages: [CodeMessage]
    public var id: String {
        summary.id
    }

    public var pending: Bool {
        summary.state == "PENDING"
    }

    public init(summary: CodeMessage, commit: String?, messages: [CodeMessage]) {
        self.summary = summary
        self.commit = commit
        self.messages = messages
    }
}

public struct CodeScope: Codable, Hashable, Sendable {
    public let repository: PullRepository
    public let viewerID: String
    public let id: PullID
    public let pullNodeID: String
    public let baseRef: String
    public let base: String
    public let head: String
    public let state: String
    public let changedFiles: Int

    public init(
        repository: PullRepository,
        viewerID: String,
        id: PullID,
        pullNodeID: String,
        baseRef: String,
        base: String,
        head: String,
        state: String,
        changedFiles: Int,
    ) {
        self.repository = repository
        self.viewerID = viewerID
        self.id = id
        self.pullNodeID = pullNodeID
        self.baseRef = baseRef
        self.base = base
        self.head = head
        self.state = state
        self.changedFiles = changedFiles
    }
}

/// A successful result is complete. Keep the previous timestamp and expose
/// the refresh error if a connection, nested reply page or identity check fails.
public struct CodeFeedback: Codable, Hashable, Sendable {
    public let scope: CodeScope
    public let threads: [CodeThread]
    public let reviews: [CodeReview]
    public let conversation: [CodeMessage]
    public let refreshed: Date
    public var pending: [CodeReview] {
        reviews.filter { $0.pending && $0.summary.mine }
    }

    public init(
        scope: CodeScope,
        threads: [CodeThread],
        reviews: [CodeReview],
        conversation: [CodeMessage],
        refreshed: Date,
    ) {
        self.scope = scope
        self.threads = threads
        self.reviews = reviews
        self.conversation = conversation
        self.refreshed = refreshed
    }
}

public struct CodePreview: Codable, Hashable, Sendable {
    public let scope: CodeScope
    public let comparison: String
    public let mergeBase: String
    public let drafts: [CodeDraft]
    public let replies: [CodeThread]

    public init(
        scope: CodeScope,
        comparison: String,
        mergeBase: String,
        drafts: [CodeDraft],
        replies: [CodeThread],
    ) {
        self.scope = scope
        self.comparison = comparison
        self.mergeBase = mergeBase
        self.drafts = drafts
        self.replies = replies
    }

    /// Swift string equality accepts canonically equivalent spellings. A
    /// publication preview binds the exact bytes the reviewer inspected.
    public func matchesExactly(_ other: Self) throws -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self) == encoder.encode(other)
    }

    public static let warning = "Anyone with repository access can read submitted comments. GitHub can change the PR or pending review between the final check and submission. Mr Review checks again afterward."
}

public struct CodeReceipt: Codable, Hashable, Sendable {
    public let version: UUID
    public let commentID: String
    public let url: URL?
    public let published: Bool
    public init(version: UUID, commentID: String, url: URL?, published: Bool) {
        self.version = version
        self.commentID = commentID
        self.url = url
        self.published = published
    }
}

/// Persist an uncertain step before its network call. Only a matching response
/// or independently verified publication can move that step forward.
public struct CodeSubmission: Codable, Hashable, Sendable, Identifiable {
    public enum Stage: String, Codable, Hashable, Sendable {
        case ready
        case pending
        case uncertain
        case blocked
        case submitted
        case discarded
    }

    public enum Intent: Codable, Hashable, Sendable {
        case create
        case add(version: UUID)
        case submit
    }

    public let id: UUID
    public let preview: CodePreview
    public var stage: Stage
    public var reviewID: String?
    public var receipts: [CodeReceipt]
    public var outstanding: Intent?
    public var issue: String?

    public init(id: UUID, preview: CodePreview) {
        self.id = id
        self.preview = preview
        stage = .ready
        reviewID = nil
        receipts = []
        outstanding = nil
        issue = nil
    }

    /// The owner can ask for a read-only discard check only while there
    /// is no evidence of publication and no unconfirmed submit request.
    public var canConfirmDiscard: Bool {
        holdsDrafts && reviewID != nil && stage != .submitted &&
            outstanding != .submit && !receipts.contains(where: \.published)
    }

    public var holdsDrafts: Bool {
        switch stage {
            case .ready, .pending, .uncertain: true
            case .blocked: reviewID != nil || outstanding != nil
            case .submitted: receipts.contains { !$0.published }
            case .discarded: false
        }
    }
}

public struct CodeThreadAction: Codable, Hashable, Sendable, Identifiable {
    public enum Stage: String, Codable, Hashable, Sendable {
        case ready
        case uncertain
        case observed
        case changed
    }

    public let id: UUID
    public let scope: CodeScope
    public let thread: CodeThread
    public let resolve: Bool
    public var stage: Stage
    public var observed: CodeThread?
    public var issue: String?

    public init(id: UUID, scope: CodeScope, thread: CodeThread, resolve: Bool) {
        self.id = id
        self.scope = scope
        self.thread = thread
        self.resolve = resolve
        stage = .ready
    }
}
