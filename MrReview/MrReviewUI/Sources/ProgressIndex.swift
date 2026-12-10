import Foundation
import MrReviewAPI
import MrReviewCore

/// Each reader keeps one index. A bookmark changes the snapshot version and
/// the send queue, even though every file and review decision can stay equal.
/// Read bookmarks, undo and authorization from the live snapshot separately.
@MainActor final class ProgressIndex {
    private struct Inputs: Equatable {
        let review: ProgressReview
        let files: [ProgressFile]
        let pending: [ProgressWrite]
        let problems: [UUID: String]
        let uncertain: Set<UUID>
        let accepted: [ProgressWrite]
        let paths: [UUID: String]
    }

    private struct Entry {
        let inputs: Inputs
        let index: LocalProgress
    }

    private var cached: Entry?

    func read(_ snapshot: ProgressSnapshot?, session: ReviewSession) -> LocalProgress? {
        read(
            snapshot,
            pending: session.pendingProgress,
            problems: session.progressIssues,
            uncertain: session.uncertainProgress,
            accepted: session.acceptedProgress,
            paths: session.decisionPaths,
        )
    }

    func read(
        _ snapshot: ProgressSnapshot?,
        pending: [ProgressWrite],
        problems: [UUID: String],
        uncertain: Set<UUID>,
        accepted: [ProgressWrite],
        paths: [UUID: String],
    ) -> LocalProgress? {
        guard let snapshot else {
            cached = nil
            return nil
        }
        let inputs = Inputs(
            review: snapshot.review,
            files: snapshot.files,
            pending: pending.filter(\.isDecision),
            problems: problems,
            uncertain: uncertain,
            accepted: accepted,
            paths: paths,
        )
        if let cached, cached.inputs == inputs {
            return cached.index
        }
        let index = LocalProgress(
            snapshot: snapshot,
            pending: inputs.pending,
            problems: problems,
            uncertain: uncertain,
            accepted: accepted,
            paths: paths,
        )
        cached = Entry(inputs: inputs, index: index)
        return index
    }
}
