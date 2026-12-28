import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

extension Library {
    /// Inspect the repository projection without starting another network read.
    fileprivate func facts(
        _ listing: PullListing,
        cached: InboxState = InboxState(),
    ) throws -> [InboxFact] {
        var inbox = cached
        var projection = InboxProjection()
        _ = try inboxRepository(listing, now: .now, state: &inbox, projection: &projection)
        return projection.facts
    }
}

extension PullRead {
    fileprivate var pin: PullDestination {
        PullDestination(
            id: id,
            registration: registration,
            comparison: comparison,
            fileID: fileID,
            side: nil,
            lines: nil,
        )
    }
}

@Test func inboxKeepsASnoozeMadeBeforeTheFirstDiscussionCheck() async throws {
    let host = try await RuleFixture()
    let library = host.library
    let listing = try #require(await library.pullCatalog(token: host.token).first)
    let summary = try #require(listing.pulls.first)
    let source = listing.repository
    let key = Library.codeKey(source, summary.id.number)
    // Reproduce the Ready identity shipped before Home waited for a first
    // discussion. No inventory or feedback has reached this installation.
    var projection = InboxProjection()
    projection.facts = try [InboxFact(
        key: [key, "ready"],
        version: inboxDigest([inboxDigest(summary), "-1"]),
        section: .ready,
        source: source.name,
        title: summary.title,
        reason: "Inventory uninspected",
        target: .pull(summary.id, registration: source.registration),
    )]
    var cache = InboxState()
    try projection.ordered(activity: &cache.activity, now: .now)
    let ready = try #require(projection.facts.first)
    let change = InboxChange(
        rowID: ready.id,
        version: ready.version,
        expected: nil,
        due: .distantFuture,
    )
    try cache.choices.save(change, rows: projection.facts)
    projection.facts = try await library.facts(listing, cached: cache)
    try projection.ordered(activity: &cache.activity, now: .now)
    let page = try projection.page(choices: cache.choices, after: nil, now: .now)
    let row = try #require(page.rows.first { $0.id == ready.id })
    #expect(row.section == .snoozed && row.due == change.due && row.version == ready.version)
    await library.shutdown()
}

@Test func inboxListingOutagePreservesTheVerifiedCountAndReminder() async throws {
    let host = try await RuleFixture()
    let library = host.library
    let target = try await host.read()
    _ = try await library.progress(.pull(target.pin), token: host.token)
    let listing = try #require(await library.pullCatalog(token: host.token).first)
    let failed = PullListing(repository: listing.repository, pulls: [], issue: "Offline")
    var cache = InboxState()
    cache.listings[listing.repository.registration] = InboxListing(
        pulls: listing.pulls,
        checked: .now,
    )
    var projection = InboxProjection()
    projection.facts = try await library.facts(listing)
    try projection.ordered(activity: &cache.activity, now: .now)
    let ready = try #require(projection.facts.first { $0.section == .ready })
    #expect(ready.remaining == 2)
    let change = InboxChange(
        rowID: ready.id,
        version: ready.version,
        expected: nil,
        due: .distantFuture,
    )
    try cache.choices.save(change, rows: projection.facts)
    for snapshot in [failed, listing] {
        projection.facts = try await library.facts(snapshot, cached: cache)
        try projection.ordered(activity: &cache.activity, now: .now)
        let page = try projection.page(choices: cache.choices, after: nil, now: .now)
        let row = try #require(page.rows.first { $0.id == ready.id })
        #expect(row.stale == (snapshot.issue != nil))
        #expect(row.section == .snoozed && row.version == ready.version)
        #expect(row.remaining == 2 && row.due == change.due)
    }
    await library.shutdown()
}

