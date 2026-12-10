import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

@Test(.timeLimit(.minutes(1)))
func inboxDiscoversDraftsWithoutAPatchAndRechecksEditedRepliesBeforeSnoozing() async throws {
    let source = Mutex("initial")
    let github = GitHubPulls { arguments in
        if arguments.contains(where: { $0.contains("pullRequests(") }) {
            let page = Fixture.page(Fixture.pull(2), more: false, total: 1)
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
    await library.inboxTask?.value
    let received = try await library.inbox(.read(after: nil), token: token)
    #expect(!received.baselinePending)
    #expect(received.refreshing == false)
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
