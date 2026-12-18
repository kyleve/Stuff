import Foundation
import MrReviewAPI

/// This is the only remote surface used for code discussion. Call it away
/// from the library actor, rechecking device authority when each wait returns.
struct GitHubDiscussion: Sendable {
    let graph: @Sendable (Data) throws -> Data
    let rest: @Sendable ([String]) throws -> Data
    let writesEnabled: Bool

    init(
        graph: @escaping @Sendable (Data) throws -> Data = ReviewProcess.discussion,
        rest: @escaping @Sendable ([String]) throws -> Data = ReviewProcess.pullRequest,
        writesEnabled: Bool = false,
    ) {
        self.graph = graph
        self.rest = rest
        self.writesEnabled = writesEnabled
    }

    private struct Envelope<Value: Decodable>: Decodable {
        struct ErrorEntry: Decodable {}
        let errors: [ErrorEntry]?
        let data: Value?
    }

    func request<Value: Decodable>(
        _ query: String,
        variables: [String: Any],
        access: GitHubPulls.Request,
    ) throws -> Value {
        let bytes = try graph(JSONSerialization.data(withJSONObject: [
            "query": query,
            "variables": variables,
        ]))
        do {
            let result = try JSONDecoder().decode(Envelope<Value>.self, from: bytes)
            guard result.errors?.isEmpty != false,
                  let data = result.data else { throw Access.unavailable }
            return data
        } catch {
            // A partial response can prove an account change or denial even
            // when a missing field prevents decoding the rest of the page.
            try GitHubPulls.checkAccess(bytes, for: access)
            throw error
        }
    }

    /// Read replies both by thread (where the reviewer sees them) and by
    /// review (the exact membership GitHub will publish as one operation).
    func read(_ source: EnabledRepository, number: Int) throws -> CodeFeedback {
        var reader = try DiscussionReader(client: self, source: source, number: number)
        return try reader.read()
    }
}

private struct Page<Node: Decodable & Identifiable>: Decodable where Node.ID == String {
    struct Info: Decodable {
        let hasNextPage: Bool
        let endCursor: String?
    }

    let nodes: [Node]
    let totalCount: Int
    let pageInfo: Info

    func all(_ next: (String) throws -> Self) throws -> [Node] {
        var result = [Node]()
        var seen = Set<String>()
        var cursors = Set<String>()
        var page = self
        while true {
            guard page.totalCount == totalCount, totalCount <= 20000 else { throw Access.stale }
            for item in page.nodes {
                guard !item.id.isEmpty, seen.insert(item.id).inserted else { throw Access.stale }
                result.append(item)
            }
            if !page.pageInfo.hasNextPage {
                break
            }
            guard !page.nodes.isEmpty, result.count < totalCount,
                  let cursor = page.pageInfo.endCursor,
                  !cursor.isEmpty, cursors.insert(cursor).inserted else { throw Access.stale }
            page = try next(cursor)
        }
        guard result.count == totalCount else { throw Access.stale }
        return result
    }
}

private struct NodeID: Decodable { let id: String }
private struct Commit: Decodable { let oid: String }

private struct Message: Decodable, Identifiable {
    struct Author: Decodable { let login: String }
    let id: String
    let author: Author?
    let body: String
    let url: URL
    let viewerDidAuthor: Bool
    let updatedAt: String
    let state: String?
    let pullRequestReview: NodeID?
    let replyTo: NodeID?
    let originalCommit: Commit?
    let diffHunk: String?
    let commit: Commit?
    let comments: Page<Message>?

    func value(_ id: PullID) throws -> CodeMessage {
        guard url.scheme == "https", url.host == "github.com", url.user == nil, url.password == nil,
              url.port == nil,
              url.path == id.url.path || url.path.hasPrefix(id.url.path + "/") ||
              url.path == "/\(id.repository)/issues/\(id.number)" else { throw Access.invalid }
        return CodeMessage(
            id: self.id,
            author: author?.login,
            mine: viewerDidAuthor,
            body: body,
            url: url,
            updated: updatedAt,
            reviewID: pullRequestReview?.id,
            replyTo: replyTo?.id,
            state: state,
        )
    }
}

