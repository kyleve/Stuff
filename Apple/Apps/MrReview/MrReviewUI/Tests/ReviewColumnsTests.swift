import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct ReviewColumnsTests {
    @Test func expandingTheRailCanReclaimTheLibraryColumn() {
        let columns = ReviewColumns()
        var style = MrReviewStylesheet.default
        style.deck.compact = false
        columns.fileRail = true
        columns.resized(980)
        let deck = ReviewDeckLayout(
            width: columns.width,
            style: style,
            navigatorWidth: columns.navigatorWidth,
            hasReview: true,
            hasDiscussion: false,
            focus: .review,
        )
        columns.readerWidth = deck.reader.width
        #expect(deck.library.isVisible)
        #expect(!columns.canPinTree)
        #expect(columns.canShowTree(in: style))
        columns.compact = true
        #expect(!columns.canShowTree(in: style))
    }

    @Test func compactRailSurvivesAnEmbeddedPlanAndRespectsTheReaderWidth() {
        let columns = ReviewColumns()
        columns.compact = true
        columns.readerWidth = columns.metrics.minimumRailReader + columns.metrics.rail
        #expect(!columns.pinned)
        columns.fileRail = true
        #expect(columns.pinned)
        columns.readerWidth? -= 1
        #expect(!columns.pinned)
        columns.readerWidth? += 1
        let plan = UUID()
        columns.appeared(plan, panel: .plan(DiscussionFixture().reader()))
        #expect(!columns.pinned)
        columns.disappeared(plan)
        #expect(columns.pinned)
        columns.navigatorHidden = true
        #expect(!columns.pinned)
    }

    @Test func aLateDismissalCannotCloseTheNewReadersDiscussion() throws {
        let columns = ReviewColumns()
        let first = UUID()
        columns.appeared(first, panel: .plan(DiscussionFixture().reader()))
        let sample = CodeExample()
        let pull = PullReader(sample.review, discussion: sample.service)
        let code = try #require(pull.code)
        code.state = sample.state([])
        columns.appeared(UUID(), panel: .code(pull, code))
        #expect(!columns.inspecting)
        pull.revealInbox(.init(
            id: sample.scope.id,
            registration: sample.review.repository.registration,
            threadID: sample.thread.id,
        ))
        columns.disappeared(first)
        #expect(columns.inspecting)
        #expect(code.path == [.thread(sample.thread.id)])
        columns.closeDiscussion()
        #expect(!code.presented)
    }

    @Test func ordinaryReviewWaitsForAnExplicitDiscussionRequest() throws {
        let navigation = ReviewNavigation()
        navigation.showListedPlan("review")
        let columns = navigation.columns
        let host = UIHostingController(rootView: ReviewSplit(navigation: navigation) {
            Text("Inbox")
        } detail: {
            NavigationStack { Text("Review") }
        }.reviewRoot())
        host.traitOverrides.userInterfaceIdiom = .pad
        host.traitOverrides.horizontalSizeClass = .regular
        host.traitOverrides.verticalSizeClass = .regular
        try show(host, loadAndPlaceView: false) { host in
            let container = try #require(host.parent?.view)
            host.view.frame = CGRect(x: 0, y: 0, width: 1500, height: 930)
            container.addSubview(host.view)
            defer { host.view.removeFromSuperview() }
            try waitFor { columns.width > 0 }
            let plan = DiscussionFixture().reader()
            columns.appeared(UUID(), panel: .plan(plan))
            try waitFor { navigation.focus == .discussion }

            let sample = CodeExample()
            let pull = PullReader(sample.review, discussion: sample.service)
            let code = try #require(pull.code)
            let draft = sample.draft
            code.state = sample.state([draft])
            columns.appeared(UUID(), panel: .code(pull, code))
            try waitFor { navigation.focus == .review }

            code.edit(draft.anchor, thread: draft.threadID, saved: draft)
            try waitFor {
                navigation.focus == .discussion && input(host.view, containing: draft.body) != nil
            }
        }
    }

    @Test func pinningDependsOnTheActualSpaceInsideTheReviewCard() {
        let columns = ReviewColumns()
        let minimum = columns.metrics.minimumReader + columns.navigatorWidth
        columns.readerWidth = minimum
        #expect(columns.pinned)
        columns.readerWidth = minimum - 1
        #expect(!columns.pinned)
        columns.readerWidth = minimum
        #expect(columns.pinned)
        columns.navigatorHidden = true
        #expect(!columns.pinned)
        columns.compact = true
        #expect(!columns.canPin)
    }

    @Test func aComparedHeadingUsesTheRenderedIDForBackAndTheAnchorForTheLink() {
        let heading = ReviewBlock(
            id: "block",
            kind: .heading,
            source: "# Title",
            line: 1,
            endLine: 1,
            anchor: "title",
        )
        let page = ReviewDocument(id: "page", path: "plan.md", title: "Plan", blocks: [heading])
        let removed = ReviewDocument(id: "gone", path: "gone.md", title: "Removed", blocks: [])
        let content = ReviewContent(digest: "new", pages: [page], focus: [], assets: [])
        let reader = ReaderState(content: content, page: page)
        let display = DisplayedReview(reader: reader, revision: nil)
        display.before = ReviewContent(digest: "old", pages: [removed], focus: [], assets: [])
        display.showingChanges = true
        display.comparison.navigate(page: removed, heading: nil, in: display)
        #expect(display.pageID == removed.id && reader.page.id == page.id && reader.message == nil)
        display.comparison.navigate(page: page, heading: heading, in: display)
        #expect(display.pageID == page.id && display.section == "title")
        #expect(reader.position == Passage(page: page.id, block: "block"))
        #expect(reader.message == nil)
    }

    @Test func shortSectionsStaySelectedUntilManualScrollingAndIncludeRemovedPages() throws {
        let headings = ["first", "last"].enumerated().map { index, title in
            ReviewBlock(
                id: "block-\(title)",
                kind: .heading,
                source: "## \(title)",
                line: index + 1,
                endLine: index + 1,
                anchor: title,
            )
        }
        let page = ReviewDocument(id: "page", path: "plan.md", title: "Plan", blocks: headings)
        let removed = ReviewDocument(id: "gone", path: "gone.md", title: "Removed", blocks: [])
        let pages = [page, removed]
        let content = ReviewContent(digest: "new", pages: [page], focus: [], assets: [])
        let reader = ReaderState(content: content, page: page)
        let display = DisplayedReview(reader: reader, revision: nil)
        reader.show(.init(page: page.id, block: headings[1].id))
        reader.viewport = headings[0].id
        #expect(display.section == "last")
        #expect(reader.planMap.location(reader.position)?.index == 1)
        reader.beganScrolling()
        #expect(display.section == "first")
        #expect(reader.scrollRequest == nil)

        display.before = ReviewContent(digest: "old", pages: [removed], focus: [], assets: [])
        display.showingChanges = true
        let comparison = display.comparison
        let next = try #require(comparison.adjacent(1, pages: pages, page: page.id))
        comparison.navigate(page: next.0, heading: next.1, in: display)
        #expect(display.section == "last")
        let removedStop = try #require(comparison.adjacent(1, pages: pages, page: page.id))
        let intent = display.navigationID
        comparison.navigate(page: removedStop.0, heading: removedStop.1, in: display)
        #expect(display.navigationID != intent)
        #expect(display.pageID == removed.id && display.section == nil)
        #expect(comparison.adjacent(1, pages: pages, page: removed.id) == nil)
        let previous = try #require(comparison.adjacent(-1, pages: pages, page: removed.id))
        comparison.navigate(page: previous.0, heading: previous.1, in: display)
        #expect(display.pageID == page.id && display.section == "last" && display.showingChanges)
    }

    @Test func hidingAndRestoringTheNavigatorKeepsTheMountedSelection() throws {
        let fixture = DiscussionFixture()
        let discussion = fixture.reader()
        let display = try #require(discussion.display)
        let columns = ReviewColumns()
        let host = UIHostingController(rootView: NavigationStack {
            ReaderView(reader: display.reader) { _ in Data() }
                .environment(\.discussionReader, discussion)
                .environment(\.reviewColumns, columns)
        }.reviewRoot())
        try show(host) { _ in
            try waitFor { passage(host.view) != nil }
            let original = try #require(passage(host.view))
            let selected = (original.text as NSString).range(of: "last saved copy")
            original.selectedRange = selected
            for _ in 0 ..< 2 {
                columns
                    .resized(columns.metrics.minimumReader + columns.navigatorWidth + columns
                        .inspectorWidth)
                try waitFor { hasSearch(host.view) }
                #expect(passage(host.view) === original)
                columns.resized(columns.metrics.minimumReader)
                try waitFor { !hasSearch(host.view) }
                #expect(passage(host.view) === original)
                #expect(original.selectedRange == selected)
            }
        }
    }

    @Test func resizingDuringAReplyKeepsTheEditorBesideTheReader() throws {
        let host = UIHostingController(rootView: ReviewWindowExample())
        host.traitOverrides.userInterfaceIdiom = .pad
        host.traitOverrides.horizontalSizeClass = .regular
        host.traitOverrides.verticalSizeClass = .regular
        try show(host, loadAndPlaceView: false) { host in
            let container = try #require(host.parent?.view)
            host.view.frame = CGRect(x: 0, y: 0, width: 1500, height: 930)
            container.addSubview(host.view)
            defer { host.view.removeFromSuperview() }
            // The diff displays the saved draft. Follow the unfinished text
            // so this test can only pass with the actual editor still focused.
            let draft = CodeExample().editedReply
            try waitFor { input(host.view, containing: draft) != nil }
            let editor = try #require(input(host.view, containing: draft))
            try waitFor { editor.isFirstResponder || editor.becomeFirstResponder() }
            defer { editor.resignFirstResponder() }
            for width: CGFloat in [1200, 1500, 1200, 1500] {
                host.view.frame.size.width = width
                host.view.layoutIfNeeded()
                try waitFor {
                    let frame = editor.convert(editor.bounds, to: host.view)
                    return hasSearch(host.view) && frame.minX > width / 2 && frame.maxX <= width
                }
                #expect(editor.isFirstResponder)
                #expect(input(host.view, containing: draft) === editor)
            }
        }
    }

    private func input(_ view: UIView, containing text: String) -> UIView? {
        if let input = view as? any UITextInput, view.canBecomeFirstResponder,
           let range = input.textRange(from: input.beginningOfDocument, to: input.endOfDocument),
           input.text(in: range) == text
        {
            return view
        }
        return view.subviews.lazy.compactMap { input($0, containing: text) }.first
    }

    private func passage(_ view: UIView) -> UITextView? {
        if let text = view as? UITextView, text.text.contains("last saved copy") {
            return text
        }
        return view.subviews.lazy.compactMap { passage($0) }.first
    }

    private func hasSearch(_ view: UIView) -> Bool {
        view is UITextField || view.subviews.contains { hasSearch($0) }
    }
}
