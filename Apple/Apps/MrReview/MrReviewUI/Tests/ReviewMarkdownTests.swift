import Foundation
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

struct ReviewMarkdownTests {
    @MainActor @Test func descriptionOpensInFullAndKeepsAnExplicitCollapseAfterLoading(
    ) async throws {
        let sample = MarkdownPatchExample.review
        let metadata = PullMetadata(
            summary: sample.metadata.summary,
            body: "## First paragraph\n\nKeep this text.\n\nLast paragraph.",
            stack: [],
            issue: nil,
        )
        let review = PullReview(
            repository: sample.repository,
            metadata: metadata,
            diff: sample.diff,
            focus: [],
            plans: [],
        )
        let state = ReviewProseState()
        let preview = PullPreviewSummary(
            metadata: metadata,
            descriptionState: state,
            mergeBase: review.diff.mergeBase,
            loaded: 1,
            total: 2,
            file: nil,
            excerpt: nil,
            failure: nil,
            retry: {},
        )
        let host = UIHostingController(rootView: preview.reviewRoot())
        try await show(host) { host in
            try await waitForHostedState(
                "Show all description blocks while loading",
                in: host.view,
            ) {
                hostedAccessibilityObjects(in: host.view)
                    .contains { $0.accessibilityLabel == "Last paragraph." }
            }
            try await activateHostedButton("Collapse the description", in: host.view) {
                $0 == "Show less"
            }
            try await waitForHostedState("Keep just the excerpt", in: host.view) {
                let labels = hostedAccessibilityObjects(in: host.view)
                    .compactMap(\.accessibilityLabel)
                return labels.contains("Keep this text.") && !labels.contains("Last paragraph.")
            }
            try await activateHostedButton("Check source during loading", in: host.view) {
                $0 == "Markdown source"
            }
            try await waitForHostedState("Source is visible", in: host.view) { state.showingSource }
        }

        let reader = PullReader(review, descriptionState: state)
        let header = UIHostingController(rootView: PullHeader(reader: reader).reviewRoot())
        try await show(header) { host in
            try await activateHostedButton("Return to the formatted excerpt", in: host.view) {
                $0 == "Show formatted"
            }
            try await activateHostedButton("Reopen after the preview", in: host.view) {
                $0 == "Full description"
            }
            try await waitForHostedState("Restore the last paragraph", in: host.view) {
                hostedAccessibilityObjects(in: host.view)
                    .contains { $0.accessibilityLabel == "Last paragraph." }
            }
        }
        let fresh = UIHostingController(rootView: PullHeader(reader: PullReader(review))
            .reviewRoot())
        try await show(fresh) { host in
            try await waitForHostedState("Open a new review in full", in: host.view) {
                hostedAccessibilityObjects(in: host.view)
                    .contains { $0.accessibilityLabel == "Last paragraph." }
            }
        }
    }

    @Test func focusRendersOneQuestionAndKeepsItsNestedList() {
        let link = "https://github.com/sample/Books/blob/981cee71/Guide.swift#L21-L24"
        let document = ReviewMarkdown(
            """
            - [The guard](\(link)) decides which **request** can run.
              - Check `send()`.
            """,
            links: .pull(.init(repository: "sample/Books", number: 24), revision: "981cee71"),
            standaloneItem: true,
        )
        guard document.blocks.count == 2,
              case let .paragraph(text, _) = document.blocks[0],
              case let .paragraph(step, _) = document.blocks[1]
        else {
            Issue.record("Missing focus question or nested item")
            return
        }
        #expect(String(text.characters) == "The guard decides which request can run.")
        #expect(text.runs.contains { $0.link?.absoluteString == link })
        #expect(text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        #expect(String(step.characters).contains("• Check send()."))
        #expect(step.runs.contains { $0.inlinePresentationIntent == .code })
    }

