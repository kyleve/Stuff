import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

private let base = String(repeating: "a", count: 40)
private let head = String(repeating: "b", count: 40)
private let source = EnabledRepository(
    source: .init(id: "repository", name: "Example/Reader", account: "owner", registration: UUID()),
    viewerID: "viewer",
)
private let pull = PullID(repository: source.source.name, number: 17)
private let url = pull.url
private func scope(baseRef: String = "main", viewer: String = "viewer") -> CodeScope {
    CodeScope(
        repository: source.source,
        viewerID: viewer,
        id: pull,
        pullNodeID: "pull",
        baseRef: baseRef,
        base: base,
        head: head,
        state: "OPEN",
        changedFiles: 1,
    )
}

private func draft(
    side: PullSide? = .old,
    lines: ClosedRange<Int>? = 2 ... 2,
    quote: String = "old",
    reply: String? = nil,
    agent: Bool = false,
    body: String = "A private draft",
) -> CodeDraft {
    let target = PullRead(
        id: pull,
        registration: source.source.registration,
        comparison: "pin",
        fileID: "file",
    )
    let anchor = CodeAnchor(
        target: target,
        commit: side == .old ? base : head,
        path: "A.md",
        side: side,
        lines: lines,
        quote: quote,
    )
    return CodeDraft(
        id: UUID(),
        version: UUID(),
        parent: nil,
        anchor: anchor,
        threadID: reply,
        body: body,
        includesAgentText: agent,
    )
}

private let review = PullReview(
    repository: source.source,
    metadata: .init(
        summary: .init(
            id: pull,
            title: "Title",
            baseRef: "main",
            headRef: "branch",
            base: base,
            head: head,
            draft: true,
            state: "OPEN",
        ),
        body: nil,
        stack: [],
        issue: nil,
    ),
    diff: .init(id: "pin", base: base, mergeBase: base, head: head, files: [
        .init(
            id: "file",
            status: "M",
            old: .init(path: "A.md", mode: "100644", oid: "old"),
            new: .init(path: "A.md", mode: "100644", oid: "new"),
            additions: 2,
            deletions: 1,
        ),
    ]),
    focus: [],
    plans: [],
)

private func message(
    _ id: String,
    _ body: String,
    state: String,
    reply: String? = nil,
) -> CodeMessage {
    CodeMessage(
        id: id,
        author: "owner",
        mine: true,
        body: body,
        url: url,
        updated: "now",
        reviewID: "review",
        replyTo: reply,
        state: state,
    )
}

private func thread(
    _ messages: [CodeMessage],
    resolved: Bool = false,
    permission: Bool = true,
    id: String = "thread",
) -> CodeThread {
    CodeThread(
        id: id,
        path: "A.md",
        side: .old,
        startSide: nil,
        lines: 2 ... 2,
        originalLines: 2 ... 2,
        originalCommit: head,
        quote: "old",
        resolved: resolved,
        outdated: false,
        canReply: permission,
        canResolve: permission,
        canReopen: permission,
        messages: messages,
    )
}

private func feedback(
    _ state: String? = nil,
    body: String = "",
    messages: [CodeMessage] = [],
    threads: [CodeThread] = [],
    scope: CodeScope = scope(),
) -> CodeFeedback {
    let reviews = state.map { [CodeReview(
        summary: message("review", body, state: $0),
        commit: head,
        messages: messages,
    )] } ?? []
    return CodeFeedback(
        scope: scope,
        threads: threads,
        reviews: reviews,
        conversation: [],
        refreshed: .now,
    )
}

private func rest(_ args: [String]) throws -> Data {
    guard args.prefix(6) == ["gh", "api", "--hostname", "github.com", "--method", "GET"]
    else { throw Access.invalid }
    switch args.last {
        case "repos/Example/Reader/compare/\(base)...\(head)?per_page=1":
            return Data("{\"merge_base_commit\":{\"sha\":\"\(base)\"}}".utf8)
        case "repos/Example/Reader/pulls/17/files?per_page=100&page=1":
            return Data(
                #"[{"filename":"A.md","additions":2,"deletions":1,"patch":"@@ -1,2 +1,3 @@\n context\n-old\n+new\n+second"}]"#
                    .utf8,
            )
        default: throw Access.invalid
    }
}