@Test func closingAPullHidesItsBookmarkButKeepsDraftsAndReadingPosition() async throws {
    let client = GitHubDiscussion(
        graph: { _ in throw Access.unavailable },
        rest: { _ in throw Access.invalid },
    )
    let host = try await RuleFixture(discussionClient: client)
    let library = host.library
    host.snapshot.value.withLock { $0.listingUnavailable = true }
    let target = try await host.read()
    let review = ProgressReview.pull(target.pin)
    let progress = try await library.progress(review, token: host.token)
    let file = try #require(progress.files.first { $0.id == target.fileID })
    let save = ProgressWrite(target: file.target, action: .bookmark(review, sequence: 1))
    _ = try await library.writeProgress(save, token: host.token)
    let draft = CodeDraft(
        id: UUID(),
        version: UUID(),
        parent: nil,
        anchor: CodeAnchor(
            target: target,
            commit: host.snapshot.value.withLock { $0.head },
            path: "reader.txt",
            side: .new,
            lines: 1 ... 1,
            quote: "new",
        ),
        threadID: nil,
        body: "Keep this reply",
        includesAgentText: false,
    )
    _ = try await library.code(target.pin, operation: .save(draft), token: host.token)
    let first = try await library.inbox(.read(after: nil), token: host.token)
    let prior = try #require(first.rows.first { $0.section == .resume })
    #expect(prior.stale)
    host.snapshot.value.withLock { $0.listingUnavailable = false }
    await library.observePulls(now: .now.advanced(by: .seconds(4000)))
    let open = try await library.inbox(.read(after: nil), token: host.token)
    let bookmark = try #require(open.rows.first { $0.section == .resume })
    #expect(!bookmark.stale && bookmark.version == prior.version)
    let saved = try #require(open.rows.first { $0.section == .saved })
    await library.inboxTask?.value
    let reminder = InboxChange(
        rowID: bookmark.id,
        version: bookmark.version,
        expected: nil,
        due: .distantFuture,
    )
    let snoozed = try await library.inbox(.save(reminder), token: host.token)
    #expect(snoozed.rows.contains { $0.id == bookmark.id && $0.section == .snoozed })

    host.snapshot.value.withLock { $0.open = false }
    await library.observePulls(now: .now.advanced(by: .seconds(4000)))
    let closed = try await library.inbox(.read(after: nil), token: host.token)
    #expect(!closed.rows.contains { $0.id == bookmark.id })
    #expect(closed.rows.contains { $0.id == saved.id && $0.section == .saved })
    let grant = try await library.authorize(host.token)
    #expect(await library.homeBookmarks(grant: grant).contains { $0.location == review })

    host.snapshot.value.withLock { $0.open = true }
    await library.observePulls(now: .now.advanced(by: .seconds(4000)))
    let reopened = try await library.inbox(.read(after: nil), token: host.token)
    #expect(reopened.rows
        .contains { $0.id == bookmark.id && $0.section == .resume && $0.due == nil })
    await library.shutdown()
}

@Test func inboxReturnsInterruptedPrivateQuestionsToTheOwner() async throws {
    let host = try await RuleFixture()
    let library = host.library
    let target = try await host.read()
    let listing = try #require(await library.pullCatalog(token: host.token).first)
    let anchor = CodeAnchor(
        target: target,
        commit: host.snapshot.value.withLock { $0.head },
        path: "reader.txt",
        side: nil,
        lines: nil,
        quote: "",
    )
    let question = CodeQuestion(
        id: UUID(),
        anchor: anchor,
        origin: .init(id: "agent", label: "Agent"),
        previous: nil,
        text: "Explain this change",
    )
    // A restart restores the exchange from disk with no task able to answer it.
    var journal = CodeJournal()
    journal.questions = [.init(question: question, answer: nil, issue: nil)]
    try await library.saveCode(Library.codeKey(listing.repository, target.id.number), journal)
    let facts = try await library.facts(listing)
    let row = try #require(facts.first {
        guard case let .code(value) = $0.target else { return false }
        return value.question == question.id
    })
    #expect(row.section == .owner && row.signal != nil)
    await library.shutdown()
}

