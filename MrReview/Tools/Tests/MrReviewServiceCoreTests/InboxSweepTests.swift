import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

private enum Sweep: CaseIterable {
    case first
    case unchanged
    case failed
    case reply
    case missing
}

private func discussion(_ number: Int, edited: Bool) -> Data {
    let url = PullID(repository: Fixture.repository, number: number).url
    let empty = Fixture.page("", more: false, total: 0)
    let comments = Fixture.page("""
    {"id":"question","body":"Review?","viewerDidAuthor":true,"updatedAt":"one","url":"\(url)"},
    {"id":"reply","body":"Done","viewerDidAuthor":false,"updatedAt":"\(edited ? "two" : "one")","url":"\(url)"}
    """, more: false)
    let threads = Fixture.page("""
    {"id":"thread","path":"file","subjectType":"FILE","diffSide":"RIGHT",
     "isResolved":false,"isOutdated":false,"viewerCanReply":true,
     "viewerCanResolve":true,"viewerCanUnresolve":false,"comments":\(comments)}
    """, more: false, total: 1)
    let fields = """
    ,"id":"node","changedFiles":1,"comments":\(empty),"reviews":\(empty),"reviewThreads":\(threads)
    """
    return Fixture.response(",\"pullRequest\":\(Fixture.pull(number, extra: fields))")
}

@Test(.timeLimit(.minutes(1)))
func homeRetiresUnresolvedThreadsAfterAConfirmedMergeButNotAnOutage() async throws {
    let state = Mutex<String?>("OPEN")
    let github = GitHubPulls { arguments in
        guard let status = state.withLock({ $0 }) else { throw Access.unavailable }
        let pull = Fixture.pull(2, state: status)
        if arguments.contains(where: { $0.contains("pullRequests(") }) {
            let open = status == "OPEN"
            let page = Fixture.page(open ? pull : "", more: false, total: open ? 1 : 0)
            return Fixture.response(",\"pullRequests\":\(page)")
        }
        return Fixture.response(",\"pullRequest\":\(pull)")
    }
    // The discussion remains unresolved, even after the open list loses the PR.
    let client = GitHubDiscussion(
        graph: { _ in discussion(2, edited: false) },
        rest: { _ in throw Access.invalid },
    )
    let fixture = try await CatalogFixture(github: github, discussionClient: client)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    func refresh(_ status: String?) async throws -> InboxPage {
        state.withLock { $0 = status }
        await library.observePulls(now: .now.advanced(by: .seconds(4000)))
        return try await library.inbox(.read(after: nil), token: token)
    }
    // A direct discussion read can succeed before the very first listing.
    let source = try await library.pullSource(id: Fixture.id, token: token)
    try await library.checkInbox(.init(source: source, number: 2, membership: true), token: token)
    let first = try await refresh(nil)
    let prior = try #require(first.rows.first { $0.section == .owner })
    #expect(prior.stale)
    let open = try await refresh("OPEN")
    let thread = try #require(open.rows.first { $0.section == .owner })
    #expect(!thread.stale && thread.version == prior.version)
    let alert = try #require(thread.alert)
    let outage = try await refresh(nil)
    #expect(outage.rows.contains { $0.id == thread.id && $0.stale })
    let merged = try await refresh("MERGED")
    #expect(!merged.rows.contains { $0.source.contains(Fixture.repository) })
    #expect(!merged.pendingDiscussions.contains(Fixture.id))
    await #expect(throws: Access.stale) { try await library.verifyAlert(alert.id, token: token) }
    let offline = try await refresh(nil)
    #expect(!offline.rows.contains { $0.id == thread.id })
    await library.shutdown()
}

