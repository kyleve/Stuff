import MrReviewAPI
import MrReviewCore
import SwiftUI

struct RequestAssignment: View {
    let reader: DiscussionReader
    let threadID: String
    let request: DiscussionRequest
    let message: String

    var body: some View {
        let permission = reader.answerAuthorization
        if request.handler == .batch {
            AskButton(
                title: "Move to Ask now",
                question: message,
                permission: permission,
                started: request.started,
            ) { captured in
                reader.submit(transfer(.immediate), permission: captured)
            }
            .disabled(reader.sending)
        } else {
            if let job, job.state == .failed || job.state == .needsPermission {
                AskButton(
                    title: "Retry answer",
                    question: message,
                    permission: permission,
                ) { captured in
                    reader.retryAnswer(job, permission: captured)
                }
                .disabled(reader.activity.retrying)
            } else if job == nil {
                Text("Saved on Mac mini. No confirmed answer job yet. Refresh to check its status.")
            }
            Button("Move to batch") { reader.submit(transfer(.batch)) }.disabled(reader.sending)
        }
        if !reader.canAsk {
            AnswerAvailability(reader: reader)
        }
    }

    private var job: ImmediateAnswer? {
        reader.activity.answers?.jobs.first {
            $0.threadID == threadID && $0.requestID == request.id &&
                $0.assignmentID == request.assignmentID && $0.openingID == request.openingID
        }
    }

    private func transfer(_ destination: DiscussionHandler) -> DiscussionAction {
        .transfer(
            threadID: threadID,
            requestID: request.id,
            assignmentID: request.assignmentID,
            openingID: request.openingID,
            handler: destination,
        )
    }
}

struct AnswerAvailability: View {
    let reader: DiscussionReader

    var body: some View {
        Group {
            if !reader.connected {
                Text("Reconnect to check immediate answers.")
            } else if let error = reader.activity.answersError {
                Text(explanation(error))
            } else if reader.activity.answers == nil {
                Text("Checking immediate answers…")
            } else {
                Text(
                    "To ask now, connect this plan to Codex on the Mac and start the service with ACP enabled. You can still add the question to a batch.",
                )
            }
        }
        .font(ReviewFont.footnote)
    }
}

struct AnswerHistory: View {
    let reader: DiscussionReader
    let threadID: String
    let messageID: String

    var body: some View {
        let jobs = reader.activity.answers?.jobs
            .filter { $0.threadID == threadID && $0.requestID == messageID } ?? []
        ForEach(jobs, id: \.assignmentID) { job in
            VStack(alignment: .leading) {
                Text("Ask now · " + job.state.label).font(ReviewFont.headline)
                if !job.message.isEmpty {
                    Text(verbatim: job.message)
                }
                if !reader.connected || reader.activity.answersError != nil {
                    Text("Last known status").font(ReviewFont.caption)
                }
            }
        }
    }
}

extension ImmediateAnswerState {
    var label: String {
        switch self {
            case .queued: "Queued"
            case .answering: "Answering"
            case .answered: "Answered"
            case .failed: "Failed"
            case .cancelled: "Cancelled"
            case .needsPermission: "Needs permission"
        }
    }
}
