import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

/// The default world permits one kind of discussion read and no writes.
/// Once a scenario supplies a script, even reads must consume the next step.
final class WorldGitHub: Sendable {
    enum Step: Sendable {
        case compare
        case files
        case read
        case partial(Proof)
        case missingReview
        case node(exists: Bool)
        case access(AccessResult)
        case pause(Gate)
        case accept(Write)
        case loseReply(Write)
    }

    enum AccessResult: CaseIterable, Sendable {
        case denied
        case accountChanged
        case outage

        func response() throws -> Data {
            let viewer: String
            switch self {
                case .denied: viewer = "user"
                case .accountChanged: viewer = "other"
                case .outage: throw URLError(.timedOut)
            }
            return Data("""
            {"data":{"viewer":{"id":"\(viewer)","login":"owner"},"repository":null},
            "errors":[{"type":"NOT_FOUND","path":["repository"]}]}
            """.utf8)
        }
    }

    enum Proof: Sendable {
        case first
        case second
        case lookalike
    }

    enum Write: Equatable, Sendable {
        case create(UUID)
        case add(UUID, CodeDraft, commentID: String)
        case submit(UUID)
        case thread(UUID, resolve: Bool)

        var operation: WorldRecording.Operation {
            switch self {
                case .create: .createReview
                case .add: .addComment
                case .submit: .submitReview
                case let .thread(_, resolve): resolve ? .resolveThread : .reopenThread
            }
        }
    }

    enum Failure: Error, Equatable {
        case unexpectedRead
        case unexpectedWrite
        case wrongTarget
        case gateTimedOut
        case unconsumedSteps
    }

    /// Only the synchronous provider worker waits on the semaphore. The driver
    /// gets a signal once feedback is captured, before the final cancellation check.
    final class Gate: Sendable {
        let started = AsyncStream.makeStream(of: Void.self)
        let release = DispatchSemaphore(value: 0)

        func pause() throws {
            started.continuation.yield()
            guard release.wait(timeout: .now() + .seconds(15)) == .success else {
                throw Failure.gateTimedOut
            }
        }
    }

    fileprivate struct State {
        var steps: ArraySlice<Step>?
        var attempts = 0
        var accepted = [Write]()
        var failure: Failure?

        mutating func next(_ missing: Failure = .unexpectedRead) throws -> Step {
            guard steps != nil else { return .read }
            guard let step = steps?.popFirst() else { throw missing }
            return step
        }
    }

    private let state = Mutex(State())
    private let trace: WorldRecording

    init(trace: WorldRecording) {
        self.trace = trace
    }

    var attempts: Int {
        state.withLock { $0.attempts }
    }

    var accepted: [Write] {
        state.withLock { $0.accepted }
    }

    func expect(_ steps: [Step]) throws {
        try state.withLock { state in
            guard state.steps?.isEmpty != false else { throw Failure.unconsumedSteps }
            state.steps = steps[...]
        }
    }

    func verify() {
        let result = state.withLock { $0 }
        #expect(result.failure == nil)
        #expect(result.steps?.isEmpty != false)
        #expect(result.attempts == result.accepted.count)
    }

    /// A service can legitimately handle an upstream failure. Keep fixture
    /// violations visible to the test even if the client sees only a warning.
    private func checked(_ body: () throws -> Data) throws -> Data {
        do { return try body() }
        catch let failure as Failure {
            state.withLock { $0.failure = $0.failure ?? failure }
            throw failure
        }
    }