@Test(arguments: [true, false])
func mergedThreadIsRetiredBeforeTheNextListing(checkAlert: Bool) async throws {
    let state = Mutex("OPEN")
    let github = GitHubPulls { args in
        if args.contains(where: { $0.contains("pullRequests(") }) {
            let open = Fixture.pull(2, extra: #","timelineItems":{"nodes":[]}"#)
            let page = Fixture.page(open, more: false, total: 1)
            return Fixture.response(",\"pullRequests\":\(page)")
        }
        let pull = Fixture.pull(2, state: state.withLock { $0 })
        return Fixture.response(",\"pullRequest\":\(pull)")
    }
    let client = GitHubDiscussion(
        graph: { _ in discussion(2, edited: false) },
        rest: { _ in throw Access.invalid },
    )
    let fixture = try await CatalogFixture(github: github, discussionClient: client)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let source = try await library.pullSource(id: Fixture.id, token: token)
    try await library.checkInbox(.init(source: source, number: 2, membership: true), token: token)
    let page = try await library.inbox(.read(after: nil), token: token)
    let row = try #require(page.rows.first { $0.section == .owner })
    let alert = try #require(row.alert)
    let key = Library.codeKey(source, 2)
    let feedback = try #require(await library.state.inbox?.details[key]?.feedback)
    var action = try CodeThreadAction(
        id: UUID(),
        scope: feedback.scope,
        thread: #require(feedback.threads.first),
        resolve: true,
    )
    action.stage = .uncertain
    var journal = CodeJournal()
    journal.actions = [action]
    try await library.saveCode(key, journal)

    // Only the targeted metadata read has seen the merge. The open listing
    // and the still-resolvable discussion can both lag behind it.
    state.withLock { $0 = "MERGED" }
    if checkAlert {
        await #expect(throws: Access.stale) {
            try await library.verifyAlert(alert.id, token: token)
        }
    } else {
        let change = InboxChange(
            rowID: row.id,
            version: row.version,
            expected: nil,
            due: .distantFuture,
        )
        await #expect(throws: Access.stale) {
            try await library.inbox(.save(change), token: token)
        }
    }
    let direct = try await library.inbox(.read(after: nil), token: token)
    #expect(!direct.rows.contains { $0.id == row.id })
    // A queued sweep can still see the earlier catalog before the next poll.
    let cached = await library.pullObservations[source.registration]?.metadata[2]
    #expect(cached?.summary.state == "OPEN")
    try await library.checkInbox(
        .init(source: source, number: 2, membership: true),
        token: token,
        useInventory: true,
    )
    let after = try await library.inbox(.read(after: nil), token: token)
    #expect(!after.rows.contains { $0.id == row.id })
    #expect(await library.state.inbox?.details[key]?.summary?.state == "MERGED")
    #expect(after.rows.contains {
        if case let .code(target) = $0.target {
            return target.action == action.id
        }
        return false
    })
    await library.shutdown()
}

@Test(.timeLimit(.minutes(1)), arguments: Sweep.allCases)
private func homePublishesBackgroundChecksTogetherExceptRepliesAndAccessLoss(
    sweep: Sweep,
) async throws {
    let github = GitHubPulls { args in
        if args.contains(where: { $0.contains("pullRequests(") }) {
            let page = Fixture.page(Fixture.pull(1) + "," + Fixture.pull(2), more: false)
            return Fixture.response(",\"pullRequests\":\(page)")
        }
        let number = args.contains { $0.contains("pullRequest(number:1)") } ? 1 : 2
        return Fixture.response(",\"pullRequest\":\(Fixture.pull(number))")
    }
    let checking = Mutex(false)
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    let client = GitHubDiscussion(graph: { data in
        struct Request: Decodable {
            struct Variables: Decodable { let number: Int }
            let variables: Variables
        }
        let number = try JSONDecoder().decode(Request.self, from: data).variables.number
        guard checking.withLock({ $0 }) else { return discussion(number, edited: false) }
        // The first checkpoint is durable while GitHub is still reading the
        // second discussion. Another window can refresh at this exact point.
        if number == 2 {
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.invalid }
        }
        if sweep == .failed {
            throw Access.unavailable
        }
        if sweep == .missing, number == 1 {
            throw Access.missing
        }
        return discussion(number, edited: sweep == .reply && number == 1)
    }, rest: { _ in throw Access.invalid })
    let fixture = try await CatalogFixture(github: github, discussionClient: client)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let listing = try #require(try await library.pullCatalog(token: token).first)
    let probes = listing.pulls.map {
        InboxProbe(source: listing.repository, number: $0.id.number, membership: true)
    }
    if sweep != .first {
        for probe in probes {
            try await library.checkInbox(probe, token: token)
        }
    }
    let before = try await library.versions(token: token)
    checking.withLock { $0 = true }
    await library.scheduleInbox(probes, token: token)
    for await _ in began {}
    let during = try await library.inbox(.read(after: nil), token: token)
    let versions = try await library.versions(token: token)
    #expect(during.refreshing == true)
    func readyPulls(_ page: InboxPage) -> [InboxRow] {
        page.rows.filter { row in
            if case .pull = row.target {
                return row.section == .ready
            }
            return false
        }
    }
    let ready = readyPulls(during)
    switch sweep {
        case .first:
            #expect(await library.state.inbox?.details.count == 1)
            #expect(ready.isEmpty && during.issues.isEmpty)
            #expect(versions == before)
        case .unchanged, .failed:
            #expect(ready.count == 2 && during.issues.isEmpty)
            #expect(versions == before)
        case .reply:
            #expect(versions.pulls != before.pulls)
            #expect(during.rows.contains { $0.source.hasSuffix("#1") && $0.alert != nil })
        case .missing:
            #expect(versions.pulls != before.pulls)
            #expect(ready.count == 1)
            #expect(!during.rows.contains { $0.source.hasSuffix("#1") })
    }
    release.signal()
    await library.inboxTask?.value
    let after = try await library.inbox(.read(after: nil), token: token)
    let published = try await library.versions(token: token)
    #expect(after.refreshing == false)
    #expect(published.inbox != versions.inbox)
    #expect(readyPulls(after).count == (sweep == .missing ? 1 : 2))
    if sweep == .unchanged {
        #expect(published.pulls == before.pulls)
    }
    if sweep == .failed {
        #expect(after.issues.count == 2)
    }
    await library.shutdown()
}
