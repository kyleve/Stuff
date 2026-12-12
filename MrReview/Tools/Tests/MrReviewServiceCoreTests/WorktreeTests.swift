import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

private struct Standalone {
    let fixture: CatalogFixture
    let other: URL
    let primary: ReviewSummary
    let review: ReviewSummary
    let id: UUID

    init() async throws {
        let host = try await CatalogFixture(github: GitHubPulls { _ in Fixture.response() })
        fixture = host
        primary = try #require(await host.library.summaries.first)
        other = host.root.appending(path: "other")
        let page = other.appending(path: "Plans/\(Fixture.series)/README.md")
        try FileManager.default.createDirectory(
            at: page.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        try Data("# Other\n".utf8).write(to: page)
        _ = try ReviewTree(checkout: other, series: Fixture.series).git("init", "-q")
        _ = try await host.library.perform(.worktree(.add(label: "release", path: other.path)))
        let inventory = try await host.library.changes(token: host.token, since: nil)
        review = try #require(inventory.reviews.first { $0.worktree != nil })
        id = try #require(review.worktree)
    }

    func link(_ selection: UUID?) async throws -> ReviewDestination {
        let data = try await fixture.library.perform(.link(
            "Plans/\(Fixture.series)/README.md",
            section: nil,
            revision: nil,
            from: nil,
            thread: nil,
            note: nil,
            worktree: selection,
        ))
        let url = try #require(URL(string: String(decoding: data, as: UTF8.self)))
        return try #require(ReviewDestination(url: url))
    }

    struct Preview: Decodable {
        struct Row: Decodable {
            let privateDrafts: Int
            let localChanges: String
        }

        let reviews: [Row]
        let warning: String
        let confirm: String
    }

    func preview() async throws -> Preview {
        let data = try await fixture.library.perform(.worktree(.retire(id, confirmation: nil)))
        return try JSONDecoder().decode(Preview.self, from: data)
    }
}

@Test func standaloneWorktreeRoutesIdenticalSeriesAndBatchByReviewID() async throws {
    let host = try await Standalone()
    defer { try? FileManager.default.removeItem(at: host.fixture.root) }
    let library = host.fixture.library
    let token = host.fixture.token
    let id = host.review.id
    #expect(host.review.series == host.primary.series)
    #expect(host.review.title == "release · Other")
    #expect(id != host.primary.id)
    let link = try await host.link(host.id)
    #expect(link.reviewID == id)
    #expect(try await host.link(nil).reviewID == host.primary.id)
    let content = try await library.content(
        id: id,
        revision: nil,
        digest: host.review.digest,
        token: token,
    )
    let page = try #require(content.pages.first)
    let block = try #require(page.blocks.first)
    let mutation = DiscussionMutation(action: .post(
        anchor: DiscussionAnchor(page: page.path, blockID: block.id, digest: content.digest),
        body: "Only in the second worktree",
        handler: .batch,
        draftID: UUID().uuidString.lowercased(),
        versionID: UUID().uuidString.lowercased(),
    ))
    _ = try await library.apply(id: id, token: token, mutation: mutation)
    let discussion = try await library.discussion(id: id, token: token, revision: nil)
    let request = try #require(discussion.threads.first?.pending.first)
    #expect(try await library.discussion(id: host.primary.id, token: token, revision: nil).threads
        .isEmpty)
    let batch = try await library.batch(id: id, token: token, requests: [request.id])
    let copy = InboxCopy(reviewID: id, batchID: batch.id, requests: batch.requestIDs)
    #expect(try await library.inboxCopy(copy, token: token).first?.assignment == request
        .assignmentID)
    let wrong = InboxCopy(reviewID: host.primary.id, batchID: batch.id, requests: batch.requestIDs)
    await #expect(throws: (any Error).self) { try await library.inboxCopy(wrong, token: token) }
    let plans = try await library.inboxPlans(token: token, copied: [], previous: [:], now: .now)
    #expect(plans.ids == [id, host.primary.id])
    #expect(plans.facts.contains { $0.source == "release · " + Fixture.series })
    let file = try #require(try await library.progress(.plan(link), token: token).files.first)
    _ = try await library.writeProgress(.init(target: file.target, action: .review), token: token)
    #expect(try await library.progress(.plan(link), token: token).files.first?.state == .reviewed)
    let original = try await host.link(nil)
    #expect(try await library.progress(.plan(original), token: token).files.first?
        .state == .remaining)
    let grant = try await library.authorize(token)
    _ = try await library.perform(.revoke(grant.id))
    await #expect(throws: Access.revoked) { try await library.discussion(
        id: id,
        token: token,
        revision: nil,
    ) }
}