    func rest(_ arguments: [String], revision: WorldRepository.Revision) throws -> Data {
        trace.event(.github, .read)
        return try checked {
            let prefix = ["gh", "api", "--hostname", "github.com", "--method", "GET"]
            let path = "repos/\(Fixture.repository)/"
            switch try state.withLock({ try $0.next() }) {
                case .compare:
                    let route = path + "compare/\(revision.base)...\(revision.head)?per_page=1"
                    guard arguments == prefix + [route] else { throw Failure.wrongTarget }
                    return Data(#"{"merge_base_commit":{"sha":"\#(revision.base)"}}"#.utf8)
                case .files:
                    let route = path + "pulls/2/files?per_page=100&page=1"
                    guard arguments == prefix + [route] else { throw Failure.wrongTarget }
                    return Data(
                        #"[{"filename":"Example.md","additions":1,"deletions":1,"patch":"@@ -1 +1 @@\n-Base\n+Initial"}]"#
                            .utf8,
                    )
                case .read, .pause, .partial, .access, .missingReview, .node, .accept, .loseReply:
                    throw Failure.unexpectedRead
            }
        }
    }

    func graph(
        _ request: Data,
        revision lookup: (Int) throws -> WorldRepository.Revision,
    ) throws -> Data {
        try checked {
            guard let object = try JSONSerialization.jsonObject(with: request) as? [String: Any],
                  let query = object["query"] as? String,
                  let variables = object["variables"] as? [String: Any]
            else { throw Failure.wrongTarget }
            if query.hasPrefix("mutation") {
                return try perform(query, variables: variables, revision: lookup(Fixture.id.number))
            }
            trace.event(.github, .read)
            let (step, snapshot) = try state.withLock { state in try (state.next(), state) }
            if case let .node(exists) = step {
                guard query.hasPrefix("query MissingReview("), variables.count == 1,
                      variables["id"] as? String == "review" else { throw Failure.wrongTarget }
                let node = exists ? #"{"id":"review"}"# : "null"
                return Data(#"{"data":{"viewer":{"id":"user"},"node":\#(node)}}"#.utf8)
            }
            guard query.hasPrefix("query Discussion("), query.contains("reviewThreads("),
                  variables.count == 3, let number = variables["number"] as? Int,
                  let owner = variables["owner"] as? String,
                  let name = variables["name"] as? String,
                  Fixture.repository == "\(owner)/\(name)" else { throw Failure.wrongTarget }
            let revision = try lookup(number)
            switch step {
                case .missingReview: return try State().feedback(revision, proof: nil)
                case let .access(result): return try result.response()
                case .read: return try snapshot.feedback(revision, proof: nil)
                case let .partial(proof): return try snapshot.feedback(revision, proof: proof)
                case let .pause(gate):
                    let bytes = try snapshot.feedback(revision, proof: nil)
                    try gate.pause()
                    return bytes
                case .compare, .files, .node, .accept, .loseReply:
                    throw Failure.unexpectedRead
            }
        }
    }

    private func perform(
        _ query: String,
        variables: [String: Any],
        revision: WorldRepository.Revision,
    ) throws -> Data {
        let (bytes, dropped) = try state.withLock { state in
            state.attempts += 1
            let write: Write
            let drop: Bool
            switch try state.next(.unexpectedWrite) {
                case let .accept(value): write = value; drop = false
                case let .loseReply(value): write = value; drop = true
                case .compare, .files, .read, .partial, .missingReview, .node, .access, .pause:
                    throw Failure.unexpectedWrite
            }
            let alias: WorldRecording.Alias
            switch write {
                case let .add(_, draft, _):
                    let number = state.accepted.count(where: { $0.operation == .addComment }) + 1
                    alias = trace.label(
                        "code-" + draft.version.uuidString,
                        draft: number,
                        version: number,
                    )
                case let .submit(id), let .create(id), let .thread(id, _):
                    alias = trace.label(id.uuidString)
            }
            trace.event(.github, .attempt, operation: write.operation, alias: alias)
            let response = try write.reply(to: query, variables: variables, head: revision.head)
            state.accepted.append(write)
            trace.event(.github, .write, operation: write.operation, alias: alias)
            if drop {
                trace.event(.github, .dropped, operation: write.operation, alias: alias)
            }
            return (response, drop)
        }
        if dropped {
            throw URLError(.networkConnectionLost)
        }
        return bytes
    }
}

extension WorldGitHub.Write {
    /// Validate what the adapter actually sent, including omitted fields and the
    /// operation/version correlation. Never infer an effect from the request alone.
    fileprivate func reply(
        to query: String,
        variables: [String: Any],
        head: String,
    ) throws -> Data {
        let name: String
        let correlation: String
        var input: [String: Any]
        var payload: [String: Any]
        func review(_ state: String) -> [String: Any] {
            ["id": "review", "viewerDidAuthor": true, "state": state, "pullRequest": ["id": "node"]]
        }
        switch self {
            case let .create(operation):
                name = "addPullRequestReview"
                correlation = operation.uuidString
                input = ["pullRequestId": "node", "commitOID": head]
                payload = ["pullRequestReview": review("PENDING")]
            case let .add(operation, draft, commentID):
                correlation = "\(operation.uuidString)/\(draft.version.uuidString)"
                input = ["pullRequestReviewId": "review", "body": draft.publicationBody]
                let comment: [String: Any] = [
                    "id": commentID,
                    "body": draft.publicationBody,
                    "viewerDidAuthor": true,
                    "pullRequestReview": ["id": "review"],
                ]
                if let threadID = draft.threadID {
                    name = "addPullRequestReviewThreadReply"
                    input["pullRequestReviewThreadId"] = threadID
                    payload = ["comment": comment]
                } else {
                    name = "addPullRequestReviewThread"
                    input["path"] = "Example.md"
                    input["subjectType"] = "LINE"
                    input["side"] = "RIGHT"
                    input["line"] = 1
                    payload = ["thread": [
                        "id": "thread-\(commentID)",
                        "comments": ["nodes": [comment]],
                    ]]
                }
            case let .submit(operation):
                name = "submitPullRequestReview"
                correlation = operation.uuidString
                input = ["pullRequestReviewId": "review", "event": "COMMENT"]
                payload = ["pullRequestReview": review("COMMENTED")]
            case let .thread(operation, resolve):
                name = resolve ? "resolveReviewThread" : "unresolveReviewThread"
                correlation = operation.uuidString
                input = ["threadId": "topic"]
                payload = ["thread": ["id": "topic", "isResolved": resolve]]
        }
        input["clientMutationId"] = correlation
        let expected = try JSONSerialization.data(
            withJSONObject: ["input": input],
            options: .sortedKeys,
        )
        guard query.components(separatedBy: "(input:$input)").count == 2,
              query.contains("result:\(name)(input:$input)"),
              try JSONSerialization
                  .data(withJSONObject: variables, options: .sortedKeys) == expected
        else { throw WorldGitHub.Failure.wrongTarget }
        payload["clientMutationId"] = correlation
        return try JSONSerialization.data(withJSONObject: ["data": ["result": payload]])
    }
}

extension WorldGitHub.State {
    /// Only accepted writes change the remote review. A later read can show
    /// edited comments or an unrelated comment with exactly the selected text.
    fileprivate func feedback(
        _ revision: WorldRepository.Revision,
        proof: WorldGitHub.Proof?,
    ) throws -> Data {
        typealias Object = [String: Any]
        func page(_ values: [Object]) -> Object {
            ["totalCount": values.count, "nodes": values, "pageInfo": ["hasNextPage": false]]
        }
        let pull = PullID(repository: Fixture.repository, number: revision.number)
        func message(_ id: String, body: String) -> Object {
            [
                "id": id,
                "url": "\(pull.url.absoluteString)#discussion_r\(id)",
                "body": body,
                "viewerDidAuthor": true,
                "updatedAt": "2026-12-06T00:00:00Z",
                "originalCommit": ["oid": revision.head],
            ]
        }
        func thread(_ id: String, _ comments: [Object], resolved: Bool) -> Object {
            [
                "id": id,
                "path": "Example.md",
                "subjectType": "LINE",
                "diffSide": "RIGHT",
                "line": 1,
                "originalLine": 1,
                "isResolved": resolved,
                "isOutdated": false,
                "viewerCanReply": true,
                "viewerCanResolve": !resolved,
                "viewerCanUnresolve": resolved,
                "comments": page(comments),
            ]
        }

        let submitted = accepted.contains { $0.operation == .submitReview }
        var reviews = [Object]()
        var threads = [Object]()
        var replies = [message("prior", body: "What about persistence?")]
        var comments = [Object]()
        var resolved = false
        for write in accepted {
            switch write {
                case .create, .submit: continue
                case let .thread(_, resolve): resolved = resolve
                case let .add(_, draft, commentID):
                    var id = commentID
                    var body = draft.publicationBody
                    switch proof {
                        case .first:
                            if id != "41" {
                                body = "Edited B"
                            }
                        case .second, .lookalike:
                            if id == "41" {
                                body = "Edited A"
                            }
                            if id == "42", proof == .lookalike {
                                id = "99"
                            }
                        case nil: break
                    }
                    var value = message(id, body: body)
                    value["state"] = submitted ? "SUBMITTED" : "PENDING"
                    value["pullRequestReview"] = ["id": "review"]
                    if draft.threadID != nil {
                        value["replyTo"] = ["id": "prior"]
                        replies.append(value)
                    } else {
                        threads.append(thread("thread-\(id)", [value], resolved: false))
                    }
                    comments.append(value)
            }
        }
        if revision.number == Fixture.id.number, let shape = revision.shape {
            for (index, conversation) in shape.threads.enumerated() {
                let root = "topic-\(index)"
                let messages = conversation.messages.enumerated().map { offset, body in
                    var value = message("\(root)-\(offset)", body: body)
                    value["viewerDidAuthor"] = false
                    value["state"] = "SUBMITTED"
                    if offset > 0 {
                        value["replyTo"] = ["id": "\(root)-0"]
                    }
                    return value
                }
                var item = thread(root, messages, resolved: false)
                item["path"] = WorldReviewShape.path(index)
                item["isOutdated"] = conversation.outdated
                threads.append(item)
            }
        } else if steps != nil {
            threads.append(thread("topic", replies, resolved: resolved))
        }
        if accepted.contains(where: { $0.operation == .createReview }) {
            var summary = message("review", body: "")
            summary["state"] = submitted ? "COMMENTED" : "PENDING"
            summary["commit"] = ["oid": revision.head]
            summary["comments"] = page(comments)
            reviews.append(summary)
        }
        let fields: Object = [
            "id": "node",
            "changedFiles": revision.number == Fixture.id.number ? revision.shape?.lines
                .count ?? 1 : 1,
            "comments": page([]),
            "reviews": page(reviews),
            "reviewThreads": page(threads),
        ]
        let json = try JSONSerialization.data(withJSONObject: fields)
        let extra = "," + String(decoding: json.dropFirst().dropLast(), as: UTF8.self)
        return Fixture.response(",\"pullRequest\":" + revision.pull(extra: extra))
    }
}
