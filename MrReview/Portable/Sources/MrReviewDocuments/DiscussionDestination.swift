import Foundation
import MrReviewAPI

extension PlanLibrary {
    /// Inbox routes must use the same normalized identity as the Markdown
    /// reader, including for a detached target whose page no longer exists.
    public static func discussionPageID(_ path: String) -> String {
        Reference.pageID(path)
    }
}

public struct InboxPlanInputs: Sendable {
    public let content: ReviewContent
    public let discussion: ReviewDiscussion
    public let files: [String: Data]
}

extension PlanLibrary {
    /// Reuse the same verified bytes as the reader. Never ask Git to compute
    /// working-tree status, which could invoke a checkout's clean filters.
    public func inboxInputs(series: String) throws -> InboxPlanInputs {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let snapshot = try readLocked(series: series)
        return try inboxInputs(transaction: transaction, series: series, snapshot: snapshot)
    }

    func inboxInputs(
        transaction: DiscussionTransaction,
        series: String,
        snapshot: SeriesSnapshot,
    ) throws -> InboxPlanInputs {
        let index = try DiscussionIndex(root: transaction.root, series: series)
        var files = snapshot.inputs
        for file in index.sortedFiles {
            files[file.record.path] = file.bytes
        }
        let discussion = index.discussion(in: snapshot.content, revision: nil, earlier: nil)
        try transaction.verify()
        return InboxPlanInputs(content: snapshot.content, discussion: discussion, files: files)
    }
}