/// A fresh test driver can read the persisted journal and mutation count after
/// an interrupted operation. The fixture never supplies an external transport.
private final class Ledger: Sendable {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    var client: GitHubDiscussion {
        .init(graph: perform, rest: rest, writesEnabled: true)
    }

    init() throws {
        try Installation.secureDirectory(root)
    }

    deinit {
        do { try FileManager.default.removeItem(at: root) }
        catch { Issue.record(error) }
    }

    func save(_ journal: CodeSubmission) throws {
        try JSONEncoder().encode(journal).write(
            to: root.appending(path: "journal"),
            options: .atomic,
        )
    }

    func restart() throws -> CodeSubmission {
        try JSONDecoder().decode(
            CodeSubmission.self,
            from: Data(contentsOf: root.appending(path: "journal")),
        )
    }

    func calls() throws -> [[String: Any]] {
        try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent != "journal" }
            .map {
                try #require(JSONSerialization
                    .jsonObject(with: Data(contentsOf: $0)) as? [String: Any])
            }
    }

    func perform(_ data: Data) throws -> Data {
        try data.write(to: root.appending(path: UUID().uuidString), options: .atomic)
        let request = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let query = try #require(request["query"] as? String)
        let variables = try #require(request["variables"] as? [String: Any])
        let input = try #require(variables["input"] as? [String: Any])
        var result: [String: Any] =
            try ["clientMutationId": #require(input["clientMutationId"] as? String)]
        let comment: [String: Any] = [
            "id": "comment",
            "viewerDidAuthor": true,
            "body": input["body"] as? String ?? "",
            "pullRequestReview": ["id": "review"],
        ]
        if query.contains("result:addPullRequestReview(") {
            #expect(input["event"] == nil)
            #expect(input["commitOID"] as? String == head)
            result["pullRequestReview"] = [
                "id": "review",
                "viewerDidAuthor": true,
                "state": "PENDING",
                "pullRequest": ["id": "pull"],
            ]
        } else if query.contains("result:addPullRequestReviewThread(") {
            #expect(input["pullRequestReviewId"] as? String == "review")
            #expect(!query.contains("private draft"))
            result["thread"] = ["id": "thread", "comments": ["nodes": [comment]]]
        } else if query.contains("result:addPullRequestReviewThreadReply(") {
            #expect(input["pullRequestReviewId"] as? String == "review")
            #expect(input["pullRequestReviewThreadId"] as? String == "thread")
            result["comment"] = comment
        } else if query.contains("result:submitPullRequestReview(") {
            #expect(input["pullRequestReviewId"] as? String == "review")
            #expect(input["event"] as? String == "COMMENT")
            result["pullRequestReview"] = [
                "id": "review",
                "viewerDidAuthor": true,
                "state": "COMMENTED",
                "pullRequest": ["id": "pull"],
            ]
        } else if query.contains("result:resolveReviewThread(") || query
            .contains("result:unresolveReviewThread(")
        {
            #expect(input["threadId"] as? String == "thread")
            result["thread"] = [
                "id": "thread",
                "isResolved": query.contains("result:resolveReviewThread("),
            ]
        } else {
            throw Access.invalid
        }
        return try JSONSerialization.data(withJSONObject: ["data": ["result": result]])
    }

    func begin(_ selected: CodeDraft) throws -> CodeSubmission {
        let preview = try client.preview(
            source: source,
            review: review,
            feedback: feedback(),
            drafts: [selected],
        )
        let journal = CodeSubmission(id: UUID(), preview: preview)
        try save(journal)
        return journal
    }

    func send(
        _ journal: inout CodeSubmission,
        _ feedback: CodeFeedback,
        loseResponse: Bool = false,
    ) throws {
        let prepared = try journal.prepare(feedback)
        let write = try #require(prepared)
        try save(journal)
        let response = try client.perform(write)
        if !loseResponse {
            try journal.accept(response)
            try save(journal)
        }
    }
}

