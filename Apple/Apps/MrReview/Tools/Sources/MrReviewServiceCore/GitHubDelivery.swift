import Foundation
import MrReviewAPI

private struct Mutation: Decodable {
    struct Node: Decodable { let id: String }
    struct Review: Decodable {
        let id: String
        let state: String
        let viewerDidAuthor: Bool
        let pullRequest: Node
    }

    struct Comment: Decodable {
        let id: String
        let pullRequestReview: Node?
        let viewerDidAuthor: Bool
        let body: String
    }

    struct Thread: Decodable {
        struct Comments: Decodable { let nodes: [Comment] }
        let id: String
        let comments: Comments?
        let isResolved: Bool?
    }

    struct Payload: Decodable {
        let clientMutationId: String
        let pullRequestReview: Review?
        let thread: Thread?
        let comment: Comment?
    }

    let result: Payload
}

extension GitHubDiscussion {
    /// No arbitrary mutations, transport retries, approval events or implicit
    /// pending review selection. Every addition names the recorded review ID.
    func perform(_ write: CodeWrite) throws -> CodeAcknowledgement {
        guard writesEnabled else { throw Access.unsupported }
        // Admission checked cancellation before committing the intent. A second
        // check here could strand a write without ever contacting GitHub.
        let reviewFields = "pullRequestReview { id state viewerDidAuthor pullRequest { id } }"
        let commentFields = "id body viewerDidAuthor pullRequestReview { id }"
        func send(
            _ name: String,
            _ type: String,
            _ fields: String,
            _ correlation: String,
            _ values: [String: Any],
        ) throws -> Mutation.Payload {
            let query = """
            mutation Delivery($input:\(type)!) {
              result:\(name)(input:$input) { clientMutationId \(fields) }
            }
            """
            var input = values
            input["clientMutationId"] = correlation
            let response: Mutation = try request(
                query,
                variables: ["input": input],
                access: .delivery,
            )
            guard response.result.clientMutationId == correlation else { throw Access.stale }
            return response.result
        }
        switch write {
            case let .create(id, scope):
                let result = try send(
                    "addPullRequestReview",
                    "AddPullRequestReviewInput",
                    reviewFields,
                    id.uuidString,
                    ["pullRequestId": scope.pullNodeID, "commitOID": scope.head],
                )
                guard let review = result.pullRequestReview, review.viewerDidAuthor,
                      review.state == "PENDING",
                      review.pullRequest.id == scope.pullNodeID else { throw Access.stale }
                return .created(id, review.id)
            case let .add(id, reviewID, draft):
                var values: [String: Any] = [
                    "pullRequestReviewId": reviewID,
                    "body": draft.publicationBody,
                ]
                let correlation = "\(id.uuidString)/\(draft.version.uuidString)"
                let comment: Mutation.Comment?
                if let threadID = draft.threadID {
                    values["pullRequestReviewThreadId"] = threadID
                    let result = try send(
                        "addPullRequestReviewThreadReply",
                        "AddPullRequestReviewThreadReplyInput",
                        "comment { \(commentFields) }",
                        correlation,
                        values,
                    )
                    comment = result.comment
                } else {
                    values["path"] = draft.anchor.path
                    if let side = draft.anchor.side, let lines = draft.anchor.lines {
                        let name = side == .old ? "LEFT" : "RIGHT"
                        values["subjectType"] = "LINE"
                        values["side"] = name
                        values["line"] = lines.upperBound
                        if lines.lowerBound != lines.upperBound {
                            values["startLine"] = lines.lowerBound
                            values["startSide"] = name
                        }
                    } else {
                        guard draft.anchor.side == nil,
                              draft.anchor.lines == nil else { throw Access.invalid }
                        values["subjectType"] = "FILE"
                    }
                    let result = try send(
                        "addPullRequestReviewThread",
                        "AddPullRequestReviewThreadInput",
                        "thread { id comments(first:1) { nodes { \(commentFields) } } }",
                        correlation,
                        values,
                    )
                    comment = result.thread?.comments?.nodes.first
                }
                guard let comment, comment.viewerDidAuthor,
                      comment.pullRequestReview?.id == reviewID,
                      comment.body.utf8.elementsEqual(draft.publicationBody.utf8)
                else { throw Access.stale }
                return .added(id, reviewID, draft.version, comment.id)
            case let .submit(id, reviewID):
                let result = try send(
                    "submitPullRequestReview",
                    "SubmitPullRequestReviewInput",
                    reviewFields,
                    id.uuidString,
                    ["pullRequestReviewId": reviewID, "event": "COMMENT"],
                )
                guard let review = result.pullRequestReview, review.viewerDidAuthor,
                      review.id == reviewID,
                      review.state == "COMMENTED" else { throw Access.stale }
                return .submitted(id, reviewID)
            case let .resolve(id, threadID, resolve):
                let result = try send(
                    resolve ? "resolveReviewThread" : "unresolveReviewThread",
                    resolve ? "ResolveReviewThreadInput" :
                        "UnresolveReviewThreadInput",
                    "thread { id isResolved }",
                    id.uuidString,
                    ["threadId": threadID],
                )
                guard result.thread?.id == threadID,
                      result.thread?.isResolved == resolve else { throw Access.stale }
                return .resolved(id)
        }
    }
}
