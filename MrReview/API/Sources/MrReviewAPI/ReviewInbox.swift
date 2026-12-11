import Foundation

public enum InboxSection: String, Codable, Hashable, Sendable, CaseIterable {
    case owner
    case ready
    case agent
    case snoozed
    case saved
    case resume
    /// An alert can open a completed private answer without creating a task.
    case activity
}

public struct InboxCodeTarget: Codable, Hashable, Sendable {
    public let id: PullID
    public let registration: UUID
    public let threadID: String?
    public let messageID: String?
    public let anchor: CodeAnchor?
    public let question: UUID?
    public let draft: UUID?
    public let submission: UUID?
    public let action: UUID?
    public let url: URL?

    public init(
        id: PullID,
        registration: UUID,
        threadID: String? = nil,
        messageID: String? = nil,
        anchor: CodeAnchor? = nil,
        question: UUID? = nil,
        draft: UUID? = nil,
        submission: UUID? = nil,
        action: UUID? = nil,
        url: URL? = nil,
    ) {
        self.id = id
        self.registration = registration
        self.threadID = threadID
        self.messageID = messageID
        self.anchor = anchor
        self.question = question
        self.draft = draft
        self.submission = submission
        self.action = action
        self.url = url
    }
}

public enum InboxTarget: Codable, Hashable, Sendable {
    case plan(String)
    case passage(ReviewDestination)
    case batch(String)
    case draft(reviewID: String, draftID: String, versionID: String, destination: String?)
    case pull(PullID, registration: UUID)
    case code(InboxCodeTarget)
    case bookmark(ProgressBookmark)
}

public struct InboxAlert: Codable, Hashable, Sendable, Identifiable {
    /// Only this opaque value belongs in notification routing data. Refresh
    /// and locate the matching alert again before opening its destination.
    public let id: String
    public let fire: Date?
    public init(id: String, fire: Date?) {
        self.id = id; self.fire = fire
    }
}

public struct InboxRow: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let version: String
    public let section: InboxSection
    public let source: String
    public let title: String
    public let reason: String
    public let remaining: Int?
    public let stackID: String?
    public let stackPosition: Int?
    public let target: InboxTarget
    public let stale: Bool
    /// Retain the last mutation ID even after a cancellation. An older
    /// offline save must not undo a newer cancellation.
    public let choice: UUID?
    public let due: Date?
    /// A stale row keeps its opaque identity so an existing notification can
    /// request verification. Never schedule or navigate from a stale row.
    public let alert: InboxAlert?
    /// Present for an unopened PR. Its creation time gives New reviews a stable cross-repository
    /// order.
    public let newReviewCreatedAt: Date?

    public init(
        id: String,
        version: String,
        section: InboxSection,
        source: String,
        title: String,
        reason: String,
        remaining: Int? = nil,
        stackID: String? = nil,
        stackPosition: Int? = nil,
        target: InboxTarget,
        stale: Bool = false,
        choice: UUID? = nil,
        due: Date? = nil,
        alert: InboxAlert? = nil,
        newReviewCreatedAt: Date? = nil,
    ) {
        self.id = id
        self.version = version
        self.section = section
        self.source = source
        self.title = title
        self.reason = reason
        self.remaining = remaining
        self.stackID = stackID
        self.stackPosition = stackPosition
        self.target = target
        self.stale = stale
        self.choice = choice
        self.due = due
        self.alert = alert
        self.newReviewCreatedAt = newReviewCreatedAt
    }
}

public struct InboxPage: Codable, Hashable, Sendable {
    public let revision: String
    public let next: String?
    public let rows: [InboxRow]
    public let refreshed: Date
    public let issues: [String]
    public let baselinePending: Bool
    public let pendingDiscussions: [PullID]
    public let emptySelection: Bool
    /// Earlier 0013 servers and saved pages omit this signal. Pending discussions
    /// alone can include failed checks even after a refresh finishes.
    public let refreshing: Bool?
    /// Clients send first-open receipts only to minis that advertise support.
    public let supportsOpenReceipts: Bool?
    public init(
        revision: String,
        next: String?,
        rows: [InboxRow],
        refreshed: Date,
        issues: [String],
        emptySelection: Bool,
        baselinePending: Bool = false,
        pendingDiscussions: [PullID] = [],
        refreshing: Bool? = nil,
        supportsOpenReceipts: Bool? = nil,
    ) {
        self.revision = revision
        self.next = next
        self.rows = rows
        self.refreshed = refreshed
        self.issues = issues
        self.emptySelection = emptySelection
        self.baselinePending = baselinePending
        self.pendingDiscussions = pendingDiscussions
        self.refreshing = refreshing
        self.supportsOpenReceipts = supportsOpenReceipts
    }
}

public struct InboxChange: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let rowID: String
    public let version: String
    public let expected: UUID?
    public let due: Date?

    public init(id: UUID = UUID(), rowID: String, version: String, expected: UUID?, due: Date?) {
        self.id = id
        self.rowID = rowID
        self.version = version
        self.expected = expected
        self.due = due
    }
}

public struct InboxCopy: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let reviewID: String
    public let batchID: String
    public let requests: [String]

    public init(id: UUID = UUID(), reviewID: String, batchID: String, requests: [String]) {
        self.id = id
        self.reviewID = reviewID
        self.batchID = batchID
        self.requests = requests
    }
}

/// Opening any comparison acknowledges the PR for this registration, including across later pushes.
public struct InboxOpen: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let pull: PullID
    public let registration: UUID

    public init(id: UUID = UUID(), pull: PullID, registration: UUID) {
        self.id = id
        self.pull = pull
        self.registration = registration
    }
}

public enum InboxRequest: Codable, Hashable, Sendable {
    case read(after: String?)
    case save(InboxChange)
    case copied(InboxCopy)
    case opened(InboxOpen)
}