@Test func gitHubDiscussionLostResponsesNeverCauseAnotherMutation() throws {
    enum Interrupted: CaseIterable {
        case create
        case add
        case submit
    }
    for phase in Interrupted.allCases {
        let ledger = try Ledger()
        let selected = draft(agent: true)
        var journal = try ledger.begin(selected)
        #expect(try ledger.calls().isEmpty)
        let pending = message("comment", selected.publicationBody, state: "PENDING")
        let submitted = message("comment", selected.publicationBody, state: "SUBMITTED")
        let full = feedback("PENDING", messages: [pending], threads: [thread([pending])])
        let done = feedback("COMMENTED", messages: [submitted], threads: [thread([submitted])])
        try ledger.send(&journal, feedback(), loseResponse: phase == .create)
        if phase != .create {
            try ledger.send(
                &journal,
                feedback("PENDING"),
                loseResponse: phase == .add,
            )
        }
        if phase == .submit {
            try ledger.send(&journal, full, loseResponse: true)
        }
        var restarted = try ledger.restart()
        #expect(restarted.holdsDrafts)
        #expect(try restarted.prepare(phase == .create ? feedback("PENDING") : full) == nil)
        #expect(restarted.stage == .uncertain)
        #expect(try restarted.prepare(done) == nil)
        if phase == .submit {
            #expect(restarted.stage == .submitted)
            #expect(restarted.receipts.first?.url == url)
            #expect(!restarted.holdsDrafts)
        } else {
            #expect(restarted.holdsDrafts)
            #expect(restarted.receipts.filter(\.published).isEmpty)
        }
        #expect(try ledger.calls().count == (phase == .create ? 1 : phase == .add ? 2 : 3))
    }
}

@Test func gitHubDiscussionStopsBeforeForeignPendingAndRetargeting() throws {
    let ledger = try Ledger()
    let selected = draft()
    #expect(throws: HostProblem.self) {
        try ledger.client.preview(
            source: source,
            review: review,
            feedback: feedback("PENDING"),
            drafts: [selected],
        )
    }
    for drift in [
        feedback("PENDING"),
        feedback(scope: scope(baseRef: "different")),
        feedback(scope: scope(viewer: "other")),
    ] {
        var journal = try ledger.begin(selected)
        #expect(try journal.prepare(drift) == nil)
        #expect(journal.stage == .blocked)
        #expect(try journal.prepare(feedback()) == nil)
    }
    #expect(try ledger.calls().isEmpty)
}

@Test func gitHubDiscussionExtraMemberOrChangedBodyStopsSubmitButRecordsActualPublication() throws {
    for extra in [true, false] {
        let ledger = try Ledger()
        let selected = draft()
        var journal = try ledger.begin(selected)
        try ledger.send(&journal, feedback())
        journal = try ledger.restart()
        try ledger.send(&journal, feedback("PENDING"))
        let original = message("comment", selected.body, state: "PENDING")
        let duplicate = message("different", selected.body, state: "PENDING")
        let pending = feedback(
            "PENDING",
            body: extra ? "" : "foreign",
            messages: extra ? [original, duplicate] : [original],
            threads: [thread([original])],
        )
        #expect(try journal.prepare(pending) == nil)
        #expect(journal.stage == .blocked)
        #expect(try ledger.calls().count == 2)
        let sent = message("comment", selected.body, state: "SUBMITTED")
        let actual = feedback(
            "COMMENTED",
            body: "changed externally",
            messages: [sent],
            threads: [thread([sent])],
        )
        journal.reconcile(actual)
        #expect(journal.stage == .submitted)
        #expect(journal.issue != nil)
        #expect(journal.receipts.first?.published == true)
    }
}

