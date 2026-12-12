import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

@Test func personalFolderOffersEachMarkedComparisonAndReadsItsExactHeadTrees() async throws {
    let host = try await RuleFixture()
    let folder = "Where/Specifications/History"
    let first = folder + "/First.tla"
    let second = folder + "/Second.tla"
    let dir = host.git.tree.checkout.appending(path: folder)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    func push(_ n: Int) throws -> String {
        try host.git.write(first, "---- MODULE First ----\nInit == \(n)\n====\n")
        try host.git.write(second, "---- MODULE Second ----\nInit == \(n)\n====\n")
        let commit = try host.git.commit("refs/pull/2/head")
        host.snapshot.value.withLock { $0.head = commit }
        return commit
    }
    func destination() async throws -> PullDestination {
        let review = try await host.library.pullReview(
            id: Fixture.id,
            token: host.token,
            fresh: true,
        )
        return .init(
            id: Fixture.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: nil,
            side: nil,
            lines: nil,
        )
    }
    func row(_ pin: PullDestination, _ path: String) async throws -> ProgressFile {
        let values = try await host.library.progress(.pull(pin), token: host.token)
        return try #require(values.files.first { $0.path == path })
    }
    _ = try push(1)
    let a = try await destination()
    try await host.library.setProtocolViewer(a, enabled: true, token: host.token)
    let firstMark = try await row(a, first)
    _ = try await host.library.writeProgress(
        .init(target: firstMark.target, action: .review),
        token: host.token,
    )

    let middle = try push(2)
    let b = try await destination()
    let secondMark = try await row(b, second)
    _ = try await host.library.writeProgress(
        .init(target: secondMark.target, action: .review),
        token: host.token,
    )

    let head = try push(3)
    let c = try await destination()
    let selected = try await row(c, first)
    let options = try await host.library.progressViewerOptions(selected.target, token: host.token)
    let folders = options.choices.filter { $0.target.kind == .folder }
    #expect(Set(folders.map(\.baseline)) == [a.comparison, b.comparison])
    #expect(folders.allSatisfy { $0.files == 1 })
    let choice = try #require(folders.first { $0.baseline == b.comparison })
    let view = try await host.library.progressViewer(
        selected.target,
        choiceID: choice.id,
        side: .new,
        token: host.token,
    )
    #expect(view.old?.revision == middle)
    #expect(view.new?.revision == head)
    #expect(view.old?.nodes.contains { $0.detail.contains("Init == 2") } == true)
    #expect(view.new?.nodes.contains { $0.detail.contains("Init == 3") } == true)
    #expect(view.sources.allSatisfy { $0.fileID == nil })

    // A later decision supersedes the generation even if its path still matches.
    _ = try await host.library.writeProgress(
        .init(target: selected.target, action: .review),
        token: host.token,
    )
    await #expect(throws: Access.stale) {
        try await host.library.progressViewer(
            selected.target,
            choiceID: choice.id,
            side: .new,
            token: host.token,
        )
    }
}

@Test func legacyFileMarkKeepsItsTextComparisonAndExplainsMissingModelInputs() throws {
    let old = PullDestination(
        id: .init(repository: "owner/repo", number: 1),
        registration: UUID(),
        comparison: "old",
        fileID: nil,
        side: nil,
        lines: nil,
    )
    let current = PullDestination(
        id: old.id,
        registration: old.registration,
        comparison: "current",
        fileID: nil,
        side: nil,
        lines: nil,
    )
    func item(_ fingerprint: String) -> ProgressItem {
        .init(
            key: "same",
            id: "file",
            path: "model.tla",
            fingerprint: fingerprint,
            label: fingerprint,
            issue: nil,
            page: nil,
        )
    }
    let oldItem = item("before")
    let legacy = FileReview.Mark(state: .reviewed, item: oldItem, evidence: [])
    let restored = try JSONDecoder().decode(
        FileReview.Mark.self,
        from: JSONEncoder().encode(legacy),
    )
    #expect(restored.pullComparison == nil)
    var review = FileReview()
    let newInventory = ProgressInventory(
        review: .pull(current),
        files: [item("after")],
        summary: nil,
        planDigest: nil,
    )
    review.observe(newInventory)
    review.entries["same"]?.decision.mark = restored
    let projection = ProgressView(displayed: newInventory, latest: newInventory, current: true)
    let rows = projection.rows(review, missing: [])
    let target = try #require(rows.first?.1)
    #expect(target.canCompare)
    let viewers = PullViewerIndex(targets: [.init(
        id: "viewer",
        viewer: "tla",
        kind: .file,
        path: "model.tla",
        rule: "Protocol",
        fileIDs: ["file"],
    )], warnings: [])
    let options = try review.viewerOptions(target: target.target, rows: rows, viewers: viewers)
    #expect(options.choices.isEmpty)
    #expect(options.issue?.contains("retained file contents only") == true)
}