private struct Thread: Decodable, Identifiable {
    let id: String
    let path: String
    let subjectType: String
    let diffSide: String
    let startDiffSide: String?
    let line: Int?
    let startLine: Int?
    let originalLine: Int?
    let originalStartLine: Int?
    let isResolved: Bool
    let isOutdated: Bool
    let viewerCanReply: Bool
    let viewerCanResolve: Bool
    let viewerCanUnresolve: Bool
    let comments: Page<Message>

    func value(_ id: PullID, messages: [Message]) throws -> CodeThread {
        func side(_ value: String) throws -> PullSide {
            switch value {
                case "LEFT": .old
                case "RIGHT": .new
                default: throw Access.invalid
            }
        }
        func lines(_ start: Int?, _ end: Int?) throws -> ClosedRange<Int>? {
            guard let end else { return nil }
            let first = start ?? end
            guard first > 0, end >= first else { throw Access.invalid }
            return first ... end
        }
        guard let first = messages.first,
              subjectType == "FILE" || subjectType == "LINE" else { throw Access.unavailable }
        let file = subjectType == "FILE"
        return try CodeThread(
            id: self.id,
            path: path,
            side: file ? nil : side(diffSide),
            startSide: file ? nil : startDiffSide.map(side),
            lines: file ? nil : lines(startLine, line),
            originalLines: file ? nil : lines(originalStartLine, originalLine),
            originalCommit: first.originalCommit?.oid,
            quote: first.diffHunk ?? "",
            resolved: isResolved,
            outdated: isOutdated,
            canReply: viewerCanReply,
            canResolve: viewerCanResolve,
            canReopen: viewerCanUnresolve,
            messages: messages.map { try $0.value(id) },
        )
    }
}

private struct Response: Decodable {
    struct Viewer: Decodable { let id: String; let login: String }
    struct Repository: Decodable {
        let id: String
        let nameWithOwner: String
        let pullRequest: Pull
    }

    struct Pull: Decodable {
        let id: String
        let number: Int
        let state: String
        let baseRefName: String
        let baseRefOid: String
        let headRefOid: String
        let changedFiles: Int
        let comments: Page<Message>?
        let reviews: Page<Message>?
        let reviewThreads: Page<Thread>?
    }

    struct Nested: Decodable {
        let id: String
        let pullRequest: NodeID
        let comments: Page<Message>
    }

    let viewer: Viewer
    let repository: Repository?
    let node: Nested?
}

private struct DiscussionReader {
    static let page = "totalCount pageInfo { hasNextPage endCursor }"
    static let fields = "id author { login } body url updatedAt viewerDidAuthor"
    static let comment = "\(fields) state pullRequestReview { id } replyTo { id } originalCommit { oid } diffHunk"
    static let comments = "comments(first:25){ \(page) nodes { \(comment) } }"
    static let review = "\(fields) state commit { oid } \(comments)"
    static let thread = """
    id path subjectType diffSide startDiffSide line startLine originalLine originalStartLine
    isResolved isOutdated viewerCanReply viewerCanResolve viewerCanUnresolve \(comments)
    """

    let client: GitHubDiscussion
    let source: EnabledRepository
    let id: PullID
    let names: [String]
    var scope: CodeScope?

    init(client: GitHubDiscussion, source: EnabledRepository, number: Int) throws {
        guard PullID.validRepository(source.source.name), number > 0 else { throw Access.invalid }
        self.client = client
        self.source = source
        id = PullID(repository: source.source.name, number: number)
        names = source.source.name.components(separatedBy: "/")
    }

