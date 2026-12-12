import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct ReviewColumnsTests {
    @Test func fileNamesOnlyNeedFoldersForCollisions() {
        let names = SidebarFileNames(paths: [
            "Tests/Reader.swift",
            "App/Reader.swift",
            "App/Home.swift",
            "README.md",
            "App/README.md",
        ])
        #expect(SidebarFileNames.name("App/Reader.swift") == "Reader.swift")
        #expect(names.parent("Tests/Reader.swift") == "Tests/")
        #expect(names.parent("App/Reader.swift") == "App/")
        #expect(names.parent("App/Home.swift") == nil)
        #expect(names.parent("README.md") == "/")
    }

    @Test func switchingReviewsDoesNotCarryInspectorVisibilityAcrossReaders() throws {
        let columns = ReviewColumns()
        let plan = DiscussionFixture().reader()
        columns.appeared(UUID(), panel: .plan(plan))
        let previous = columns.inspectorPresentation
        #expect(previous.wrappedValue)

        let sample = CodeExample()
        let pull = PullReader(sample.review, discussion: sample.service)
        let code = try #require(pull.code)
        code.state = sample.state([])
        columns.appeared(UUID(), panel: .code(pull, code))
        previous.wrappedValue = true
        columns.inspectorPresentation.wrappedValue = true
        #expect(!columns.inspecting)

        pull.revealInbox(.init(
            id: sample.scope.id,
            registration: sample.review.repository.registration,
            threadID: sample.thread.id,
        ))
        previous.wrappedValue = false
        #expect(columns.inspectorPresentation.wrappedValue)
        #expect(code.path == [.thread(sample.thread.id)])
        columns.inspectorPresentation.wrappedValue = false
        #expect(!code.presented)

        let plain = DiscussionReader(
            session: DiscussionFixture(),
            reviewID: "review",
            model: ReviewDetailModel(),
        )
        columns.appeared(UUID(), panel: .plan(plain))
        columns.inspectorPresentation.wrappedValue = true
        #expect(!columns.inspecting)
        plain.browse(.drafts)
        #expect(columns.inspectorPresentation.wrappedValue)
        columns.inspectorPresentation.wrappedValue = false
        #expect(!plain.presented)
    }

    @Test func anOrdinaryReviewClosesTheMountedInspectorUntilADiscussionIsRequested() throws {
        let columns = ReviewColumns()
        let host = UIHostingController(rootView: ReviewSplit(
            columns: columns,
            navigation: ReviewNavigation(),
        ) {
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
            try waitFor { columns.width > 0 && split(in: host) != nil }
            let controller = try #require(split(in: host))
            let plan = DiscussionFixture().reader()
            columns.appeared(UUID(), panel: .plan(plan))
            try waitFor { controller.isShowing(.inspector) }

            let sample = CodeExample()
            let pull = PullReader(sample.review, discussion: sample.service)
            let code = try #require(pull.code)
            let draft = sample.draft
            code.state = sample.state([draft])
            columns.appeared(UUID(), panel: .code(pull, code))
            try waitFor { !controller.isShowing(.inspector) }

            code.edit(draft.anchor, thread: draft.threadID, saved: draft)
            try waitFor {
                controller.isShowing(.inspector) && input(host.view, containing: draft.body) != nil
            }
        }
    }

    private func split(in controller: UIViewController) -> UISplitViewController? {
        if let split = controller as? UISplitViewController {
            return split
        }
        return controller.children.lazy.compactMap { split(in: $0) }.first
    }

    @Test func resizeRestoresOnlyAutomaticallyHiddenLists() {
        let columns = ReviewColumns()
        let owner = UUID()
        let discussion = DiscussionFixture().reader()
        discussion.presented = true
        columns.appeared(owner, panel: .plan(discussion))
        let withNavigator = columns.inspectorWidth + columns.metrics.minimumReader + columns
            .navigatorWidth
        let wide = withNavigator + columns.metrics.inbox
        columns.resized(wide)
        #expect(columns.visibility == .all && columns.pinned)
        columns.resized(withNavigator)
        #expect(columns.visibility == .detailOnly && columns.pinned)
        columns.resized(withNavigator - 1)
        #expect(columns.visibility == .detailOnly && !columns.pinned)
        columns.resized(wide)
        #expect(columns.visibility == .all && columns.pinned)

        columns.visibility = .detailOnly
        columns.resized(withNavigator - 1)
        columns.resized(wide)
        #expect(columns.visibility == .detailOnly && columns.pinned)
        columns.visibility = .all
        columns.navigatorHidden = true
        columns.resized(withNavigator - 1)
        columns.resized(wide)
        #expect(columns.visibility == .all && !columns.pinned)
        columns.compact = true
        #expect(columns.visibility == .automatic && !columns.canPin)
    }

    @Test func explicitInboxCanBorrowSpaceAndLateInspectorEventsCannotHideIt() {
        let columns = ReviewColumns()
        let first = UUID(), second = UUID()
        columns
            .resized(columns.metrics.minimumReader + columns.metrics.inbox + columns.navigatorWidth)
        let outgoing = DiscussionFixture().reader()
        outgoing.presented = false
        columns.appeared(first, panel: .plan(outgoing))
        #expect(columns.visibility == .all && columns.pinned)
        let incoming = DiscussionFixture().reader()
        incoming.presented = true
        columns.appeared(second, panel: .plan(incoming))
        outgoing.presented = true
        columns.disappeared(first)
        #expect(columns.visibility == .detailOnly)
        columns.visibility = .all
        #expect(columns.visibility == .all && !columns.pinned)
        incoming.presented = false
        #expect(columns.visibility == .all && columns.pinned)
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
            let draft = CodeExample().draft.body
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
