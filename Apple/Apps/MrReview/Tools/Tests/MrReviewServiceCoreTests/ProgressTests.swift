import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

private final class PlanProgress {
    let fixture: CatalogFixture
    let id: String
    let folder: URL
    let page: String

    var token: String {
        fixture.token
    }

    var library: Library {
        fixture.library
    }

    var live: ProgressReview {
        .plan(ReviewDestination(reviewID: id, pageID: page))
    }

    init() async throws {
        fixture = try await CatalogFixture(github: GitHubPulls { _ in Fixture.response() })
        id = try #require(await fixture.library.summaries.first?.id)
        folder = fixture.checkout.appending(path: "Plans/" + Fixture.series)
        let input = try await fixture.library.documents.read(series: Fixture.series)
        page = try #require(input.content.pages.first?.id)
    }

    deinit { try? FileManager.default.removeItem(at: fixture.root) }

    func write(_ text: String, path: String = "README.md") throws {
        try Data(text.utf8).write(to: folder.appending(path: path))
    }

    func row() async throws -> ProgressFile {
        let value = try await library.progress(live, token: token)
        return try #require(value.files.first)
    }

    func restart() async throws -> Library {
        await library.shutdown()
        let installation = Installation(
            checkout: fixture.checkout,
            parent: fixture.root.appending(path: "private"),
        )
        let lock = try #require(try installation.lock())
        let identity = try installation.open(holding: lock, register: false)
        let result = try Library(installation: installation, identity: identity, initialPort: 8787)
        try await result.start(port: 8787)
        return result
    }
}

@Test func discussionSnapshotsRemainOrderedAcrossRelaunch() async throws {
    let host = try await PlanProgress()
    func read(_ library: Library) async throws -> DiscussionOrder {
        let result = try await library.discussion(id: host.id, token: host.token, revision: nil)
        return try #require(result.captureOrder)
    }
    let first = try await read(host.library)
    let second = try await read(host.library)
    #expect(first < second)
    let restarted = try await host.restart()
    let after = try await read(restarted)
    #expect(second < after)
    #expect(after.launch > second.launch)
    await restarted.shutdown()
}

@Test func progressLateOpenSurvivesRestartUndoAndIdenticalContents() async throws {
    let host = try await PlanProgress()
    let a = try await host.row()
    let finish = ProgressWrite(target: a.target, action: .review)
    let receipt = try await host.library.writeProgress(finish, token: host.token)
    try host.write("# First change\n")
    let b = try await host.row()
    #expect(b.preferComparison && b.changed)
    let changes = try await host.library.compareProgress(b.target, token: host.token)
    #expect(changes.parts.first?.lines.contains(where: { $0.kind == .addition }) == true)
    let delayed = ProgressWrite(target: b.target, action: .opened)
    try host.write("# Example\n")
    let afterLongDisconnect = try await host.library.progress(
        host.live,
        token: host.token,
        now: Date().addingTimeInterval(90 * 86400),
    )
    #expect(afterLongDisconnect.files.first?.state == .reviewed)
    let reopened = try await host.restart()
    #expect(try await reopened.writeProgress(finish, token: host.token) == receipt)
    await #expect(throws: Access.stale) {
        try await reopened.writeProgress(
            .init(id: finish.id, target: a.target, action: .skip),
            token: host.token,
        )
    }
    #expect(try await reopened.writeProgress(delayed, token: host.token).applied)
    let changed = try await reopened.progress(host.live, token: host.token)
    let c = try #require(changed.files.first)
    #expect(c.state == .remaining && c.changed && !c.preferComparison)
    _ = try await reopened.writeProgress(
        .init(target: c.target, action: .review),
        token: host.token,
    )
    #expect(try await !reopened.writeProgress(
        .init(target: b.target, action: .opened),
        token: host.token,
    ).applied)
    let fresh = try await reopened.progress(host.live, token: host.token)
    #expect(fresh.files.first?.state == .reviewed)
    let undo = try #require(fresh.undo)
    _ = try await reopened.writeProgress(.init(target: undo, action: .undo), token: host.token)
    let undone = try await reopened.progress(host.live, token: host.token)
    #expect(undone.files.first?.state == .remaining)
    #expect(undone.files.first?.target.generation != c.target.generation)
    await #expect(throws: Access.stale) {
        try await reopened.writeProgress(
            .init(target: c.target, action: .review),
            token: host.token,
        )
    }
    await reopened.shutdown()
}