    mutating func fetch(
        _ fields: String,
        after: String? = nil,
        parent: String? = nil,
        thread: Bool = false,
    ) throws -> Response {
        var declarations = "$owner:String!,$name:String!,$number:Int!"
        var variables: [String: Any] = ["owner": names[0], "name": names[1], "number": id.number]
        if let after {
            declarations += ",$after:String!"
            variables["after"] = after
        }
        var nested = ""
        if let parent {
            declarations += ",$parent:ID!"
            variables["parent"] = parent
            let type = thread ? "PullRequestReviewThread" : "PullRequestReview"
            nested = """
            node(id:$parent) { ... on \(type) { id pullRequest { id }
              comments(first:100,after:$after) { \(Self.page) nodes { \(Self.comment) } }
            } }
            """
        }
        let query = """
        query Discussion(\(declarations)) {
          viewer { id login }
          repository(owner:$owner,name:$name) {
            id nameWithOwner
            pullRequest(number:$number) { id number state baseRefName baseRefOid headRefOid changedFiles \(fields) }
          }
          \(nested)
        }
        """
        let response: Response = try client.request(
            query,
            variables: variables,
            access: .read(source),
        )
        guard response.viewer.id == source.viewerID,
              response.viewer.login == source.source.account
        else {
            throw GitHubPulls.AccountChanged()
        }
        guard let repo = response.repository, repo.id == source.source.id,
              repo.nameWithOwner == id.repository else { throw Access.denied }
        let pull = repo.pullRequest
        guard pull.number == id.number,!pull.id.isEmpty else { throw Access.stale }
        let observed = CodeScope(
            repository: source.source,
            viewerID: source.viewerID,
            id: id,
            pullNodeID: pull.id,
            baseRef: pull.baseRefName,
            base: pull.baseRefOid,
            head: pull.headRefOid,
            state: pull.state,
            changedFiles: pull.changedFiles,
        )
        if let scope, scope != observed {
            throw Access.stale
        }
        scope = observed
        return response
    }

    mutating func replies(_ page: Page<Message>, parent: String, thread: Bool) throws -> [Message] {
        try page.all { cursor in
            let response = try fetch("", after: cursor, parent: parent, thread: thread)
            guard let node = response.node, node.id == parent,
                  node.pullRequest.id == scope?.pullNodeID else { throw Access.stale }
            return node.comments
        }
    }

    mutating func read() throws -> CodeFeedback {
        let initial = try fetch("""
        comments(first:50) { \(Self.page) nodes { \(Self.fields) } }
        reviews(first:25) { \(Self.page) nodes { \(Self.review) } }
        reviewThreads(first:25) { \(Self.page) nodes { \(Self.thread) } }
        """)
        guard let scope, let pull = initial.repository?.pullRequest,
              let comments = pull.comments, let reviews = pull.reviews,
              let threads = pull.reviewThreads else { throw Access.unavailable }
        let conversation = try comments.all { cursor in
            let result = try fetch(
                "comments(first:100,after:$after) { \(Self.page) nodes { \(Self.fields) } }",
                after: cursor,
            )
            guard let page = result.repository?.pullRequest.comments
            else { throw Access.unavailable }
            return page
        }
        let summaries = try reviews.all { cursor in
            let result = try fetch(
                "reviews(first:25,after:$after) { \(Self.page) nodes { \(Self.review) } }",
                after: cursor,
            )
            guard let page = result.repository?.pullRequest.reviews
            else { throw Access.unavailable }
            return page
        }
        let roots = try threads.all { cursor in
            let result = try fetch(
                "reviewThreads(first:25,after:$after) { \(Self.page) nodes { \(Self.thread) } }",
                after: cursor,
            )
            guard let page = result.repository?.pullRequest.reviewThreads
            else { throw Access.unavailable }
            return page
        }
        var reviewsWithComments = [CodeReview]()
        for summary in summaries {
            guard let page = summary.comments,
                  summary.state != nil else { throw Access.unavailable }
            let messages = try replies(page, parent: summary.id, thread: false)
                .map { try $0.value(id) }
            guard messages.allSatisfy({ $0.reviewID == summary.id }) else { throw Access.stale }
            try reviewsWithComments.append(CodeReview(
                summary: summary.value(id),
                commit: summary.commit?.oid,
                messages: messages,
            ))
        }
        var threadsWithReplies = [CodeThread]()
        for root in roots {
            let messages = try replies(root.comments, parent: root.id, thread: true)
            try threadsWithReplies.append(root.value(id, messages: messages))
        }
        return try CodeFeedback(
            scope: scope,
            threads: threadsWithReplies,
            reviews: reviewsWithComments,
            conversation: conversation.map { try $0.value(id) },
            refreshed: Date(),
        )
    }
}
