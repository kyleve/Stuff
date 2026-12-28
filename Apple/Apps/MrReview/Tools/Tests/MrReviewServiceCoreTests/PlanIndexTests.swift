import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

private let emptyCatalog = GitHubPulls { _ in
    Fixture.response(",\"pullRequests\":\(Fixture.page("", more: false, total: 0))")
}

@Test func planInventoryIncludesReviewFocusBeforeOpeningContent() async throws {
    let fixture = try await CatalogFixture(github: emptyCatalog)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let page = fixture.checkout.appending(path: "Plans/\(Fixture.series)/README.md")
    try Data(
        "# Example\n\n## Review focus\n\n- > Check the queue.\n\n## Scope\n\nCheck the queue.\n"
            .utf8,
    )
    .write(to: page)
    let changes = try await fixture.library.changes(token: fixture.token, since: nil)
    let details = try #require(changes.reviews.first?.details)
    #expect(details.focusCount == 1)
    #expect(details.focus.first?.contains("queue") == true)
    #expect(details.openThreads == 0)
    #expect(details.pages > 0)
}

@Test func planFocusPreviewEndsAtACompleteUTF8Scalar() async throws {
    let fixture = try await CatalogFixture(github: emptyCatalog)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let page = fixture.checkout.appending(path: "Plans/\(Fixture.series)/README.md")
    let reason = String(repeating: "確認", count: 50)
    try Data("# Example\n\n## Review focus\n\n- \(reason)\n".utf8).write(to: page)
    let changes = try await fixture.library.changes(token: fixture.token, since: nil)
    let preview = try #require(changes.reviews.first?.details?.focus.first)
    #expect(preview.utf8.count <= 160)
    #expect(preview.hasSuffix("…"))
    #expect(reason.hasPrefix(preview.dropLast()))
    await fixture.library.shutdown()
}

@Test func warmHomeAndSyncShareTheVerifiedPlanUntilRefresh() async throws {
    let fixture = try await CatalogFixture(github: emptyCatalog)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let before = try await library.changes(token: token, since: nil, refresh: false)
    let page = fixture.checkout.appending(path: "Plans/\(Fixture.series)/README.md")
    let modified = try #require(page.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate)
    try Data("# Revised\n".utf8).write(to: page)
    try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: page.path)

    let warm = try await library.inbox(.read(after: nil), token: token)
    #expect(warm.rows.contains { $0.title == "Example" })
    let unchanged = try await library.changes(token: token, since: before.cursor, refresh: false)
    #expect(unchanged.reviews.isEmpty)
    let updated = try await library.changes(token: token, since: before.cursor)
    #expect(updated.reviews.map(\.title) == ["Revised"])
    let home = try await library.inbox(.read(after: nil), token: token)
    #expect(home.rows.contains { $0.title == "Revised" && $0.section == .saved })

    // Committing the same bytes removes the local-work reason without
    // changing a single review digest. Home still needs a wakeup.
    let previous = await library.planIndex
    let versions = try await library.versions(token: token)
    let tree = ReviewTree(checkout: fixture.checkout, series: Fixture.series)
    _ = try tree.git("add", "Plans")
    _ = try tree.git(
        "-c",
        "user.name=Reader",
        "-c",
        "user.email=reader@example.org",
        "-c",
        "commit.gpgsign=false",
        "-c",
        "core.hooksPath=/dev/null",
        "commit",
        "-m",
        "Save the reviewed plan",
    )
    try await library.reconcilePlans()
    let current = await library.planIndex
    let committed = try await library.versions(token: token)
    #expect(committed.inbox != versions.inbox)
    #expect(committed.plans == versions.plans)
    #expect(committed.pulls == versions.pulls)
    #expect(current.inventory == previous.inventory)
    #expect(current.homeChanged(from: previous))
    let clean = try await library.inbox(.read(after: nil), token: token)
    #expect(!clean.rows.contains { $0.section == .saved })
    try await library.reconcilePlans()
    #expect(await !library.planIndex.homeChanged(from: current))
    await library.shutdown()
}

enum DuringPlanScan: CaseIterable {
    case revoke
    case ownerRefresh
    case replaceSeries
}

