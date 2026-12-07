import Foundation
import MrReviewAPI
import MrReviewCore
import Observation

@MainActor @Observable
final class ReviewActivity {
    struct Key: Equatable {
        let connected: Bool
        let summary: ReviewSummary?
    }

    var clearance: ReviewClearance?
    var clearanceError: (any Error)?
    var checked: Key?
    var attempt = UUID()
}

extension DiscussionReader {
    var connected: Bool {
        if case .current = session.connection {
            true
        } else {
            false
        }
    }

    var activityKey: ReviewActivity.Key {
        ReviewActivity.Key(connected: connected, summary: summary)
    }

    var hasCurrentCheck: Bool {
        canWrite && connected && activity.checked == activityKey && activity.clearanceError == nil
            && outbox.pending.isEmpty && outbox.syncIssue == nil && loadError == nil
            && summary?.discussionIssue == nil && discussion?.issues.isEmpty == true
            && summary?.discussionDigest == discussion?.digest
            && summary?.guidanceDigest == discussion?.guidanceDigest
    }

    func refreshActivity() async {
        let key = activityKey
        guard key.summary != nil else { return }
        let attempt = UUID()
        activity.attempt = attempt
        if !canWrite {
            activity.clearance = nil
            activity.checked = nil
            return
        }
        do {
            let report = try await session.clearance(reviewID)
            guard !Task.isCancelled, activity.attempt == attempt, key == activityKey else { return }
            activity.clearance = report
            activity.clearanceError = nil
            activity.checked = key
        } catch {
            guard !Task.isCancelled, activity.attempt == attempt, key == activityKey else { return }
            activity.clearanceError = error
        }
    }
}