@Test func progressBookmarksKeepTheNewestLocationPerDeviceWithoutFinishing() async throws {
    let host = try await PlanProgress()
    let row = try await host.row()
    let data = try await host.library.perform(.pair(local: true))
    let offer = try JSONDecoder().decode(PairingOffer.self, from: data)
    let phone = try await host.library.redeem(
        ReviewPairRequest(code: offer.code, deviceName: "Phone"),
        on: .local,
    ).token
    func save(_ number: Int64, token: String) async throws -> Bool {
        try await host.library.writeProgress(
            .init(target: row.target, action: .bookmark(row.target.review, sequence: number)),
            token: token,
        ).applied
    }
    #expect(try await save(3, token: host.token))
    #expect(try await !save(2, token: host.token))
    #expect(try await save(1, token: phone))
    let snapshot = try await host.library.progress(host.live, token: host.token)
    #expect(snapshot.files.first?.state == .remaining)
    #expect(snapshot.bookmarks.count == 2)
    #expect(snapshot.bookmarks.first(where: { $0.currentDevice })?.sequence == 3)
    #expect(snapshot.bookmarks.first?.restoredFileID == row.id)
    try host.write("# Changed\n")
    let changed = try await host.library.progress(host.live, token: host.token)
    #expect(changed.bookmarks.allSatisfy { $0.restoredFileID == nil })
    let grant = try await host.library.authorize(phone)
    _ = try await host.library.perform(.revoke(grant.id))
    #expect(try await host.library.progress(host.live, token: host.token).bookmarks.count == 1)
    await #expect(throws: Access.revoked) {
        try await host.library.progress(host.live, token: phone)
    }
    await host.library.shutdown()
}

@Test func progressSharedFigureChangesReopenExactlyItsPagesAndHistoryStaysReadOnly() async throws {
    let host = try await PlanProgress()
    let first =
        try #require(
            Data(
                base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR4nGNgAAAAAgABSK+kcQAAAABJRU5ErkJggg==",
            ),
        )
    let second =
        try #require(
            Data(
                base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=",
            ),
        )
    let image = host.folder.appending(path: "shared.png")
    try first.write(to: image)
    try host.write("# Reader\n\n![one](shared.png)\n\n[Second](other.md) [Third](plain.md)\n")
    try host.write("# Other\n\n![two](shared.png)\n", path: "other.md")
    try host.write("# Plain\n", path: "plain.md")
    let documents = await host.library.documents
    let request = try documents.prepare(series: Fixture.series)
    let revision = try documents.record(
        series: Fixture.series,
        request: request,
        title: "First",
        author: "Reviewer",
        explanation: "Capture shared.png for README.md and other.md. Keep plain.md separate.",
    )
    let named = ProgressReview.plan(ReviewDestination(
        reviewID: host.id,
        pageID: host.page,
        revision: revision.id,
    ))
    let historical = try await host.library.progress(named, token: host.token)
    #expect(!historical.current)
    #expect(historical.files.count == 3)
    for row in historical.files {
        #expect(row.editable)
        _ = try await host.library.writeProgress(
            .init(target: row.target, action: .review),
            token: host.token,
        )
    }
    let same = try await host.library.progress(host.live, token: host.token)
    #expect(same.files.allSatisfy { $0.state == .reviewed })
    try second.write(to: image)
    let changed = try await host.library.progress(host.live, token: host.token)
    #expect(changed.files.count(where: { $0.state == .remaining }) == 2)
    let target = try #require(changed.files.first?.target)
    let difference = try await host.library.compareProgress(target, token: host.token)
    #expect(difference.parts.count == 1)
    #expect(difference.parts[0].oldImage && difference.parts[0].newImage)
    #expect(try await host.library.progressImage(target, part: 0, side: .old, token: host.token)
        .bytes == first)
    let past = try await host.library.progress(named, token: host.token)
    #expect(!past.files[0].editable)
    await #expect(throws: Access.stale) {
        try await host.library.writeProgress(
            .init(target: past.files[0].target, action: .skip),
            token: host.token,
        )
    }
    #expect(try await host.row().preferComparison)
    try FileManager.default.removeItem(at: image)
    #expect(try await host.row().issue != nil)
    await host.library.shutdown()
}

