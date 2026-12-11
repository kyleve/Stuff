import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct PassageTests {
    private func fixture(unplacedOnly: Bool = false) -> ReaderState {
        let paragraphs = (1 ... 6).map { i in
            ReviewBlock(
                id: "p\(i)",
                kind: .paragraph,
                source: "Paragraph \(i)",
                line: i,
                endLine: i,
                anchor: "section-\(i)",
            )
        }
        let page = ReviewDocument(id: "a", path: "nested/a.md", title: "Plan", blocks: paragraphs)
        let other = ReviewDocument(id: "b", path: "second page.md", title: "More", blocks: [
            .init(
                id: "h",
                kind: .heading,
                source: "## Heading",
                line: 1,
                endLine: 1,
                level: 2,
                anchor: "heading",
            ),
            .init(id: "b1", kind: .paragraph, source: "More", line: 3, endLine: 3),
        ])
        let placed = [
            ReviewFocus(id: "first", reason: "Check", pageID: "a", blockIDs: ["p2"]),
            ReviewFocus(id: "overlap", reason: "Also", pageID: "a", blockIDs: ["p2", "p5"]),
            ReviewFocus(id: "next", reason: "Across pages", pageID: "b", blockIDs: ["b1"]),
        ]
        let missing = ReviewFocus(
            id: "lost",
            reason: "Moved",
            pageID: nil,
            blockIDs: [],
            issue: "Missing",
        )
        return ReaderState(
            content: .init(
                digest: "d",
                pages: [page, other],
                focus: (unplacedOnly ? [] : placed) + [missing],
                assets: [],
            ),
            page: page,
        )
    }

    @Test func foldingAndExpandingRecoverTheOriginalPassageInsideALongGap() {
        let reader = fixture()
        reader.top = "p4"
        reader.toggleFocus()
        #expect(reader.top == "p3")
        reader.toggleFocus()
        #expect(reader.top == "p4")
        reader.toggleFocus()
        reader.expand("p3")
        #expect(reader.top == "p4")
        reader.top = "p5"
        reader.toggleFocus()
        #expect(reader.top == "p5")
    }

    @Test func overlappingMarksShareContentAndGapsRevealOneRunAtATime() {
        let reader = fixture()
        reader.toggleFocus()
        #expect(reader.rows.map(\.omitted) == [["p1"], [], ["p3", "p4"], [], ["p6"]])
        #expect(reader.rows[1].starts.map(\.number) == [1, 2])
        reader.open(page: "a", section: "section-4")
        #expect(reader.top == "p4")
        #expect(reader.rows.filter { !$0.omitted.isEmpty }.map(\.id) == ["p1", "p6"])
        reader.toggleFocus()
        #expect(reader.top == "p4")
        #expect(reader.rows.count == 6)
    }

    @Test func focusCrossesPagesRetainingAncestorsAndReturningToTheSamePassage() {
        let reader = fixture()
        reader.toggleFocus()
        reader.step(1)
        #expect(reader.top == "p2")
        reader.step(-1)
        #expect(reader.position == Passage(page: "b", block: "b1"))
        #expect(reader.rows.map(\.id) == ["h", "b1"])
        reader.back()
        #expect(reader.position == Passage(page: "a", block: "p2"))
    }

    @Test func unplacedNotesKeepTheFullPlanReadable() {
        let reader = fixture(unplacedOnly: true)
        reader.toggleFocus()
        #expect(!reader.focusOnly)
        #expect(reader.rows.count == 6)
        #expect(reader.marks.first?.item.issue == "Missing")
    }

    @Test func planWebLinksOpenOnlyExplicitHTTPSDestinations() throws {
        let reader = fixture()
        let url = try #require(URL(string: "https://example.com/read#setup"))
        guard case let .web(destination) = PlanLinkTarget.resolve(
            url,
            from: reader.page,
            in: reader.content,
        ) else {
            Issue.record("Expected a web destination")
            return
        }
        #expect(destination == url)
        for address in [
            "file:///notes.md",
            "//example.com/read",
            "https://user@example.com/read",
            "../../outside.md",
        ] {
            let link = try #require(URL(string: address))
            guard case .unavailable = PlanLinkTarget.resolve(
                link,
                from: reader.page,
                in: reader.content,
            ) else {
                Issue.record("Unexpected plan destination for \(address)")
                continue
            }
        }
    }

    @Test func linksResolveIncludedPathsOnlyAndWindowsStayIndependent() throws {
        let one = fixture()
        let two = fixture()
        try one.follow(#require(URL(string: "../second%20page.md#heading")))
        #expect(one.position == Passage(page: "b", block: "h"))
        #expect(two.page.id == "a")
        try two.follow(#require(URL(string: "file:///second%20page.md")))
        #expect(two.page.id == "a")
        #expect(two.message != nil)
        two.message = nil
        try two.follow(#require(URL(string: "%2E%2E/../second%20page.md")))
        #expect(two.page.id == "a")
        #expect(two.message != nil)
    }
}
