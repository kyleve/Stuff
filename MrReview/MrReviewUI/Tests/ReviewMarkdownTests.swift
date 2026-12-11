import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

struct ReviewMarkdownTests {
    @Test func preservesBlockStructureAndInlineFormatting() {
        let page = ReviewMarkdown("""
        ## Read **this**

        Consult [the guide][guide] and `refresh()`.

        > Keep *existing* notes.

        1. Check
           - Nested
        2. Publish

        ```swift
        let marker = "**literal**"
        ```

        [guide]: https://example.org/guide
        """)
        #expect(page.transformed)
        #expect(page.blocks.count == 7)
        guard page.blocks.count == 7,
              case let .heading(2, title) = page.blocks[0],
              case let .paragraph(body, false) = page.blocks[1],
              case let .paragraph(quote, true) = page.blocks[2],
              case let .paragraph(one, false) = page.blocks[3],
              case let .paragraph(nested, false) = page.blocks[4],
              case let .paragraph(two, false) = page.blocks[5],
              case let .code(code) = page.blocks[6]
        else {
            Issue
                .record("Expected a heading, linked paragraph, quote, nested list and fenced code.")
            return
        }
        #expect(String(title.characters) == "Read this")
        #expect(title.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        #expect(body.runs.contains { $0.link?.absoluteString == "https://example.org/guide" })
        #expect(body.runs.contains { $0.inlinePresentationIntent == .code })
        #expect(quote.runs.contains { $0.inlinePresentationIntent == .emphasized })
        #expect(String(one.characters) == "1. Check")
        #expect(String(nested.characters) == "    • Nested")
        #expect(String(two.characters) == "2. Publish")
        #expect(code.contains("**literal**"))
        #expect(String(page.excerpt.characters)
            .hasPrefix("Read this\nConsult the guide and refresh()."))
    }

    @Test func sparseTableKeepsColumnsAndStopsBeforeFollowingParagraph() {
        let page = ReviewMarkdown("""
        | File | Before | After |
        | --- | --- | --- |
        | README | | **Added** |

        Next paragraph.
        """)
        guard page.blocks.count == 2,
              case let .table(rows) = page.blocks.first,
              case .paragraph = page.blocks.last
        else {
            Issue.record("Expected a table followed by the paragraph.")
            return
        }
        #expect(rows.map { $0.map { String($0.characters) } } == [
            ["File", "Before", "After"],
            ["README", "", "Added"],
        ])
        #expect(rows.last?.last?.inlinePresentationIntent == .stronglyEmphasized)
    }

    @Test func aScreenshotWithoutAltTextStillHasAVisibleLabel() {
        let page = ReviewMarkdown("- ![](https://example.org/shot.png)")
        #expect(String(page.excerpt.characters) == "• Image")
        #expect(page.excerpt.runs.allSatisfy { $0.imageURL == nil })
        let patch = PullProse.Passage(markdown: "![](shot.png)", resolve: { _ in nil })
        #expect(String(patch.text.characters) == "Image (shot.png)")
    }

    @Test func planHeadingsKeepOriginalTargetsAndInlineStyles() {
        let heading = ReviewBlock(
            id: "archived-heading",
            kind: .heading,
            source: "Read [the guide](../Guide.md#setup) and *notes*\n---",
            line: 9,
            endLine: 10,
            level: 2,
            anchor: "read-the-guide-and-notes",
            text: "Read the guide and notes",
        )
        let text = heading.formattedHeading
        #expect(String(text.characters) == "Read the guide and notes")
        #expect(text.runs.contains { $0.link?.relativeString == "../Guide.md#setup" })
        #expect(text.runs.contains { $0.inlinePresentationIntent == .emphasized })
    }

    @MainActor @Test func planTableKeepsRelativeLinksAndDisplaysImagesAsDescriptions() {
        let table = MarkdownTable(source: """
        | Docs | Diagram |
        | --- | --- |
        | [Setup](Guide.md#setup) | ![Figure](https://example.org/figure.png) |
        """)
        #expect(table.rows.count == 2)
        #expect(table.rows.last?.first?.runs
            .compactMap { $0.link?.relativeString } == ["Guide.md#setup"])
        #expect(table.rows.last?.last?.characters.elementsEqual("Figure") == true)
        #expect(table.rows.last?.last?.runs.allSatisfy { $0.imageURL == nil } == true)
    }

    @Test func pullDescriptionAndCommentLinksUseTheDisplayedRevision() {
        let id = PullID(repository: "sample/Books", number: 24)
        let page = ReviewMarkdown("""
        Read [the guide](Docs/Guide.md#notes), [this discussion](#discussion),
        and https://example.org/guide. `https://example.org/code` is code.
        [Outside](../other) ![Figure](https://example.org/figure.png)
        """, links: .pull(id, revision: "abc123"))
        #expect(page.excerpt.runs.compactMap { $0.link?.absoluteString } == [
            "https://github.com/sample/Books/blob/abc123/Docs/Guide.md#notes",
            "https://github.com/sample/Books/pull/24#discussion",
            "https://example.org/guide",
        ])
        #expect(page.excerpt.runs.allSatisfy { $0.imageURL == nil })
    }

    @Test func selectableAnswerKeepsTheWholeMessageAndInlineStylesAcrossBlocks() {
        let page = ReviewMarkdown("""
        ## Inspect `receipt`

        - First
        - Second
        - Third

        Read [the guide](https://example.org/guide).
        """)
        let full = page.linearText()
        #expect(String(full.characters) ==
            "Inspect receipt\n• First\n• Second\n• Third\nRead the guide.")
        #expect(full.runs.contains { $0.inlinePresentationIntent == [.stronglyEmphasized, .code] })
        #expect(full.runs.compactMap { $0.link?.absoluteString } == ["https://example.org/guide"])
        #expect(page.excerpt.runs.allSatisfy { $0.link == nil })
    }

    @Test func linksCannotInvokeCommandsOrFetchEmbeddedImages() {
        let page = ReviewMarkdown("""
        [App](mrreview://open) [Local](file:///private/file) [Script](javascript:alert) \
        [Credentials](https://name@example.org) [Relative](README.md) \
        ![Diagram](https://example.org/a.png) [Read](https://example.org/page)
        """)
        let text = page.excerpt
        #expect(String(text.characters) == "App Local Script Credentials Relative Diagram Read")
        #expect(text.runs.compactMap { $0.imageURL }.isEmpty)
        #expect(text.runs.compactMap { $0.link?.absoluteString } == ["https://example.org/page"])
    }
}