@Test(arguments: DuringPlanScan.allCases)
func aSlowScanLeavesReadsResponsiveAndCannotRestoreOldAuthority(
    change: DuringPlanScan,
) async throws {
    let (started, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    let pause = Mutex(false)
    let diagnostics = Diagnostics { event, _ in
        guard event == .indexed, pause.withLock({ $0 }) else { return }
        signal.yield()
        signal.finish()
        #expect(release.wait(timeout: .now() + 20) == .success)
    }
    let fixture = try await CatalogFixture(github: emptyCatalog, diagnostics: diagnostics)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let directory = fixture.checkout.appending(path: "Plans/\(Fixture.series)")
    let page = directory.appending(path: "README.md")
    try Data("# In flight\n".utf8).write(to: page)
    pause.withLock { $0 = true }
    let pending = Task { try await library.changes(token: token, since: nil) }
    defer { release.signal() }
    for await _ in started {
        break
    }
    let warm = try await library.changes(token: token, since: nil, refresh: false)
    #expect(warm.reviews.first?.title == "Example")
    let home = try await library.inbox(.read(after: nil), token: token)
    #expect(home.rows.contains { $0.title == "Example" })

    switch change {
        case .revoke:
            let grant = try await library.authorize(token)
            _ = try await library.perform(.revoke(grant.id))
            release.signal()
            await #expect(throws: Access.revoked) { try await pending.value }
            await #expect(throws: Access.revoked) {
                try await library.changes(token: token, since: nil, refresh: false)
            }
        case .ownerRefresh:
            try Data("# Newer\n".utf8).write(to: page)
            try await library.refresh()
            release.signal()
            #expect(try await pending.value.reviews.first?.title == "Newer")
        case .replaceSeries:
            try FileManager.default.moveItem(at: directory, to: fixture.root.appending(path: "old"))
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: false,
            )
            try Data("# Replacement\n".utf8).write(to: page)
            pause.withLock { $0 = false }
            release.signal()
            await #expect(throws: Access.stale) { try await pending.value }
            let next = try await library.changes(token: token, since: nil, refresh: false)
            #expect(next.reviews.first?.title == "Replacement")
            #expect(next.reviews.first?.id != warm.reviews.first?.id)
    }
    await library.shutdown()
}

@Test func successfulDiscussionPollingAloneDoesNotWakeReaders() {
    let scope = CodeScope(
        repository: Fixture.enabled.source,
        viewerID: "owner",
        id: Fixture.id,
        pullNodeID: "node",
        baseRef: "main",
        base: "a",
        head: "b",
        state: "OPEN",
        changedFiles: 1,
    )
    func checked(_ date: Date) -> InboxDetail {
        InboxDetail(
            feedback: CodeFeedback(
                scope: scope,
                threads: [],
                reviews: [],
                conversation: [],
                refreshed: date,
            ),
            membershipChecked: date,
            checked: date,
        )
    }
    let previous = checked(.distantPast)
    var next = checked(.now)
    #expect(next.matchesContent(of: previous))
    next.failed = .now
    #expect(!next.matchesContent(of: previous))
    #expect(!previous.matchesContent(of: next))
}

@Test func planAlertRechecksAfterWaitingForTheRepositoryCatalog() async throws {
    let (started, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    let fixture = try await CatalogFixture(github: GitHubPulls { args in
        if args.contains(where: { $0.contains("pullRequests(") }) {
            signal.yield()
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
            return Fixture.response(",\"pullRequests\":\(Fixture.page("", more: false, total: 0))")
        }
        return Fixture.response()
    })
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    _ = try await library.perform(.catalog(.retire(Fixture.repository)))
    let home = try await library.inbox(.read(after: nil), token: token)
    let row = try #require(home.rows.first { $0.section == .ready })
    let reminder = InboxChange(
        rowID: row.id,
        version: row.version,
        expected: nil,
        due: .distantPast,
    )
    let saved = try await library.inbox(.save(reminder), token: token)
    let alert = try #require(saved.rows.first { $0.id == row.id }?.alert)

    _ = try await library.perform(.catalog(.enable(Fixture.repository)))
    let check = Task { try await library.verifyAlert(alert.id, token: token) }
    defer { release.signal() }
    for await _ in started {
        break
    }
    let page = fixture.checkout.appending(path: "Plans/\(Fixture.series)/README.md")
    try Data("# Changed while checking GitHub\n".utf8).write(to: page)
    release.signal()
    await #expect(throws: Access.stale) { try await check.value }
    await library.shutdown()
}