@Test func progressWithdrawalsRequireAcknowledgementAndReappearanceNeedsAReview() async throws {
    let host = try await PlanProgress()
    try host.write("# Extra\n", path: "extra.md")
    try host.write("[Extra](extra.md)\n")
    let before = try await host.library.progress(host.live, token: host.token)
    let extra = try #require(before.files.last)
    _ = try await host.library.writeProgress(
        .init(target: extra.target, action: .skip),
        token: host.token,
    )
    try host.write("# Nothing else\n")
    let removed = try await host.library.progress(host.live, token: host.token)
    let withdrawal = try #require(removed.files.first(where: { $0.withdrawn }))
    #expect(withdrawal.state == .remaining)
    let comparison = try await host.library.compareProgress(withdrawal.target, token: host.token)
    #expect(comparison.parts.first?.lines.last?.kind == .deletion)
    let storage = await host.library.progressStorage
    let bytes = Data("# Extra\n".utf8)
    let path = try storage.url(digest(bytes))
    try FileManager.default.removeItem(at: path)
    let incomplete = try await host.library.progress(host.live, token: host.token)
    let unavailable = try #require(incomplete.files.first(where: { $0.withdrawn }))
    #expect(unavailable.issue != nil && !unavailable.canCompare && unavailable.state == .remaining)
    await #expect(throws: (any Error).self) {
        try await host.library.writeProgress(
            .init(target: withdrawal.target, action: .acknowledge),
            token: host.token,
        )
    }
    try bytes.write(to: path)
    _ = try await host.library.writeProgress(
        .init(target: withdrawal.target, action: .acknowledge),
        token: host.token,
    )
    let acknowledged = try await host.library.progress(host.live, token: host.token)
    #expect(acknowledged.files.last?.state == .acknowledged)
    try host.write("[Extra](extra.md)\n")
    let returned = try await host.library.progress(host.live, token: host.token)
    #expect(returned.files.last?.state == .remaining)
    #expect(returned.files.last?.withdrawn == false)
    await host.library.shutdown()
}

@Test func progressRefreshRecordsAWithdrawalWithoutOpeningTheIntermediatePlan() async throws {
    let host = try await PlanProgress()
    try host.write("# Extra\n", path: "extra.md")
    try host.write("[Extra](extra.md)\n")
    let before = try await host.library.progress(host.live, token: host.token)
    let extra = try #require(before.files.first { $0.path == "extra.md" })
    _ = try await host.library.writeProgress(
        .init(target: extra.target, action: .review),
        token: host.token,
    )
    let version = try await host.library.progressVersion(token: host.token)
    try host.write("# Nothing else\n")
    try await host.library.refresh()
    #expect(try await host.library.progressVersion(token: host.token) != version)
    try host.write("[Extra](extra.md)\n")
    let returned = try await host.library.progress(host.live, token: host.token)
    let row = try #require(returned.files.first { $0.path == "extra.md" })
    #expect(row.state == .remaining && row.changed && !row.preferComparison)
    #expect(row.target.generation != extra.target.generation)
    await host.library.shutdown()
}

