import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct PullVersionChangesTests {
    private let sample = PullRuleExample().review

    private func diff(_ head: String, _ files: [PullFile]) -> PullDiff {
        .init(id: head, base: "base", mergeBase: "base", head: head, files: files)
    }

    private func reader(_ diff: PullDiff, documents: PullDocumentService? = nil) -> PullReader {
        PullReader(.init(
            repository: sample.repository,
            metadata: sample.metadata,
            diff: diff,
            focus: [],
            plans: [],
            archives: [],
        ), documents: documents)
    }

    private func file(
        _ id: String,
        _ status: String,
        _ old: PullBlob?,
        _ new: PullBlob?,
    ) -> PullFile {
        .init(id: id, status: status, old: old, new: new, additions: nil, deletions: nil)
    }

    @Test func reportsEachChangeOnceInDiffOrderThenWithdrawals() {
        let script = PullBlob(path: "build", mode: "100644", oid: "script")
        let page = PullBlob(path: "Guide.md", mode: "100644", oid: "text")
        let image = PullBlob(path: "Preview.png", mode: "100644", oid: "image")
        let previous = diff("first", [
            file("guide", "M", page, .init(path: page.path, mode: page.mode, oid: "edited")),
            file("image", "A", nil, image),
            file("script", "A", nil, script),
        ])
        let current = diff("second", [
            file("copy", "C", page, .init(path: "Example.md", mode: page.mode, oid: page.oid)),
            file("rename", "R", page, .init(path: "Help.md", mode: page.mode, oid: page.oid)),
            file("runnable", "A", nil, .init(path: script.path, mode: "100755", oid: script.oid)),
            file("deleted", "D", .init(path: "Old.swift", mode: "100644", oid: "unused"), nil),
        ])

        #expect(PullVersionChanges(from: previous, to: current).files == [
            .init(path: "Example.md", previousID: nil),
            .init(path: "Help.md", previousID: "guide"),
            .init(path: "build", previousID: "script"),
            .init(path: "Old.swift", previousID: nil),
            .init(path: "Preview.png", previousID: "image"),
        ])
    }

    @Test func opaqueNamesCannotStealAnotherFilesMatch() {
        let first = PullBlob(path: "a", mode: "100644", oid: "same", rawPath: Data([0xFF]))
        let other = PullBlob(path: "a", mode: "100644", oid: "same")
        let previous = diff(
            "first",
            [file("bytes", "A", nil, first), file("text", "A", nil, other)],
        )
        let current = diff("second", [file("kept", "A", nil, first)])

        #expect(PullVersionChanges(from: previous, to: current).files == [
            .init(path: "a", previousID: "text"),
        ])
        let before = reader(previous)
        before.top = .init(file: "text")
        let after = reader(current)
        after.continueReading(from: before)
        #expect(after.target == nil)
        #expect(after.scroll == nil)
    }

    @Test func anIdenticalPatchAfterRebaseRestoresTheLineWithNewHandles() {
        let example = PullRuleExample()
        let original = example.file
        let updated = file("fresh", original.status, original.old, original.new)
        let before = reader(diff("first", [original]))
        before.display(example.patch)
        before.top = .init(file: original.id, side: .new, line: 10)
        let after = reader(diff("second", [updated]))
        #expect(PullVersionChanges(from: before.review.diff, to: after.review.diff).files.isEmpty)

        after.continueReading(from: before)
        #expect(after.target == after.destination(updated.id, side: .new, lines: 10 ... 10))
        after.display(.init(file: updated, lines: example.patch.lines, issue: nil))
        #expect(after.scroll?.position == PullPosition(file: updated.id, side: .new, line: 10))
        #expect(!after.canGoBack)
    }

    @Test func unchangedMarkdownRestoresTheExactBlockWhenTwoStartOnTheSameLine() async {
        let blob = PullBlob(path: "Plan.md", mode: "100644", oid: "guide")
        let page = ReviewDocument(id: "guide", path: blob.path, title: "Plan", blocks: [
            .init(id: "body", kind: .paragraph, source: "See ![map](map.png)", line: 1, endLine: 1),
            .init(id: "map", kind: .figure, source: "![map](map.png)", line: 1, endLine: 1),
        ])
        let documents = PullDocumentService(
            page: { _, _ in .init(page: page, source: "", links: [:], assets: [:]) },
            asset: { _, _, _ in throw URLError(.unsupportedURL) },
        )
        let before = reader(diff("first", [file("old", "A", nil, blob)]), documents: documents)
        await before.readDocument(before.sections[0])
        before.top = .init(file: "old", side: .new, line: 1, ordinal: -4, blockID: "body")
        let after = reader(diff("second", [file("new", "A", nil, blob)]), documents: documents)

        after.continueReading(from: before)
        await after.readDocument(after.sections[0])
        #expect(after.scroll?.position.blockID == "body")
        #expect(!after.canGoBack)
    }

    @Test func changedBaseOrRenameStartsAtTheFileHeader() {
        let example = PullRuleExample()
        let original = example.file
        let before = reader(diff("first", [original]))
        before.display(example.patch)
        before.top = .init(file: original.id, side: .new, line: 10)

        for updated in [
            file(
                "base",
                "M",
                .init(path: original.path, mode: "100644", oid: "other"),
                original.new,
            ),
            file(
                "rename",
                "R",
                original.old,
                .init(path: "Other.resolved", mode: "100644", oid: "new"),
            ),
        ] {
            let after = reader(diff("second", [updated]))
            let changes = PullVersionChanges(from: before.review.diff, to: after.review.diff)
            #expect(changes.files == [.init(path: updated.path, previousID: original.id)])
            after.continueReading(from: before)
            #expect(after.target == after.destination(updated.id))
            #expect(after.scroll?.position == PullPosition(file: updated.id))
            #expect(!after.canGoBack)
        }
    }
}
