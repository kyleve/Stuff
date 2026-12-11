import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

@Test(.timeLimit(.minutes(1)))
func inboxDiscoversDraftsWithoutAPatchAndRechecksEditedRepliesBeforeSnoozing() async throws {
    let source = Mutex("initial")
    let listed = Fixture.pull(2, extra: ",\"createdAt\":\"\(Date.now.ISO8601Format())\"")
    let github = GitHubPulls { arguments in
        if arguments.contains(where: { $0.contains("pullRequests(") }) {
            let page = Fixture.page(listed, more: false, total: 1)
            return Fixture.response(",\"pullRequests\":\(page)")
        }
        return Fixture.response(",\"pullRequest\":\(Fixture.pull(2))")
    }
    let discussion = GitHubDiscussion(graph: { request in
        guard !String(decoding: request, as: UTF8.self).contains("mutation")
        else { throw Access.invalid }
        let revision = source.withLock { $0 }
        switch revision {
            case "outage": throw Access.unavailable
            default: break
        }
        let empty = Fixture.page("", more: false, total: 0)
        let comments = Fixture.page("""
        {"id":"question","body":"Review?","viewerDidAuthor":true,"updatedAt":"one","url":"\(Fixture.id.url)"},
        {"id":"reply","body":"Done","viewerDidAuthor":false,"updatedAt":"\(revision)","url":"\(Fixture.id.url)"}
        """, more: false)
        let threads = Fixture.page("""
        {"id":"thread","path":"file","subjectType":"FILE","diffSide":"RIGHT",
         "isResolved":false,"isOutdated":false,"viewerCanReply":true,
         "viewerCanResolve":true,"viewerCanUnresolve":false,"comments":\(comments)}
        """, more: false, total: 1)
        let fields = """
        ,"id":"node","changedFiles":1,"comments":\(empty),"reviews":\(empty),"reviewThreads":\(threads)
        """
        return Fixture.response(
            ",\"pullRequest\":\(Fixture.pull(2, extra: fields))",
            repo: revision == "denied" ? "another" : "repo",
        )
    }, rest: { _ in throw Access.invalid })
    let fixture = try await CatalogFixture(github: github, discussionClient: discussion)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let initial = try await library.inbox(.read(after: nil), token: token)
    #expect(initial.baselinePending)
    #expect(initial.refreshing == true)
    #expect(initial.issues.isEmpty)
    #expect(initial.rows.contains { $0.section == .ready && $0.title == "Example" })
    #expect(!initial.rows.contains { $0.section == .ready && $0.title == "PR 2" })
    let discovered = try #require(initial.rows.first { $0.newReviewCreatedAt != nil })
    #expect(discovered.section == .activity && discovered.alert == nil)
    await library.inboxTask?.value
    let received = try await library.inbox(.read(after: nil), token: token)
    #expect(!received.baselinePending)
    #expect(received.refreshing == false)
    let checked = received.rows.filter { $0.newReviewCreatedAt != nil }
    #expect(checked.count == 1)
    #expect(checked.first?.id == discovered.id && checked.first?.version == discovered.version)
    #expect(checked.first?.section == .ready && checked.first?.alert == nil)
    #expect(received.rows
        .contains { $0.section == .ready && $0.reason.contains("Draft") && $0.remaining == nil })
    let reply = try #require(received.rows.first { $0.section == .owner })
    let alert = try #require(reply.alert)
    let before = try await library.versions(token: token)
    #expect(try await library.verifyAlert(alert.id, token: token).target == reply.target)
    #expect(try await library.versions(token: token) == before)
    source.withLock { $0 = "edited" }
    await #expect(throws: Access.stale) { try await library.verifyAlert(alert.id, token: token) }
    let old = InboxChange(
        rowID: reply.id,
        version: reply.version,
        expected: nil,
        due: .distantFuture,
    )
    await #expect(throws: Access.stale) { try await library.inbox(.save(old), token: token) }
    let updated = try await library.inbox(.read(after: nil), token: token)
    let edited = try #require(updated.rows.first { $0.id == reply.id })
    #expect(edited.section == .owner && edited.alert != reply.alert)
    let change = InboxChange(
        rowID: edited.id,
        version: edited.version,
        expected: nil,
        due: .distantFuture,
    )
    source.withLock { $0 = "outage" }
    await #expect(throws: Access.stale) { try await library.inbox(.save(change), token: token) }
    let partial = try await library.inbox(.read(after: nil), token: token)
    let candidate = try #require(partial.rows.first { $0.id == reply.id && $0.stale })
    let staleAlert = try #require(candidate.alert)
    await #expect(throws: Access.stale) {
        try await library.verifyAlert(staleAlert.id, token: token)
    }
    // The background retry is still delayed. A tap can recheck immediately,
    // and a changed reply must fail the same check even if its thread survives.
    source.withLock { $0 = "edited" }
    let verified = try await library.verifyAlert(staleAlert.id, token: token)
    #expect(!verified.stale && verified.target == edited.target)
    source.withLock { $0 = "outage" }
    await #expect(throws: Access.stale) {
        try await library.verifyAlert(staleAlert.id, token: token)
    }
    source.withLock { $0 = "changed again" }
    await #expect(throws: Access.stale) {
        try await library.verifyAlert(staleAlert.id, token: token)
    }
    source.withLock { $0 = "denied" }
    await #expect(throws: Access.denied) { try await library.inbox(.save(change), token: token) }
    let denied = try await library.inbox(.read(after: nil), token: token)
    #expect(!denied.issues.isEmpty)
    #expect(!denied.rows.contains { $0.id == reply.id || $0.source.contains(Fixture.repository) })
    await library.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func newReviewsShareFirstOpenAcrossDevicesAndKeepItThroughPushesAndRestart() async throws {
    let open = Mutex([1, 2])
    let pushed = Mutex(false)
    let recent = Date().addingTimeInterval(-3600).ISO8601Format()
    let github = GitHubPulls { arguments in
        let numbers = open.withLock { $0 }
        let newHead = pushed.withLock { $0 }
        func item(_ number: Int) -> String {
            // PR 1 predates enrollment. PR 3 is first seen after a long absence.
            let created = number == 2 ? recent : "2005-12-01T00:00:00Z"
            let pull = Fixture.pull(number, extra: ",\"createdAt\":\"\(created)\"")
            return newHead ? pull.replacingOccurrences(
                of: String(repeating: "b", count: 40),
                with: String(repeating: "c", count: 40),
            ) : pull
        }
        if let query = arguments.first(where: { $0.contains("pullRequests(") }) {
            #expect(query.contains("createdAt"))
            let page = Fixture.page(
                numbers.map(item).joined(separator: ","),
                more: false,
                total: numbers.count,
            )
            return Fixture.response(",\"pullRequests\":\(page)")
        }
        for number in 1 ... 3
            where arguments.contains(where: { $0.contains("pullRequest(number:\(number))") })
        {
            return Fixture.response(",\"pullRequest\":\(item(number))")
        }
        return Fixture.response()
    }
    let discussion = GitHubDiscussion(
        graph: { _ in throw Access.unavailable },
        rest: { _ in throw Access.invalid },
    )
    let fixture = try await CatalogFixture(github: github, discussionClient: discussion)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let phonePairing = try await library.perform(.pair(local: true))
    let offer = try JSONDecoder().decode(PairingOffer.self, from: phonePairing)
    let phone = try await library.redeem(.init(code: offer.code, deviceName: "Phone"), on: .local)
        .token

    let registration = try #require(try await library.pullSources(token: token).first).registration
    let first = try await library.inbox(.read(after: nil), token: token)
    #expect(first.supportsOpenReceipts == true)
    let fresh = first.rows.filter { $0.newReviewCreatedAt != nil }
    #expect(fresh.count == 1)
    let row = try #require(fresh.first)
    #expect(row.title == "PR 2" && row.reason.contains("Draft"))
    #expect(row.newReviewCreatedAt?.ISO8601Format() == recent)
    #expect(row.section == .activity && row.alert == nil)
    await library.inboxTask?.value
    let repeated = try await library.inbox(.read(after: nil), token: phone)
    #expect(repeated.rows.first { $0.id == row.id }?.section == .activity)
    await #expect(throws: Access.stale) {
        try await library.inbox(
            .opened(.init(pull: Fixture.id, registration: UUID())),
            token: phone,
        )
    }
    let snooze = InboxChange(
        rowID: row.id,
        version: row.version,
        expected: nil,
        due: .distantFuture,
    )
    let snoozed = try await library.inbox(.save(snooze), token: phone)
    let hidden = try #require(snoozed.rows.first { $0.id == row.id })
    #expect(hidden.section == .snoozed && hidden.newReviewCreatedAt == nil)
    let receipt = InboxOpen(pull: Fixture.id, registration: registration)
    _ = try await library.inbox(.opened(receipt), token: phone)
    let versions = try await library.versions(token: token)
    let replay = try await library.inbox(.opened(receipt), token: token)
    #expect(replay.rows.allSatisfy { $0.newReviewCreatedAt == nil })
    #expect(replay.rows.first { $0.id == row.id }?.section == .snoozed)
    #expect(try await library.versions(token: token) == versions)

    pushed.withLock { $0 = true }
    open.withLock { $0 = [1, 2, 3] }
    await library.observePulls(now: .now.advanced(by: .seconds(4000)))
    let updated = try await library.inbox(.read(after: nil), token: token)
    #expect(updated.rows.filter { $0.newReviewCreatedAt != nil }.map(\.title) == ["PR 3"])
    await library.inboxTask?.value
    await library.shutdown()

    let installation = Installation(
        checkout: fixture.checkout,
        parent: fixture.root.appending(path: "private"),
    )
    let lock = try #require(try installation.lock())
    let identity = try installation.open(holding: lock, register: false)
    let reopened = try Library(
        installation: installation,
        identity: identity,
        initialPort: 8787,
        discussionClient: discussion,
        github: github,
    )
    try await reopened.start(port: 8787)
    let restored = try await reopened.inbox(.read(after: nil), token: phone)
    #expect(restored.rows.filter { $0.newReviewCreatedAt != nil }.map(\.title) == ["PR 3"])
    await reopened.inboxTask?.value
    open.withLock { $0 = [1, 2] }
    await reopened.observePulls(now: .now.advanced(by: .seconds(4000)))
    let closed = try await reopened.inbox(.read(after: nil), token: phone)
    #expect(closed.rows.allSatisfy { $0.newReviewCreatedAt == nil })
    await reopened.shutdown()
}