    @MainActor @Test func focusLinkAndLocalJumpRemainSeparate() async throws {
        let sample = MarkdownPatchExample.review
        let renamed = PullFile(
            id: "guide",
            status: "R",
            old: .init(path: "OldGuide.md", mode: "100644", oid: "old"),
            new: MarkdownPatchExample.file.new,
            additions: 3,
            deletions: 1,
        )
        let reader = PullReader(PullReview(
            repository: sample.repository,
            metadata: sample.metadata,
            diff: .init(
                id: sample.diff.id,
                base: sample.diff.base,
                mergeBase: sample.diff.mergeBase,
                head: sample.diff.head,
                files: [renamed],
            ),
            focus: [
                .init(
                    reason: "- [The guide](Guide.md#retry)",
                    fileID: "guide",
                    side: .old,
                    lines: 3 ... 4,
                    issue: nil,
                ),
                .init(
                    reason: "- A **missing** target",
                    fileID: nil,
                    side: nil,
                    lines: nil,
                    issue: "Check the original reference.",
                ),
            ],
            plans: [],
        ))
        reader.focusOpen = true
        var opened: URL?
        let host = UIHostingController(rootView: List { PullFocusList(reader: reader) }
            .environment(\.openURL, OpenURLAction { opened = $0; return .handled })
            .reviewRoot())
        try await show(host) { host in
            try await waitForHostedState(
                "Read the unplaced focus and its explanation",
                in: host.view,
            ) {
                let labels = hostedAccessibilityObjects(in: host.view)
                    .compactMap(\.accessibilityLabel)
                return labels.contains("A missing target") && labels
                    .contains("Check the original reference.")
            }
            let link = try #require(hostedAccessibilityObjects(in: host.view).first {
                $0.accessibilityLabel == "The guide" && $0.accessibilityTraits.contains(.link)
            })
            #expect(link.accessibilityActivate())
            #expect(opened?
                .absoluteString == "https://github.com/sample/Books/blob/981cee71/Guide.md#retry")
            #expect(reader.focusOpen)
            #expect(reader.target == nil)
            try await activateHostedButton("Jump to earlier lines", in: host.view) {
                $0.contains("OldGuide.md · Before · 3–4")
            }
            #expect(!reader.focusOpen)
            #expect(reader.target?.fileID == "guide")
            #expect(reader.target?.side == .old)
            #expect(reader.target?.lines == 3 ... 4)
        }
    }

    @Test func listAndQuoteContinuationsFlowWithoutLosingFormattingOrLineBreaks() {
        let page = ReviewMarkdown("""
        - [ ] Keep **two
          lines** and [links](saved.md).
        - [X] *Done*
        - `[x] code`

        > First
        > line\\
        > next

        > ```
        > let text = 1
        > let count = 2
        > ```
        """, links: .plan)
        guard page.blocks.count == 5,
              case let .paragraph(open, false) = page.blocks[0],
              case let .paragraph(done, false) = page.blocks[1],
              case let .paragraph(literal, false) = page.blocks[2],
              case let .paragraph(quote, true) = page.blocks[3],
              case let .code(code, _) = page.blocks[4]
        else {
            Issue.record("Expected three list entries, a quote and a fenced example.")
            return
        }
        #expect(String(open.characters) == "☐ Keep two lines and links.")
        #expect(open.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        #expect(open.runs.contains { $0.link?.relativeString == "saved.md" })
        #expect(String(done.characters) == "☑︎ Done")
        #expect(String(literal.characters) == "• [x] code")
        #expect(String(quote.characters) == "First line\nnext")
        #expect(code.contains("let text = 1\nlet count = 2"))
    }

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
              case let .code(code, language) = page.blocks[6]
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
        #expect(language == "swift")
        #expect(code.contains("**literal**"))
        #expect(String(page.excerpt.characters)
            .hasPrefix("Read this\nConsult the guide and refresh()."))
    }

    @Test func answerFencesTrackTheExactCodeAcrossUnicodeProseAndRepeatedSnippets() throws {
        let page = ReviewMarkdown("""
        🧑‍💻 Inspect `fetch()`.

        ```swift
        fetch()
        ```

        ```
        plain
        ```

        ~~~python
        fetch()
        ~~~
        """)
        var fences = [ReviewMarkdown.Fence]()
        let text = page.linearText { fences.append($0) }
        #expect(text == page.linearText())
        #expect(fences.map(\.language) == ["swift", "python"])
        let first = try #require(fences.first)
        let last = try #require(fences.last)
        let body = String(text.characters) as NSString
        #expect(first.utf16Offset > body.range(of: "fetch()").location)
        #expect(last.utf16Offset > body.range(of: "plain").location)
        for fence in fences {
            let range = NSRange(location: fence.utf16Offset, length: fence.source.utf16.count)
            #expect(body.substring(with: range) == fence.source)
            #expect(fence.source.trimmingCharacters(in: .newlines) == "fetch()")
        }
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