@Test func gitHubDiscussionUsesExactGitHubSideRangeAndText() throws {
    let ledger = try Ledger()
    let added = draft(side: .new, lines: 2 ... 3, quote: "new\nsecond")
    let file = draft(side: nil, lines: nil, quote: "")
    let selected = [draft(), added, file]
    let preview = try ledger.client.preview(
        source: source,
        review: review,
        feedback: feedback(),
        drafts: selected,
    )
    #expect(try preview.matchesExactly(preview))
    for wrong in [
        draft(quote: "new"),
        draft(side: .new, lines: 2 ... 4, quote: "new\nsecond"),
        draft(side: nil),
    ] {
        #expect(throws: (any Error).self) { try ledger.client.preview(
            source: source,
            review: review,
            feedback: feedback(),
            drafts: [wrong],
        ) }
    }
    for item in selected {
        _ = try ledger.client.perform(.add(UUID(), "review", item))
    }
    let inputs = try ledger.calls().map { request in
        let variables = try #require(request["variables"] as? [String: Any])
        return try #require(variables["input"] as? [String: Any])
    }
    #expect(inputs
        .contains {
            $0["side"] as? String == "LEFT" && $0["line"] as? Int == 2 && $0["startLine"] == nil
        })
    #expect(inputs
        .contains {
            $0["side"] as? String == "RIGHT" && $0["line"] as? Int == 3 && $0[
                "startLine",
            ] as? Int ==
                2
        })
    #expect(inputs.contains { $0["subjectType"] as? String == "FILE" && $0["line"] == nil })
    let disabled = GitHubDiscussion(graph: ledger.perform, rest: rest, writesEnabled: false)
    #expect(throws: Access.unsupported) { try disabled.perform(.create(UUID(), scope())) }
    #expect(try ledger.calls().count == 3)
}

