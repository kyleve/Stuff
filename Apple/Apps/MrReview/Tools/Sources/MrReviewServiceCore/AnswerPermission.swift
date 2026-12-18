import Foundation
import MrReviewAPI

struct AnswerTarget: Codable, Equatable {
    let threadID: String
    let requestID: String
    let assignmentID: String
    let openingID: String

    func status(_ state: ImmediateAnswerState, _ message: String) -> ImmediateAnswer {
        ImmediateAnswer(
            threadID: threadID,
            requestID: requestID,
            assignmentID: assignmentID,
            openingID: openingID,
            state: state,
            message: message,
        )
    }

    func pending(in thread: ReviewThread) -> Bool {
        thread.id == threadID && !thread.resolved && thread.openingID == openingID &&
            thread.pending.contains {
                $0.id == requestID && $0.assignmentID == assignmentID &&
                    $0.openingID == openingID && $0.handler == .immediate
            }
    }

    static func beforeInstall(
        _ event: DiscussionEvent,
        recordID: String,
        previous: ReviewThread?,
    ) -> Self? {
        switch event.action {
            case .post(_, _, .immediate, _, _, _, _):
                Self(
                    threadID: recordID,
                    requestID: event.id,
                    assignmentID: event.id,
                    openingID: previous?.openingID ?? event.id,
                )
            case let .transfer(_, request, _, opening, .immediate):
                Self(
                    threadID: recordID,
                    requestID: request,
                    assignmentID: event.id,
                    openingID: opening,
                )
            default: nil
        }
    }
}

/// The grant and registration live outside Git. Hash the entire approved
/// prefix, including source context and message bytes. A copied ID or edited
/// event cannot inherit authority. Later messages never extend model input.
struct AnswerPermission: Codable, Equatable {
    static let actor = DiscussionActor.agent("Codex via ACP")
    let target: AnswerTarget
    let agentID: String
    let grantID: String
    let replyID: String
    let queuedAt: Date
    let viewed: DiscussionVersion
    private let prefix: String
    private(set) var replyDigest: String?
    private(set) var preparedReply: String?
    var state: ImmediateAnswerState = .queued
    var failure: String?

    init(target: AnswerTarget, grantID: String, agentID: String, events: [DiscussionEvent]) throws {
        self.target = target
        self.grantID = grantID
        self.agentID = agentID
        guard let request = events.first(where: { $0.id == target.requestID }),
              case let .post(anchor, _, _, _, _, _, _) = request.action
        else {
            throw DiscussionError.conflict("The original request is missing.")
        }
        viewed = DiscussionVersion(revision: anchor.revision, digest: anchor.digest)
        queuedAt = .now
        replyID = UUID().uuidString.lowercased()
        prefix = try Self.fingerprint(events, through: target.assignmentID)
    }

    private static func fingerprint(
        _ events: [DiscussionEvent],
        through assignment: String,
    ) throws -> String {
        guard let index = events.firstIndex(where: { $0.id == assignment }) else {
            throw DiscussionError.conflict("The approved assignment is missing.")
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try digest(encoder.encode(Array(events[...index])))
    }

    var active: Bool {
        state == .queued || state == .answering
    }

    func approvedThread(_ discussion: ReviewDiscussion) throws -> ReviewThread {
        guard discussion.issues.isEmpty,
              let thread = discussion.threads.first(where: { $0.id == target.threadID }),
              try Self.fingerprint(thread.events, through: target.assignmentID) == prefix
        else {
            throw DiscussionError
                .conflict("The original question or its source changed. Check the thread.")
        }
        return thread
    }

    func context(_ discussion: ReviewDiscussion) throws -> AnswerContext {
        let thread = try approvedThread(discussion)
        guard target.pending(in: thread) else {
            throw DiscussionError.conflict("The question is no longer assigned to this answer.")
        }
        return try AnswerContext(thread: thread, requestID: target.requestID)
    }

    func delivered(in discussion: ReviewDiscussion) -> Bool {
        guard let replyDigest, let thread = try? approvedThread(discussion),
              let event = thread.events.first(where: { $0.id == replyID }),
              event.actor == Self.actor, event.viewed == viewed,
              case let .reply(id, request, assignment, opening, body) = event.action
        else { return false }
        return id == target.threadID && request == target.requestID && assignment == target
            .assignmentID &&
            opening == target.openingID && digest(Data(body.utf8)) == replyDigest
    }

    /// Keep the exact answer through an uncertain append. A retry must not
    /// generate a different body for the same operation ID.
    mutating func prepare(_ text: String) {
        preparedReply = text
        replyDigest = digest(Data(text.utf8))
    }

    mutating func finish(_ result: ImmediateAnswerState, reason: String? = nil) {
        state = result
        failure = reason
        if result == .answered || result == .cancelled {
            preparedReply = nil
        }
    }

    func status(in discussion: ReviewDiscussion) -> ImmediateAnswer {
        if delivered(in: discussion) {
            return target.status(.answered, "Answered in the thread.")
        }
        guard discussion.threads.contains(where: target.pending) else {
            return target.status(.cancelled, "The original assignment is no longer active.")
        }
        guard (try? approvedThread(discussion)) != nil else {
            return target.status(
                .needsPermission,
                "The approved conversation changed or cannot be verified. Check the thread before retrying.",
            )
        }
        switch state {
            case .queued: return target.status(.queued, "Queued on the Mac.")
            case .answering: return target.status(.answering, "Answering on the Mac.")
            case .failed: return target.status(
                    .failed,
                    failure ?? "The Codex answer failed. Retry or move it to the batch.",
                )
            case .answered, .cancelled, .needsPermission:
                return target.status(
                    .needsPermission,
                    "No verified answer. Review the question before authorizing a retry.",
                )
        }
    }
}

struct AnswerLedger: Codable, Equatable {
    var permissions: [String: AnswerPermission] = [:]
    var retries: [String: ImmediateRetry] = [:]

    func report(_ discussion: ReviewDiscussion, agent: ReviewAgent?) -> ImmediateAnswers {
        var jobs = permissions.mapValues { $0.status(in: discussion) }
        for thread in discussion.threads {
            for request in thread.pending
                where request.handler == .immediate && jobs[request.assignmentID] == nil
            {
                let target = AnswerTarget(
                    threadID: thread.id,
                    requestID: request.id,
                    assignmentID: request.assignmentID,
                    openingID: request.openingID,
                )
                jobs[request.assignmentID] = target.status(
                    .needsPermission,
                    "Saved without permission to run. Review this question before retrying.",
                )
            }
        }
        return ImmediateAnswers(
            available: agent != nil,
            jobs: jobs.values.sorted { $0.assignmentID < $1.assignmentID },
            agent: agent,
        )
    }

    func fingerprint(agent: ReviewAgent?) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let statuses = permissions.mapValues { [$0.replyID, $0.state.rawValue, $0.failure ?? ""] }
        return try digest(encoder.encode(agent) + encoder.encode(statuses))
    }
}