@Test func directThreadReadsWakeOtherDevicesOnlyForChangedContentOrRecovery() async throws {
    let response = Mutex(Data())
    let client = GitHubDiscussion(
        graph: { _ in response.withLock { $0 } },
        rest: { _ in throw Access.invalid },
        writesEnabled: false,
    )
    let host = try await RuleFixture(discussionClient: client)
    let library = host.library
    let token = host.token
    let target = try await host.read()
    let listing = try #require(await library.pullCatalog(token: token).first)
    let summary = try #require(listing.pulls.first)
    let empty = Fixture.page("", more: false, total: 0)
    func read(_ text: String?) async throws -> ReviewVersions {
        let comments = Fixture.page("""
        {"id":"question","body":"\(text ?? "")","viewerDidAuthor":true,"updatedAt":"one","url":"\(Fixture.id.url)"}
        """, more: false, total: 1)
        let fields = """
        ,"id":"node","changedFiles":2,"comments":\(comments),"reviews":\(empty),"reviewThreads":\(empty)
        """
        let pull = Fixture.pull(2, extra: fields)
            .replacingOccurrences(of: String(repeating: "a", count: 40), with: summary.base)
            .replacingOccurrences(of: String(repeating: "b", count: 40), with: summary.head)
        response
            .withLock { $0 = text == nil ? Data() : Fixture.response(",\"pullRequest\":\(pull)") }
        let data = try await library.code(target.pin, operation: .read, token: token)
        let workspace = try JSONDecoder().decode(CodeWorkspace.self, from: data)
        #expect((workspace.issue == nil) == (text != nil))
        return try await library.versions(token: token)
    }
    let first = try await read("First")
    #expect(try await read("First") == first)
    let edited = try await read("Edited")
    #expect(edited.pulls != first.pulls && edited.inbox != first.inbox)
    #expect(edited.plans == first.plans)
    let failed = try await read(nil)
    let repaired = try await read("Edited")
    #expect(failed.pulls != edited.pulls && repaired.pulls != failed.pulls)
    await library.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func inboxOnlyReportsAnUncertainThreadWriteAfterTheDriverStops() async throws {
    let (started, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    let response = Mutex(Data())
    let client = GitHubDiscussion(graph: { request in
        if String(decoding: request, as: UTF8.self).contains("mutation Delivery") {
            signal.yield()
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.invalid }
            throw Access.unavailable
        }
        return response.withLock { $0 }
    }, rest: { _ in throw Access.invalid }, writesEnabled: true)
    let host = try await RuleFixture(discussionClient: client)
    let library = host.library
    let token = host.token
    let target = try await host.read()
    let listing = try #require(await library.pullCatalog(token: token).first)
    let summary = try #require(listing.pulls.first)
    let empty = Fixture.page("", more: false, total: 0)
    let comments = Fixture.page("""
    {"id":"question","body":"Review?","viewerDidAuthor":true,"updatedAt":"one","url":"\(Fixture.id.url)"}
    """, more: false, total: 1)
    let threads = Fixture.page("""
    {"id":"thread","path":"reader.txt","subjectType":"FILE","diffSide":"RIGHT",
     "isResolved":false,"isOutdated":false,"viewerCanReply":true,
     "viewerCanResolve":true,"viewerCanUnresolve":false,"comments":\(comments)}
    """, more: false, total: 1)
    let fields = """
    ,"id":"node","changedFiles":2,"comments":\(empty),"reviews":\(empty),"reviewThreads":\(threads)
    """
    let pull = Fixture.pull(2, extra: fields)
        .replacingOccurrences(of: String(repeating: "a", count: 40), with: summary.base)
        .replacingOccurrences(of: String(repeating: "b", count: 40), with: summary.head)
    response.withLock { $0 = Fixture.response(",\"pullRequest\":\(pull)") }
    let data = try await library.code(target.pin, operation: .read, token: token)
    let workspace = try JSONDecoder().decode(CodeWorkspace.self, from: data)
    let thread = try #require(workspace.feedback?.threads.first)
    let id = UUID()
    let send = Task {
        defer { signal.finish() }
        return try await library.code(
            target.pin,
            operation: .thread(id, thread, resolve: true),
            token: token,
        )
    }
    defer { release.signal() }
    var events = started.makeAsyncIterator()
    _ = try #require(await events.next())
    func isAction(_ fact: InboxFact) -> Bool {
        guard case let .code(value) = fact.target else { return false }
        return value.action == id
    }
    let during = try await library.facts(listing)
    #expect(!during.contains(where: isAction))
    release.signal()
    await #expect(throws: Access.unavailable) { try await send.value }
    let after = try await library.facts(listing)
    let failure = try #require(after.first(where: isAction))
    #expect(failure.section == .owner && failure.signal != nil)
    await library.shutdown()
}
