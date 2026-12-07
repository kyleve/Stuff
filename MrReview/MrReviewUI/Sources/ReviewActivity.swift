import Foundation
import MrReviewAPI
import MrReviewCore
import Observation

struct AnswerAuthorization: Equatable {
    let agent: ReviewAgent
    let discussionDigest: String
}

/// Device-local sends and Mac-side jobs have separate receipts. Never infer
/// that a model ran from a Git message, a copied batch or a local enqueue.
@MainActor @Observable
final class ReviewActivity {
    struct Key: Equatable {
        let connected: Bool
        let summary: ReviewSummary?
    }

    var answers: ImmediateAnswers?
    var answersError: (any Error)?
    var clearance: ReviewClearance?
    var clearanceError: (any Error)?
    var checked: Key?
    var attempt = UUID()
    var retrying = false
    var retries: [String: ImmediateRetry] = [:]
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

    var answerAuthorization: AnswerAuthorization? {
        guard canWrite, connected, activity.answersError == nil,
              let answers = activity.answers, answers.available, let agent = answers.agent,
              let digest = discussion?.digest else { return nil }
        return AnswerAuthorization(agent: agent, discussionDigest: digest)
    }

    var canAsk: Bool {
        answerAuthorization != nil
    }

    func accepts(_ permission: AnswerAuthorization) -> Bool {
        guard answerAuthorization == permission else {
            error = DiscussionError
                .conflict(
                    "The discussion or Codex connection changed. Check the question and confirm again.",
                )
            return false
        }
        return true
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
            activity.answers = nil
            activity.retries = [:]
            activity.clearance = nil
            activity.checked = nil
            return
        } else {
            do {
                let jobs = try await session.answers(reviewID)
                guard !Task.isCancelled, activity.attempt == attempt,
                      key == activityKey else { return }
                activity.answers = jobs
                activity.answersError = nil
            } catch {
                guard !Task.isCancelled, activity.attempt == attempt,
                      key == activityKey else { return }
                activity.answersError = error
            }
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

    func ask(_ editor: DiscussionComposer, version: String, permission: AnswerAuthorization) {
        guard composer === editor, version == editor.versionID,
              let action = editor.action(.immediate)
        else {
            error = DiscussionError
                .conflict("The conversation or draft changed. Review it before asking again.")
            return
        }
        submit(action, from: editor, permission: permission)
    }

    func retryAnswer(_ job: ImmediateAnswer, permission: AnswerAuthorization) {
        guard !activity.retrying, accepts(permission) else { return }
        let retry: ImmediateRetry
        if let previous = activity.retries[job.assignmentID],
           previous.discussionDigest == permission.discussionDigest,
           previous.agentID == permission.agent.id
        {
            retry = previous
        } else {
            retry = ImmediateRetry(
                threadID: job.threadID,
                requestID: job.requestID,
                assignmentID: job.assignmentID,
                openingID: job.openingID,
                id: UUID().uuidString.lowercased(),
                discussionDigest: permission.discussionDigest,
                agentID: permission.agent.id,
            )
            activity.retries[job.assignmentID] = retry
        }
        activity.retrying = true
        Task {
            defer { activity.retrying = false }
            do {
                _ = try await session.retry(retry, reviewID: reviewID)
                guard canWrite else { return }
                activity.retries[job.assignmentID] = nil
                error = nil
                await refreshActivity()
            } catch {
                // A lost response must reuse the same permission on retry.
                self.error = error
            }
        }
    }
}