@Test func standaloneRetirementChecksFreshWarningsAndPreservesPrivateText() async throws {
    let host = try await Standalone()
    defer { try? FileManager.default.removeItem(at: host.fixture.root) }
    let library = host.fixture.library
    let token = host.fixture.token
    let id = host.review.id
    let initial = try await host.preview()
    let draft = ReviewDraft(
        draftID: UUID().uuidString.lowercased(),
        versionID: UUID().uuidString.lowercased(),
        parentVersionID: nil,
        payload: Data("Keep this".utf8),
    )
    _ = try await library.apply(id: id, token: token, change: .save(draft))
    await #expect(throws: HostProblem.self) {
        try await library.perform(.worktree(.retire(host.id, confirmation: initial.confirm)))
    }
    let preview = try await host.preview()
    #expect(preview.reviews.first?.privateDrafts == 1)
    #expect(preview.reviews.first?.localChanges.contains("differ") == true)
    #expect(preview.warning.contains("unsent"))
    let before = try await library.changes(token: token, since: nil)
    let link = try await host.link(host.id)
    let file = try #require(try await library.progress(.plan(link), token: token).files.first)
    _ = try await library.writeProgress(
        .init(target: file.target, action: .bookmark(.plan(link), sequence: 1)),
        token: token,
    )
    let grant = try await library.authorize(token)
    #expect(await library.homeBookmarks(grant: grant).count == 1)
    _ = try await library.perform(.worktree(.retire(host.id, confirmation: preview.confirm)))
    #expect(try await library.changes(token: token, since: before.cursor).removed == [id])
    #expect(await library.homeBookmarks(grant: grant).isEmpty)
    await #expect(throws: Access.missing) { try await library.drafts(id: id, token: token) }
    await #expect(throws: Access.missing) { try await library.progress(.plan(link), token: token) }
    await #expect(throws: Access.missing) { try await host.link(host.id) }
    #expect(await library.state.drafts[id]?.drafts == [draft])
    #expect(try await host.link(nil).reviewID == host.primary.id)
    _ = try await library.perform(.worktree(.add(label: "release", path: host.other.path)))
    let replacement = try #require(await library.summaries.first { $0.worktree != nil })
    #expect(replacement.id != id && replacement.worktree != host.id)
    #expect(try await library.drafts(id: replacement.id, token: token).isEmpty)
    await #expect(throws: Access.missing) { try await library.selected(id, token: token) }
}

@Test func standaloneBranchChangeHidesOnlyThatCheckoutUntilTheOriginalReturns() async throws {
    let host = try await Standalone()
    defer { try? FileManager.default.removeItem(at: host.fixture.root) }
    let library = host.fixture.library
    let token = host.fixture.token
    await #expect(throws: HostProblem.self) {
        try await library.perform(.worktree(.add(label: "duplicate", path: host.other.path)))
    }
    let tree = ReviewTree(checkout: host.other, series: Fixture.series)
    let original = try String(decoding: tree.git("symbolic-ref", "HEAD"), as: UTF8.self)
        .trimmingCharacters(in: .newlines)
    _ = try tree.git("symbolic-ref", "HEAD", "refs/heads/other")
    await #expect(throws: Access.missing) {
        try await library.selected(host.review.id, token: token)
    }
    let home = try await library.inbox(.read(after: nil), token: token)
    #expect(home.rows.contains { $0.title == host.primary.title })
    #expect(!home.rows.contains { $0.title == host.review.title })
    #expect(home.issues.contains { $0.contains("release is unavailable") })
    _ = try tree.git("symbolic-ref", "HEAD", original)
    try await library.refresh()
    #expect(try await host.link(host.id).reviewID == host.review.id)
    await library.shutdown()
    let installation = Installation(
        checkout: host.fixture.checkout,
        parent: host.fixture.root.appending(path: "private"),
    )
    let lock = try #require(try installation.lock())
    let identity = try installation.open(holding: lock, register: false)
    let reopened = try Library(installation: installation, identity: identity, initialPort: 8787)
    try await reopened.start(port: 8787)
    let restored = try await reopened.changes(token: token, since: nil)
    #expect(Set(restored.reviews.map(\.id)) == [host.primary.id, host.review.id])
    await reopened.shutdown()
}