@Test func gitHubDiscussionReplyAndThreadActionsRecheckTheWholeConversation() throws {
    let ledger = try Ledger()
    let root = message("first", "Question", state: "SUBMITTED")
    let reply = message("second", "New reply", state: "SUBMITTED", reply: "first")
    let initial = thread([root])
    let before = feedback(threads: [initial])
    let after = feedback(threads: [thread([root, reply])])
    let selected = draft(reply: "thread")
    let preview = try ledger.client.preview(
        source: source,
        review: review,
        feedback: before,
        drafts: [selected],
    )
    var journal = CodeSubmission(id: UUID(), preview: preview)
    #expect(try journal.prepare(after) == nil)
    var action = CodeThreadAction(id: UUID(), scope: scope(), thread: initial, resolve: true)
    #expect(throws: Access.stale) { try action.prepare(after) }
    #expect(throws: Access.stale) { try action.prepare(feedback(threads: [thread(
        [root],
        permission: false,
    )])) }
    let resolveWrite = try action.prepare(before)
    _ = try ledger.client.perform(#require(resolveWrite))
    #expect(try action.prepare(before) == nil)
    action.reconcile(after)
    #expect(action.stage == .changed)
    #expect(action.observed?.messages.count == 2)
    let resolved = thread([root], resolved: true)
    var reopen = CodeThreadAction(id: UUID(), scope: scope(), thread: resolved, resolve: false)
    let reopenWrite = try reopen.prepare(feedback(threads: [resolved]))
    _ = try ledger.client.perform(#require(reopenWrite))
    reopen.reconcile(before)
    #expect(reopen.stage == .observed)
    #expect(try ledger.calls().count == 2)
}

private enum PageCase: CaseIterable {
    case complete
    case partial
    case changedViewer
    case retargeted
    case missingReply
    case duplicate

    func graph(_ data: Data) throws -> Data {
        let input = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let query = try #require(input["query"] as? String)
        let vars = try #require(input["variables"] as? [String: Any])
        let cursor = vars["after"] as? String
        let parent = vars["parent"] as? String
        let later = cursor != nil
        let viewer = later && self == .changedViewer ? "other" : "viewer"
        var detail: [String: Any] = [
            "id": "pull",
            "number": 17,
            "state": "OPEN",
            "baseRefName": later && self == .retargeted ? "other" : "main",
            "baseRefOid": base,
            "headRefOid": head,
            "changedFiles": 1,
        ]
        func page(
            _ nodes: [[String: Any]],
            more: String? = nil,
            total: Int? = nil,
        ) -> [String: Any] {
            [
                "totalCount": total ?? nodes.count,
                "nodes": nodes,
                "pageInfo": ["hasNextPage": more != nil, "endCursor": more as Any],
            ]
        }
        func item(_ id: String) -> [String: Any] {
            [
                "id": id,
                "body": "Text",
                "url": url.absoluteString,
                "viewerDidAuthor": true,
                "updatedAt": "now",
                "author": ["login": "owner"],
            ]
        }
        func comment(_ id: String) -> [String: Any] {
            item(id).merging([
                "state": "SUBMITTED",
                "pullRequestReview": ["id": "review"],
                "originalCommit": ["oid": head],
                "diffHunk": "@@ ...",
            ]) { _, b in b }
        }
        var result: [String: Any] = ["viewer": ["id": viewer, "login": "owner"]]
        if let parent {
            let reply = comment(self == .duplicate ? "one" : "two")
            result["node"] = [
                "id": parent,
                "pullRequest": ["id": "pull"],
                "comments": page(self == .missingReply ? [] : [reply], total: 2),
            ]
        } else if cursor == "next" {
            detail["comments"] = page([item("last")], total: 2)
        } else {
            let comments = page([comment("one")], more: "replies", total: 2)
            var summary = item("review")
            summary["state"] = "COMMENTED"
            summary["comments"] = comments
            detail["comments"] = page([item("first")], more: "next", total: 2)
            detail["reviews"] = page([summary])
            detail["reviewThreads"] = page([[
                "id": "thread",
                "path": "A.md",
                "subjectType": "LINE",
                "diffSide": "LEFT",
                "originalLine": 2,
                "isResolved": true,
                "isOutdated": true,
                "viewerCanReply": true,
                "viewerCanResolve": false,
                "viewerCanUnresolve": true,
                "comments": comments,
            ]])
        }
        result["repository"] = [
            "id": "repository",
            "nameWithOwner": "Example/Reader",
            "pullRequest": detail,
        ]
        if query.contains("MissingReview") {
            result["node"] = NSNull()
            return try JSONSerialization.data(withJSONObject: [
                "data": result,
                "errors": [["type": "NOT_FOUND", "path": ["node"]]],
            ])
        }
        if self == .partial {
            return try JSONSerialization.data(withJSONObject: [
                "data": result,
                "errors": [["type": "PARTIAL"]],
            ])
        }
        return try JSONSerialization.data(withJSONObject: ["data": result])
    }
}

@Test func gitHubDiscussionReadsEveryConnectionOrFailsTheRefresh() throws {
    for scenario in PageCase.allCases {
        let client = GitHubDiscussion(graph: scenario.graph, rest: rest)
        if scenario == .complete {
            let value = try client.read(source, number: 17)
            #expect(value.conversation.map(\.id) == ["first", "last"])
            #expect(value.reviews.first?.messages.map(\.id) == ["one", "two"])
            let thread = try #require(value.threads.first)
            #expect(thread.resolved && thread.outdated)
            #expect(thread.originalLines == 2 ... 2 && thread.lines == nil)
            #expect(thread.messages.map(\.id) == ["one", "two"])
        } else {
            #expect(throws: (any Error).self) { try client.read(source, number: 17) }
        }
    }
}

@Test func gitHubDiscussionDiscardNeedsExplicitMissingNodeProof() throws {
    let ledger = try Ledger()
    var journal = try ledger.begin(draft())
    try ledger.send(&journal, feedback())
    let client = GitHubDiscussion(graph: PageCase.complete.graph, rest: rest)
    #expect(throws: Access.stale) { try client.confirmDiscard(journal, source: source) }
    journal.reviewID = "discarded"
    journal.reconcile(feedback())
    #expect(journal.holdsDrafts)
    #expect(journal.canConfirmDiscard)
    var uncertain = journal
    uncertain.outstanding = .submit
    #expect(!uncertain.canConfirmDiscard)
    #expect(throws: Access.stale) { try client.confirmDiscard(uncertain, source: source) }
    let released = try client.confirmDiscard(journal, source: source)
    #expect(released.stage == .discarded)
    #expect(!released.holdsDrafts)
    #expect(try ledger.calls().count == 1)
}

@Test func deliveryLaneSurvivesRegistrationRotation() {
    let replacement = PullRepository(
        id: source.source.id,
        name: source.source.name,
        account: source.source.account,
        registration: UUID(),
    )
    let restored = EnabledRepository(source: replacement, viewerID: source.viewerID)
    #expect(Library.deliveryLane(source, 17) == Library.deliveryLane(restored, 17))
    #expect(Library.deliveryLane(source, 17) != Library.deliveryLane(restored, 18))
    #expect(Library.codeKey(source.source, 17) != Library.codeKey(replacement, 17))
}

@Test(arguments: [("Example/READER", "owner"), ("Example/Reader", "renamed")])
func retiredDeliveryCannotDenyARenamedRegistration(name: String, account: String) async throws {
    let github = GitHubPulls { _ in
        let item = Fixture.pull(pull.number, repository: source.source.id)
        return Data("""
        {"data":{"viewer":{"login":"\(account)","id":"\(source.viewerID)"},"repository":{
        "id":"\(source.source.id)","nameWithOwner":"\(name)","pullRequest":\(item)}}}
        """.utf8)
    }
    let discussion = GitHubDiscussion(graph: { _ in
        Issue.record("A retired name cannot establish denial of the current registration.")
        return Data("""
        {"data":{"viewer":{"login":"\(account)","id":"\(source.viewerID)"},"repository":null}}
        """.utf8)
    })
    let host = try await CatalogFixture(github: github, discussionClient: discussion)
    defer { try? FileManager.default.removeItem(at: host.root) }
    let library = host.library
    let current = try await library.pullSources(token: host.token)
    let ledger = try Ledger()
    let selected = draft()
    var item = try ledger.begin(selected)
    try ledger.send(&item, feedback())
    var journal = CodeJournal()
    try journal.save(selected)
    journal.submissions = [item]
    let key = Library.codeKey(source.source, pull.number)
    try await library.saveCode(key, journal)

    let id = PullID(repository: name, number: pull.number)
    for discarded in [nil, item.id] {
        await #expect(throws: Access.stale) {
            try await library.perform(.catalog(.recover(id, discarded)))
        }
        #expect(try await library.pullSources(token: host.token) == current)
        #expect(await library.codeJournal(key) == journal)
    }
    await library.shutdown()
}

