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

    @Test func focusUsesItsOwnSourceLineAndPageForMarkdown() throws {
        let source = ReviewDocument(id: "index", path: "nested/README.md", title: "Plan", blocks: [
            .init(id: "items", kind: .list, source: """
            - [Check](wrong.md) the **saved** copy before `send()` ~~again~~
            - [Check](../reader.md#draft) the **saved** copy before `send()` ~~again~~
            - [Another](wrong.md) question
            """, line: 7, endLine: 9),
        ])
        let page = ReviewDocument(id: "page", path: "reader.md", title: "Reader", blocks: [])
        func note(_ line: Int) -> ReviewFocus {
            ReviewFocus(
                id: "note-\(line)",
                reason: "Check the saved copy before `send()` ~again~",
                pageID: page.id,
                blockIDs: ["draft"],
                sourcePageID: source.id,
                sourceLine: line,
            )
        }
        let content = ReviewContent(
            digest: "plan",
            pages: [source, page],
            focus: [note(8), note(9)],
            assets: [],
        )
        let index = PlanFocusIndex(content)
        let match = try #require(index[note(8)])
        #expect(match.text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        #expect(match.text.runs.contains { $0.inlinePresentationIntent == .code })
        #expect(match.text.runs.contains { $0.inlinePresentationIntent == .strikethrough })
        let link = try #require(match.text.runs.compactMap(\.link).first)
        guard case let .page(destination, section) = PlanLinkTarget.resolve(
            link,
            from: match.page,
            in: content,
        ) else {
            Issue.record("Expected the link relative to the source page")
            return
        }
        #expect(destination.id == page.id)
        #expect(section == "draft")
        #expect(index[note(9)] == nil)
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