@Test func standaloneMaintenanceAndLocalReadsRespectTheSelectedCheckout() async throws {
    let host = try await Standalone()
    defer { try? FileManager.default.removeItem(at: host.fixture.root) }
    let library = host.fixture.library
    let read = try await library.perform(.read(Fixture.series, worktree: host.id))
    #expect(String(decoding: read, as: UTF8.self).contains("Other"))
    let paused = try await library.perform(.maintenance(.pause(Fixture.series), worktree: host.id))
    let status = try #require(JSONSerialization.jsonObject(with: paused) as? [String: Any])
    let pauseID = try #require((status["pauseID"] as? String).flatMap(UUID.init(uuidString:)))
    let reviews = try await library.changes(token: host.fixture.token, since: nil)
    #expect(reviews.reviews.first { $0.id == host.review.id }?.paused == true)
    #expect(reviews.reviews.first { $0.id == host.primary.id }?.paused == false)
    _ = try await library.perform(.maintenance(.resume(Fixture.series, pauseID), worktree: host.id))
    #expect(try await host.link(host.id).reviewID == host.review.id)
}

@Test func standaloneControlCommandsPreserveTheExplicitSelection() async throws {
    let host = try await Standalone()
    defer { try? FileManager.default.removeItem(at: host.fixture.root) }
    let path = "Plans/\(Fixture.series)/README.md"
    let link = LocalCommand.link(
        path,
        section: nil,
        revision: nil,
        from: nil,
        thread: nil,
        note: nil,
        worktree: host.id,
    )
    let encoded = try JSONEncoder().encode(link)
    let received = try JSONDecoder().decode(LocalCommand.self, from: encoded)
    let data = try await host.fixture.library.perform(received)
    let url = try #require(URL(string: String(decoding: data, as: UTF8.self)))
    #expect(ReviewDestination(url: url)?.reviewID == host.review.id)
    let list = try await host.fixture.library.perform(.worktree(WorktreeCommand([
        "worktree",
        "list",
    ])))
    #expect(String(decoding: list, as: UTF8.self).contains(host.id.uuidString))
    #expect(throws: Access.invalid) { try WorktreeCommand(["worktree", "add", "label", "relative"])
    }
    #expect(throws: Access.invalid) { try WorktreeCommand([
        "worktree",
        "retire",
        host.id.uuidString,
        "--confirm",
    ]) }
    let installation = await host.fixture.library.installation
    await #expect(throws: Access.invalid) {
        try await HostCommand.execute(
            ["link", path, "--worktree", "invalid"],
            installation: installation,
        )
    }
}

@Test func standaloneRefreshObservesWithdrawalsInTheSelectedCheckout() async throws {
    let host = try await Standalone()
    defer { try? FileManager.default.removeItem(at: host.fixture.root) }
    let library = host.fixture.library
    let token = host.fixture.token
    let folder = host.other.appending(path: "Plans/" + Fixture.series)
    let page = folder.appending(path: "README.md")
    let linked = Data("[Extra](extra.md)\n".utf8)
    try Data("# Extra\n".utf8).write(to: folder.appending(path: "extra.md"))
    try linked.write(to: page)
    let review = try await ProgressReview.plan(host.link(host.id))
    let first = try await library.progress(review, token: token)
    let extra = try #require(first.files.first { $0.path == "extra.md" })
    _ = try await library.writeProgress(.init(target: extra.target, action: .review), token: token)
    try Data("# Temporarily removed\n".utf8).write(to: page)
    try await library.refresh()
    try linked.write(to: page)
    let restored = try await library.progress(review, token: token)
    #expect(restored.files.first { $0.path == "extra.md" }?.state == .remaining)
}