@Test func leavingAnOldRegistrationCannotBypassAnUncertainGitHubAction() throws {
    let ledger = try Ledger()
    let initial = thread([message("first", "Question", state: "SUBMITTED")])
    let preview = try ledger.client.preview(
        source: source,
        review: review,
        feedback: feedback(threads: [initial]),
        drafts: [draft(reply: "thread")],
    )
    var submission = CodeSubmission(id: UUID(), preview: preview)
    submission.stage = .uncertain
    submission.outstanding = .create
    var journal = CodeJournal()
    journal.submissions = [submission]
    func audit(_ journal: CodeJournal) throws -> String {
        try PreviousRelease(checkout: "fixture", drafts: [:], code: ["retired": journal]).report()
    }
    #expect(throws: HostProblem.self) { try audit(journal) }
    journal.submissions = []
    var action = CodeThreadAction(id: UUID(), scope: scope(), thread: initial, resolve: true)
    action.stage = .uncertain
    journal.actions = [action]
    #expect(throws: HostProblem.self) { try audit(journal) }
    action.stage = .observed
    journal.actions = [action]
    #expect(try audit(journal).contains("No unresolved GitHub actions"))
}

@Test func reviewResetPreservesTheOriginalGitHubDeliveryHold() throws {
    let ledger = try Ledger()
    let preview = try ledger.client.preview(
        source: source,
        review: review,
        feedback: feedback(threads: [thread([message("first", "Question", state: "SUBMITTED")])]),
        drafts: [draft(reply: "thread")],
    )
    var submission = CodeSubmission(id: UUID(), preview: preview)
    submission.stage = .uncertain
    submission.outstanding = .create
    var journal = CodeJournal()
    journal.submissions = [submission]
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let installation = Installation(checkout: root, parent: root.appending(path: "private"))
    let lock = try #require(try installation.lock())
    try Installation.secureDirectory(installation.generation)
    let url = installation.store
    do {
        let store = try Checkpoints(url: url, checkout: "checkout", createIfMissing: true)
        var next = store.current
        next.code = ["retired": journal]
        try store.save(next)
    }
    _ = try Checkpoints.reset(at: url, checkout: "checkout", confirm: true, holding: lock)
    let reopened = try Checkpoints(url: url, checkout: "checkout")
    #expect(reopened.current.code == ["retired": journal])
    #expect(throws: HostProblem.self) {
        try PreviousRelease(checkout: "checkout", drafts: [:], code: reopened.current.code).report()
    }
}