extension RuleFixture {
    fileprivate func progressReader(_ path: String = "reader.txt") async throws -> ProgressFile {
        let target = try await read(path)
        let pin = PullDestination(
            id: target.id,
            registration: target.registration,
            comparison: target.comparison,
            fileID: nil,
            side: nil,
            lines: nil,
        )
        let result = try await library.progress(.pull(pin), token: token)
        return try #require(result.files.first(where: { $0.id == target.fileID }))
    }
}

@Test func progressSyntaxComparesTheReviewedHeadToTheCurrentHead() async throws {
    let host = try await RuleFixture()
    let path = "Retained · source.swift"
    let prefix = String(repeating: "let unchanged = 1\n", count: 6)
    try host.git.write(path, prefix + "// earlier\n")
    let first = try host.git.commit("refs/pull/2/head")
    host.snapshot.value.withLock { $0.head = first }
    let file = try await host.progressReader(path)
    _ = try await host.library.writeProgress(
        .init(target: file.target, action: .review),
        token: host.token,
    )

    try host.git.write(path, prefix + "let current = true\n")
    let second = try host.git.commit("refs/pull/2/head")
    host.snapshot.value.withLock { $0.head = second }
    await host.library.observePulls(now: .now.advanced(by: .seconds(120)))
    let changed = try await host.progressReader(path)
    let target = changed.target
    let patch = try await host.library.progressSyntax(target, part: 0, token: host.token)
    // The PR adds this file. Only the retained head has the old comment.
    #expect(patch.old.contains { $0.line == 7 && $0.kind == .comment })
    #expect(patch.new.contains { $0.line == 7 && $0.kind == .keyword })
    #expect((patch.old + patch.new).allSatisfy { (4 ... 7).contains($0.line) })
    await #expect(throws: Access.invalid) {
        try await host.library.progressSyntax(target, part: 1, token: host.token)
    }
    _ = try await host.library.writeProgress(
        .init(target: target, action: .review),
        token: host.token,
    )
    await #expect(throws: Access.stale) {
        try await host.library.progressSyntax(target, part: 0, token: host.token)
    }
    await host.library.shutdown()
}

@Test func progressFreshManifestRecordsWithdrawalButReadingOldPinsCannotWithdrawFiles(
) async throws {
    let host = try await RuleFixture()
    let first = try await host.progressReader()
    _ = try await host.library.writeProgress(
        .init(target: first.target, action: .review),
        token: host.token,
    )
    let original = host.snapshot.value.withLock { $0.head }
    try host.git.write("reader.txt", "old\n")
    let removed = try host.git.commit("refs/pull/2/head")
    host.snapshot.value.withLock { $0.head = removed }
    await host.library.observePulls(now: .now.advanced(by: .seconds(120)))
    let intermediate = try await host.library.pullReview(id: Fixture.id, token: host.token)
    #expect(!intermediate.diff.files.contains { $0.path == "reader.txt" })
    _ = try host.git.tree.git("update-ref", "refs/pull/2/head", original)
    host.snapshot.value.withLock { $0.head = original }
    await host.library.observePulls(now: .now.advanced(by: .seconds(120)))
    let returned = try await host.progressReader()
    #expect(returned.state == .remaining && returned.changed && !returned.preferComparison)
    _ = try await host.library.writeProgress(
        .init(target: returned.target, action: .review),
        token: host.token,
    )
    let old = PullDestination(
        id: Fixture.id,
        registration: intermediate.repository.registration,
        comparison: intermediate.diff.id,
        fileID: nil,
        side: nil,
        lines: nil,
    )
    _ = try await host.library.pinnedReview(old, token: host.token)
    await host.library.observePulls(now: .now.advanced(by: .seconds(120)))
    #expect(try await host.progressReader().state == .reviewed)
    await host.library.shutdown()
}

