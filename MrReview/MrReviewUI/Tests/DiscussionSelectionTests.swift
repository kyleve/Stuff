import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct DiscussionSelectionTests {
    @Test func exactRangesRoundTripAcrossLinksLineEndingsAndComposedCharacters() throws {
        let family = "👩🏽‍💻"
        let accent = "e\u{301}"
        let source = "Retry first.\r\n\(family) **Retry** [\(accent)](saved.md)\r\nRetry"
        let mapping = ProseMapping(source)
        let quote = "\(family) Retry \(accent)\nRetry"
        let view = UITextView()
        SelectableProse.Coordinator().apply(source, to: view, style: .default)
        let rendered = try #require(view.text)
        #expect(rendered == "Retry first. \(family) Retry \(accent) Retry")
        let displayed = rendered as NSString
        let range = displayed.range(of: "\(family) Retry \(accent) Retry")
        let selection = try #require(mapping.selection(range))
        #expect(selection.quote.utf8.elementsEqual(quote.utf8))
        let bytes = Array(source.utf8)
        #expect(selection.spans.map { String(decoding: bytes[$0.start ..< $0.end], as: UTF8.self) }
            == ["\(family) ", "Retry", " ", accent, "\r\nRetry"])
        #expect(mapping.displayedRange(for: selection) == range)
        #expect(mapping.selection(NSRange(location: range.location + 1, length: 1)) == nil)
        let later = displayed.range(of: "Retry", options: .backwards)
        let last = try #require(mapping.selection(later))
        #expect(last.spans == [SourceSpan(start: bytes.count - 5, end: bytes.count)])
        #expect(mapping.displayedRange(for: last) == later)
        #expect(ProseMapping("Retry first. Retry").displayedRange(for: last) == nil)
    }

    @Test func softWrapsPreserveHardBreaksAndParagraphBoundaries() {
        let source = "First\nsecond\\\nthird  \nfourth\n\nFifth\\\\\nsixth"
        let mapping = ProseMapping(source)
        #expect(mapping.displayText == "First second\nthird  \nfourth\n\nFifth\\ sixth")
    }

    @Test func transformedSelectionNeedsExplicitConsentAndKeepsItsQuote() throws {
        let mapping = ProseMapping("Save &amp; retry.")
        let selected = try #require(mapping.selection(NSRange(location: 5, length: 7)))
        #expect(selected.quote == "& retry")
        #expect(selected.spans.isEmpty)
        var draft = DiscussionDraft(purpose: .comment(nil), body: "Does this retry twice?")
        let fixture = DiscussionFixture()
        let block = try #require(fixture.page.blocks.last)
        let target = try #require(fixture.reader().target(
            pageID: fixture.page.id,
            block: block,
            earlierSide: false,
        ))
        draft.attach(target, selection: selected)
        #expect(draft.needsParagraphChoice)
        #expect(draft.action(draftID: "d", versionID: "v", handler: .batch) == nil)
        draft.paragraphAccepted = true
        let saved = try JSONDecoder().decode(
            DiscussionDraft.self,
            from: JSONEncoder().encode(draft),
        )
        guard case let .post(anchor, body, _, _, _, _, _) = saved.action(
            draftID: "d",
            versionID: "v",
            handler: .batch,
        )
        else { Issue.record("Accepted paragraph should be sendable"); return }
        #expect(anchor.quote == selected.quote && anchor.spans.isEmpty)
        #expect(body == draft.body)
        draft.attach(target, selection: selected)
        #expect(draft.needsParagraphChoice)
        #expect(draft.body == saved.body)
    }

    @Test func mountedHighlightAndAccessibilityActionUseTheRenderedPassage() throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        let display = try #require(reader.display)
        let host = UIHostingController(rootView: NavigationStack {
            ReaderView(reader: display.reader) { _ in Data() }
                .environment(\.discussionReader, reader)
        }.reviewRoot())
        try show(host) { _ in
            try waitFor { textViews(host.view).contains { $0.text.contains("last saved copy") } }
            let text = try #require(textViews(host.view)
                .first { $0.text.contains("last saved copy") })
            let selected = (text.text as NSString).range(of: "last saved copy")
            #expect(text.attributedText.attribute(
                .backgroundColor,
                at: selected.location,
                effectiveRange: nil,
            ) != nil)
            #expect(text.attributedText
                .attribute(.backgroundColor, at: 0, effectiveRange: nil) == nil)
            #expect(text.accessibilityCustomActions?
                .contains { $0.name == "Comment on selection" } == true)
            let coordinator = try #require(text.delegate as? SelectableProse.Coordinator)
            #expect(coordinator.choose(selected, guidance: false))
            #expect(reader.composer?.form.anchor == fixture.value.threads.first?.anchor)
        }
    }

    @Test func mountedComparisonPreservesTheRemovedSideEvenWhenBlockIDsMatch() throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        let display = try #require(reader.display)
        let page = ReviewDocument(
            id: fixture.page.id,
            path: fixture.page.path,
            title: "Earlier",
            blocks: [.init(
                id: "save",
                kind: .paragraph,
                source: "Discard **the copy**.",
                line: 1,
                endLine: 1,
            )],
        )
        let before = ReviewContent(digest: "old", pages: [page], focus: [], assets: [])
        display.before = before
        display.earlier = ReviewRevision(
            id: "first",
            title: "First",
            author: "Owner",
            explanation: "Initial",
            digest: "old",
            created: .distantPast,
            parents: [],
            base: nil,
            order: [],
        )
        display.showingChanges = true
        let host =
            UIHostingController(rootView: ReviewComparisonView(
                before: before,
                display: display,
                loadBefore: { _ in Data() },
                loadAfter: { _ in Data() },
            )
            .environment(
                \.discussionReader,
                reader,
            ).reviewRoot())
        try show(host) { _ in
            try waitFor { textViews(host.view).count >= 2 }
            let views = textViews(host.view)
            let old = try #require(views.first { $0.text.hasPrefix("Discard") })
            let new = try #require(views.first { $0.text.hasPrefix("Keep") })
            for view in [old, new] {
                let coordinator = try #require(view.delegate as? SelectableProse.Coordinator)
                #expect(coordinator.choose(
                    (view.text as NSString).range(of: "copy"),
                    guidance: false,
                ))
                let anchor = try #require(reader.composer?.form.anchor)
                #expect(anchor.blockID == "save")
                #expect(anchor.revision == (view === old ? "first" : nil))
                #expect(anchor.digest == (view === old ? "old" : fixture.content.digest))
                #expect(anchor.spans.count == 1)
            }
        }
    }

    @Test(arguments: ["Earlier", "Later", "Shared"])
    func mountedComparisonLinksFollowTheRenderedRevisionsDirectory(_ label: String) throws {
        func content(_ edition: String) -> ReviewContent {
            let home = ReviewDocument(
                id: "home",
                path: "\(edition)/home.md",
                title: "Home",
                blocks: [
                    .init(
                        id: "changed",
                        kind: .paragraph,
                        source: "\(edition) [Go](next.md#details)",
                        line: 1,
                        endLine: 1,
                    ),
                    .init(
                        id: "shared",
                        kind: .paragraph,
                        source: "Shared [Go](next.md#details)",
                        line: 3,
                        endLine: 3,
                    ),
                ],
            )
            let next = ReviewDocument(
                id: edition,
                path: "\(edition)/next.md",
                title: "Next",
                blocks: [
                    .init(
                        id: "heading",
                        kind: .heading,
                        source: "## Details",
                        line: 1,
                        endLine: 1,
                        level: 2,
                        anchor: "details",
                        text: "Details",
                    ),
                    .init(
                        id: "instructions",
                        kind: .paragraph,
                        source: "\(edition) instructions.",
                        line: 3,
                        endLine: 3,
                    ),
                ],
            )
            return ReviewContent(digest: edition, pages: [home, next], focus: [], assets: [])
        }

        let before = content("Earlier"), after = content("Later")
        let reader = ReaderState(content: after, page: after.pages[0])
        let display = DisplayedReview(reader: reader, revision: nil)
        display.before = before
        display.showingChanges = true
        let host = UIHostingController(rootView: ReviewComparisonView(
            before: before,
            display: display,
            loadBefore: { _ in Data() },
            loadAfter: { _ in Data() },
        ).reviewRoot())
        try show(host) { _ in
            let source = { textViews(host.view).first { $0.text == "\(label) Go" } }
            try waitFor { source() != nil }
            let passage = try #require(source())
            let coordinator = try #require(passage.delegate as? SelectableProse.Coordinator)
            let open = try #require(coordinator.open)
            try open(#require(URL(string: "next.md#details")))

            let destination = label == "Earlier" ? "Earlier" : "Later"
            try waitFor {
                textViews(host.view).contains { $0.text == "\(destination) instructions." }
            }
            #expect(display.pageID == destination && display.section == "details")
            #expect(reader.page.id == (label == "Earlier" ? "home" : "Later"))
            #expect(reader.message == nil)
        }
    }

    @Test func nativePlanHeadingOpensItsLinkedPage() async throws {
        let heading = ReviewBlock(
            id: "setup",
            kind: .heading,
            source: "## [Read guide](Guide.md#details)",
            line: 1,
            endLine: 1,
            level: 2,
            anchor: "setup",
            text: "Read guide",
        )
        let home = ReviewDocument(
            id: "home",
            path: "Docs/README.md",
            title: "Home",
            blocks: [heading],
        )
        let guide = ReviewDocument(id: "guide", path: "Docs/Guide.md", title: "Guide", blocks: [
            .init(
                id: "details",
                kind: .heading,
                source: "## Details",
                line: 1,
                endLine: 1,
                level: 2,
                anchor: "details",
                text: "Details",
            ),
        ])
        let reader = ReaderState(
            content: .init(digest: "fixture", pages: [home, guide], focus: [], assets: []),
            page: home,
        )
        let host = UIHostingController(rootView: NavigationStack {
            ReaderView(reader: reader) { _ in Data() }
        }.reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            var link: NSObject?
            try await waitForHostedState("Find the linked heading", in: window) {
                link = hostedAccessibilityObjects(in: window).first {
                    $0.accessibilityTraits.contains(.link) && $0.accessibilityLabel == "Read guide"
                }
                return link != nil
            }
            let control = try #require(link)
            #expect(control.accessibilityActivate())
            try await waitForHostedState("Open the linked section", in: window) {
                reader.position == Passage(page: "guide", block: "details")
            }
        }
    }

    private func textViews(_ view: UIView) -> [UITextView] {
        if let text = view as? UITextView {
            return [text]
        }
        return view.subviews.flatMap { textViews($0) }
    }
}