@Test func gitHubRecheckRepairsThePersistedReceiptWithoutSendingAgain() throws {
    let ledger = try Ledger()
    let selected = draft()
    var item = try ledger.begin(selected)
    try ledger.send(&item, feedback())
    try ledger.send(&item, feedback("PENDING"))
    let changed = message("comment", "edited", state: "SUBMITTED")
    item.reconcile(feedback("COMMENTED", messages: [changed], threads: [thread([changed])]))
    try ledger.save(item)
    item = try ledger.restart()
    #expect(item.stage == .submitted && item.holdsDrafts)

    #expect(!item.canConfirmDiscard)
    // Neither a missing review nor a stale pending snapshot can reopen writes.
    for snapshot in [feedback(), feedback("PENDING"), feedback(scope: scope(viewer: "other"))] {
        #expect(try item.prepare(snapshot) == nil)
        #expect(item.stage == .submitted && item.holdsDrafts)
    }

    let exact = message("comment", selected.publicationBody, state: "SUBMITTED")
    let restored = feedback("COMMENTED", messages: [exact], threads: [thread([exact])])
    item.reconcile(restored)
    try ledger.save(item)
    var reopened = try ledger.restart()
    #expect(try reopened.prepare(restored) == nil)
    #expect(!reopened.holdsDrafts && reopened.issue == nil)
    #expect(reopened.receipts.first?.url == exact.url)
    #expect(try ledger.calls().count == 2)
}

@Test func gitHubRecheckKeepsEarlierProofWhenTheOtherCommentNowMatches() throws {
    let a = draft(body: "A")
    let b = draft(body: "B")
    let newer = draft(body: "Another unsent comment")
    let preview = CodePreview(
        scope: scope(),
        comparison: "pin",
        mergeBase: base,
        drafts: [a, b],
        replies: [],
    )
    var submission = CodeSubmission(id: UUID(), preview: preview)
    submission.reviewID = "review"
    submission.stage = .uncertain
    submission.outstanding = .submit
    submission.receipts = [a, b].map {
        CodeReceipt(version: $0.version, commentID: $0.body, url: nil, published: false)
    }
    var journal = CodeJournal()
    for value in [a, b, newer] {
        try journal.save(value)
    }
    journal.submissions = [submission]
    for (index, selected) in [a, b].enumerated() {
        let messages = [a, b].map { value in
            message(value.body, value == selected ? value.body : "changed", state: "SUBMITTED")
        }
        let snapshot = feedback(
            "COMMENTED",
            messages: messages,
            threads: messages.map { thread([$0], id: $0.id) },
        )
        journal.submissions[0].reconcile(snapshot)
        journal.consumePublished()
        #expect(journal.drafts[selected.version] == nil)
        #expect(journal.drafts[newer.version] == newer)
        #expect(journal.submissions[0].holdsDrafts == (index == 0))
        #expect(journal.submissions[0].issue != nil)
        journal = try JSONDecoder().decode(CodeJournal.self, from: JSONEncoder().encode(journal))
    }
    #expect(journal.submissions[0].receipts.allSatisfy { $0.published })
    #expect(journal.drafts.count == 1)
}

@Test func gitHubCRLFPatchChecksExactQuoteOnBothSides() throws {
    let ledger = try Ledger()
    let client = GitHubDiscussion(graph: ledger.perform, rest: { args in
        let response = try String(decoding: rest(args), as: UTF8.self)
        return Data(response.replacingOccurrences(of: "\\n", with: "\\r\\n").utf8)
    }, writesEnabled: true)
    let selected = [draft(), draft(side: .new, lines: 2 ... 3, quote: "new\nsecond")]
    let preview = try client.preview(
        source: source,
        review: review,
        feedback: feedback(),
        drafts: selected,
    )
    #expect(preview.drafts == selected)
    #expect(throws: (any Error).self) {
        try client.preview(
            source: source,
            review: review,
            feedback: feedback(),
            drafts: [draft(quote: "old ")],
        )
    }
}