@Test func progressIdenticalRebaseSurvivesAndBaseOnlyChangesHaveTheirOwnDiff() async throws {
    let host = try await RuleFixture()
    let first = try await host.progressReader()
    _ = try await host.library.writeProgress(
        .init(target: first.target, action: .review),
        token: host.token,
    )
    try host.git.write("unrelated", "changes elsewhere")
    let rebased = try host.git.commit("refs/pull/2/head")
    host.snapshot.value.withLock { $0.head = rebased }
    await host.library.observePulls(now: .now.advanced(by: .seconds(120)))
    #expect(try await host.progressReader().state == .reviewed)
    await #expect(throws: Access.stale) {
        try await host.library.writeProgress(
            .init(target: first.target, action: .skip),
            token: host.token,
        )
    }
    let originalBase = host.snapshot.value.withLock { $0.base }
    _ = try host.git.tree.git("checkout", "-q", "--detach", originalBase)
    try host.git.write("reader.txt", "new base\n")
    let base = try host.git.commit("refs/heads/branch-1")
    try host.git.write("reader.txt", "new\n")
    let head = try host.git.commit("refs/pull/2/head")
    host.snapshot.value.withLock { $0.base = base; $0.head = head }
    await host.library.observePulls(now: .now.advanced(by: .seconds(120)))
    let changed = try await host.progressReader()
    #expect(changed.state == .remaining && changed.preferComparison)
    let difference = try await host.library.compareProgress(changed.target, token: host.token)
    #expect(difference.parts.count == 1)
    #expect(difference.parts[0].title.contains("Base side"))
    #expect(difference.parts[0].lines.contains { $0.text == "new base" })
    await host.library.shutdown()
}

@Test func progressRetentionKeepsUndoAndReportsMissingEvidenceOnRestart() async throws {
    let host = try await PlanProgress()
    let initial = try await host.row()
    _ = try await host.library.writeProgress(
        .init(target: initial.target, action: .review),
        token: host.token,
    )
    let storage = await host.library.progressStorage
    let path = try storage.url(digest(Data("# Example\n".utf8)))
    let orphan = try storage.keep(Data("temporary".utf8), key: "unused", title: "temporary")
    let orphanURL = try storage.url(orphan.hash)
    let now = Date()
    try await host.library.auditProgress(now: now)
    #expect(FileManager.default.fileExists(atPath: orphanURL.path))
    try await host.library.auditProgress(now: now.addingTimeInterval(31 * 86400))
    #expect(!FileManager.default.fileExists(atPath: orphanURL.path))
    #expect(FileManager.default.fileExists(atPath: path.path))
    try FileManager.default.removeItem(at: path)
    let reopened = try await host.restart()
    // Re-reading the same live bytes repairs storage, but cannot silently
    // recreate the decision after startup discovered an incomplete mark.
    let result = try await reopened.progress(host.live, token: host.token)
    #expect(result.files.first?.state == .remaining)
    let target = try #require(result.files.first?.target)
    _ = try await reopened.writeProgress(.init(target: target, action: .review), token: host.token)
    #expect(try await reopened.progress(host.live, token: host.token).files.first?
        .state == .reviewed)
    await reopened.shutdown()
}

@Test func progressConcurrentChoicesOnlyAcceptOneAndResetFencesDelayedReplay() async throws {
    let host = try await PlanProgress()
    let row = try await host.row()
    let library = host.library
    let token = host.token
    let review = ProgressWrite(target: row.target, action: .review)
    let skip = ProgressWrite(target: row.target, action: .skip)
    async let left = try? library.writeProgress(review, token: token)
    async let right = try? library.writeProgress(skip, token: token)
    let results = await [left, right].compactMap(\.self)
    #expect(results.count == 1)
    let receipt = try #require(results.first)
    let current = try await host.row()
    _ = try await library.writeProgress(.init(target: current.target, action: .reset), token: token)
    #expect(try await library
        .writeProgress(receipt.id == review.id ? review : skip, token: token) == receipt)
    let reset = try await host.row()
    #expect(reset.state == .remaining && !reset.changed)
    #expect(reset.target.generation != row.target.generation)
    await library.shutdown()
}
