import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ComparisonTests {
    private func content(
        _ lines: [String],
        digest: String = "first",
        focus: Int? = nil,
    ) -> ReviewContent {
        let blocks = lines.enumerated().map { index, line in
            ReviewBlock(
                id: String(index),
                kind: line == "image" ? .figure : .paragraph,
                source: line,
                line: index + 1,
                endLine: index + 1,
                assetID: line == "image" ? "image" : nil,
            )
        }
        let page = ReviewDocument(id: "page", path: "README.md", title: "Page", blocks: blocks)
        let notes = focus.map { [ReviewFocus(
            id: digest,
            reason: digest,
            pageID: page.id,
            blockIDs: [String($0)],
        )] } ?? []
        let asset = ReviewAsset(
            id: "image",
            path: "state.svg",
            digest: digest,
            mediaType: "image/svg+xml",
            byteCount: 4,
        )
        return ReviewContent(digest: digest, pages: [page], focus: notes, assets: [asset])
    }

    @Test func sourceChangesUseOriginalCoordinatesAndByteSpelling() {
        let diff = ReviewComparison.sourceChanges(
            earlier: "same\ncaf\u{e9}\nend",
            later: "same\ncafe\u{301}\nextra\nend",
        )
        #expect(diff.contains("−2,1 +2,2"))
        #expect(diff.contains("− café"))
        #expect(diff.contains("+ extra"))
        #expect(!diff.contains("same"))
    }

    @Test func samePathImageAndRetiredFocus() {
        let old = content(["start", "image", "end"], focus: 1)
        let new = content(["start", "image", "end"], digest: "second", focus: 2)
        let runs = ReviewComparison(before: old, after: new, pageID: "page").runs
        #expect(runs.map(\.changed) == [false, true, false])
        #expect(runs.map(\.marked) == [false, true, true])
        #expect(runs[1].earlierFocus.map(\.reason) == ["first"])
        #expect(runs[2].laterFocus.map(\.reason) == ["second"])
    }

    @Test func spanningQuestionsAppearOncePerRunAndSideInPassageOrder() {
        let old = content(["old A", "old B", "same"])
        let new = content(["new A", "new B", "same"])
        let before = ReviewContent(digest: "old", pages: old.pages, focus: [
            .init(id: "overlap", reason: "Check this", pageID: "page", blockIDs: ["1"]),
            .init(id: "span", reason: "Check this", pageID: "page", blockIDs: ["0", "1", "2"]),
        ], assets: [])
        let after = ReviewContent(digest: "new", pages: new.pages, focus: [
            .init(id: "span", reason: "Changed question", pageID: "page", blockIDs: ["0", "1"]),
        ], assets: [])
        let runs = ReviewComparison(before: before, after: after, pageID: "page").runs
        #expect(runs.map(\.marked) == [true, true])
        #expect(runs[0].earlierFocus.map(\.id) == ["span", "overlap"])
        #expect(runs[0].laterFocus.map(\.reason) == ["Changed question"])
        #expect(runs[1].earlierFocus.map(\.id) == ["span"])
        #expect(runs[1].laterFocus.isEmpty)
    }

    @Test func insertedAndDeletedPassagesKeepOriginalContext() {
        let old = content(["start", "gone", "kept", "old", "end"], focus: 3)
        let new = content(["start", "kept", "new", "more", "end"])
        let runs = ReviewComparison(before: old, after: new, pageID: "page").runs
        #expect(runs.map(\.changed) == [false, true, false, true, false])
        #expect(runs[1].later.isEmpty)
        #expect(runs[3].marked)
        #expect(runs[3].later.map(\.block.source) == ["new", "more"])
    }

    @Test func removedPageAndLargeRewriteRetainEveryBlock() {
        let old = content(["start"] + Array(repeating: "a", count: 2000) + ["end"])
        let new = content(["start"] + Array(repeating: "b", count: 2000) + ["end"])
        let runs = ReviewComparison(before: old, after: new, pageID: "page").runs
        #expect(runs.map(\.changed) == [false, true, false])
        #expect(runs.flatMap(\.earlier).map(\.block) == old.pages[0].blocks)
        #expect(runs.flatMap(\.later).map(\.block) == new.pages[0].blocks)
        let empty = ReviewContent(digest: "deleted", pages: [], focus: [], assets: [])
        let removed = ReviewComparison(before: old, after: empty, pageID: "page")
        #expect(removed.later == nil)
        #expect(removed.runs.first?.earlier.count == 2002)
        #expect(ReviewComparison(before: empty, after: old, pageID: "page").earlier == nil)
    }
}
