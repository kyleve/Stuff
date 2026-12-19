import BroadwayCore
import BroadwayUI
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct ReviewDeckLayoutTests {
    @Test(arguments: [false, true])
    func theFullPathFitsBesideTheDuoClock(mirrored: Bool) {
        // Inner portrait as reported by iOS 27.2. The region already includes
        // the system margins and mirrors in a right-to-left layout.
        let status = CGRect(x: mirrored ? 0 : 525, y: 0, width: 144, height: 82)
        let header = MrReviewStylesheet.default.paneHeader
        let insets = header.insets(width: 669, top: 82, occlusions: [status])
        let bar = CGRect(
            x: insets.leading,
            y: insets.top,
            width: 669 - insets.leading - insets.trailing,
            height: header.target,
        )
        #expect(bar.intersection(status).isEmpty)
        #expect(bar.maxY + insets.bottom == status.maxY)
        #expect(bar.minY > 0 && bar.maxY < status.maxY)
        #expect(mirrored ? bar.minX == status.maxX : bar.maxX == status.minX)
    }

    @Test func headerFallsBackWhenTheWholeRowCannotFitSafely() {
        let header = MrReviewStylesheet.default.paneHeader
        let clock = CGRect(x: 525, y: 0, width: 144, height: 82)
        let camera = CGRect(x: 265, y: 12, width: 100, height: 36)
        // Three panes fit beside this clock, but opening a thread would displace them.
        let narrow = CGRect(x: 316, y: 0, width: 144, height: 82)
        let below = EdgeInsets(top: 82, leading: 0, bottom: 0, trailing: 0)
        #expect(header.insets(width: 669, top: 82, occlusions: []) == below)
        #expect(header.insets(width: 669, top: 82, occlusions: [camera]) == below)
        #expect(header.insets(width: 669, top: 82, occlusions: [camera, clock]) == below)
        #expect(header.insets(width: 460, top: 82, occlusions: [narrow]) == below)
        #expect(header.insets(width: 669, top: 0, occlusions: [clock]) == EdgeInsets())
        let shallow = header.insets(width: 669, top: header.target, occlusions: [clock])
        #expect(shallow.top == header.target && shallow.trailing == 0)
    }

    @Test func onlyTheSystemToolbarEdgeExtendsTheCards() {
        let insets = EdgeInsets(top: 20, leading: 44, bottom: 34, trailing: 84)
        #expect(ReviewDeckLayout.toolbarInsets(edge: nil, safeArea: insets) == EdgeInsets())
        #expect(ReviewDeckLayout.toolbarInsets(edge: .trailing, safeArea: insets)
            == EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 84))
        #expect(ReviewDeckLayout.toolbarInsets(edge: .leading, safeArea: insets)
            == EdgeInsets(top: 0, leading: 44, bottom: 0, trailing: 0))
    }

    @Test func onlyAdjacentCardsAreOfferedOnPhone() {
        var style = MrReviewStylesheet.default
        style.deck.compact = true
        func layout(_ focus: ReviewPane) -> ReviewDeckLayout {
            ReviewDeckLayout(
                width: 390,
                style: style,
                navigatorWidth: style.columns.navigator,
                hasReview: true,
                hasDiscussion: true,
                focus: focus,
            )
        }
        let home = layout(.library)
        let reader = layout(.review)
        let discussion = layout(.discussion)
        #expect(home.leading == nil && home.trailing == .review)
        #expect(reader.leading == .library && reader.trailing == .discussion)
        #expect(discussion.leading == .review && discussion.trailing == nil)
        #expect(!reader.library.isVisible && !reader.discussion.isVisible)
        #expect(reader.reader.x == reader.edge)
        #expect(reader.reader.x + reader.reader.width == reader.discussion.x)

        // One continuous drag must not force a text layout, even halfway between cards.
        let partial = reader.dragging(toward: discussion, translation: -100)
        #expect(partial.reader.width == discussion.reader.width)
        #expect(partial.reader.width == home.reader.width)
        #expect(partial.reader.x < reader.reader.x && partial.reader.x > discussion.reader.x)
        #expect(partial.discussion.x == reader.discussion.x - 100)
        #expect(partial.library.x < reader.library.x)
        #expect(reader.library.x < home.library.x)
        #expect(!partial.discussion.isVisible)
    }

    @Test func threadKeepsItsOwnEdgeAndSharesWideWindowsWithTheIndex() {
        var style = MrReviewStylesheet.default
        func layout(_ width: CGFloat, _ focus: ReviewPane) -> ReviewDeckLayout {
            ReviewDeckLayout(
                width: width,
                style: style,
                navigatorWidth: style.columns.navigator,
                hasReview: true,
                hasDiscussion: true,
                hasThread: true,
                focus: focus,
            )
        }
        style.deck.compact = true
        let index = layout(390, .discussion)
        let detail = layout(390, .thread)
        #expect(index.leading == .review && index.trailing == .thread)
        #expect(detail.leading == .discussion && detail.trailing == nil)
        #expect(index.discussion.width == detail.discussion.width)
        #expect(index.thread.width == detail.thread.width)
        #expect(index.dragging(toward: detail, translation: -90).thread.x == index.thread.x - 90)
        style.deck.compact = false
        for width in stride(from: CGFloat(320), through: 2000, by: 13) {
            for focus in ReviewPane.allCases {
                let result = layout(width, focus)
                let cards = [result.library, result.reader, result.discussion, result.thread]
                #expect(cards[focus.rawValue].isVisible)
                let visible = cards.filter(\.isVisible)
                for (first, second) in zip(visible, visible.dropFirst()) {
                    #expect(first.x + first.width < second.x)
                }
                #expect(visible
                    .allSatisfy { $0.x >= 0 && $0.width > 0 && $0.x + $0.width <= width })
            }
        }
        let tablet = layout(834, .thread)
        #expect(tablet.discussion.isVisible && tablet.thread.isVisible)
        #expect(!tablet.reader.isVisible && tablet.leading == .review)
        let wide = layout(1400, .thread)
        #expect(wide.discussion.isVisible && wide.reader.isVisible && wide.thread.isVisible)
        #expect(layout(2000, .thread).library.isVisible)
    }

    @Test func libraryCentersAloneAndYieldsSpaceToAnOpenReview() {
        let style = MrReviewStylesheet.default
        let limit = style.deck.maximumLibraryWidth
        func layout(available: CGFloat, open: Bool) -> ReviewDeckLayout {
            ReviewDeckLayout(
                width: available + 2 * style.deck.inset,
                style: style,
                navigatorWidth: style.columns.navigator,
                hasReview: open,
                hasDiscussion: false,
                focus: .library,
            )
        }

        let wide = layout(available: 2 * limit, open: false)
        #expect(wide.library.width == limit)
        #expect(wide.library.x == limit / 2)
        let narrow = layout(available: limit - 1, open: false)
        #expect(narrow.library.width == limit - 1)
        #expect(narrow.library.x == 0)

        let beside = layout(available: 2 * limit, open: true)
        #expect(beside.library.width == style.columns.inbox)
        #expect(beside.library.x == 0)
        #expect(beside.reader.isVisible)
        #expect(beside.reader.x + beside.reader.width == 2 * limit)

        let parked = layout(available: limit + 100, open: true)
        #expect(parked.library.width == limit)
        #expect(parked.library.x == (100 - parked.edge) / 2)
        #expect(parked.trailing == .review)
    }

    @Test func inboxYieldsBeforeFileListOrDiscussion() {
        let style = MrReviewStylesheet.default
        let readerWithFiles = style.columns.minimumReader + style.columns.navigator
        let fullWidth = readerWithFiles + style.columns.inbox + style.discussion.marginWidth
            + 2 * (style.deck.inset + style.deck.gap)
        func layout(_ width: CGFloat, focus: ReviewPane) -> ReviewDeckLayout {
            ReviewDeckLayout(
                width: width,
                style: style,
                navigatorWidth: style.columns.navigator,
                hasReview: true,
                hasDiscussion: true,
                focus: focus,
            )
        }
        let full = layout(fullWidth, focus: .discussion)
        #expect(full.library.isVisible && full.reader.isVisible && full.discussion.isVisible)
        #expect(full.reader.width == readerWithFiles)
        #expect(full.leading == nil && full.trailing == nil)

        let tablet = layout(834, focus: .discussion)
        #expect(tablet.reader.isVisible && tablet.discussion.isVisible)
        #expect(tablet.reader.width >= style.columns.minimumReader)
        #expect(tablet.discussion.width >= style.deck.minimumSide)
        let narrower = layout(fullWidth - 1, focus: .discussion)
        #expect(!narrower.library.isVisible && narrower.leading == .library)
        #expect(narrower.reader.width >= readerWithFiles)
        #expect(narrower.reader.isVisible && narrower.discussion.isVisible)
        let home = layout(fullWidth - 1, focus: .library)
        #expect(home.library.isVisible && home.reader.isVisible)
        #expect(home.trailing == .discussion && !home.discussion.isVisible)
        #expect(home.reader.width == narrower.reader.width)
    }

    @Test func closingCardsReturnsTheirSpaceWithoutLeavingStaleControls() {
        let style = MrReviewStylesheet.default
        func layout(hasReview: Bool) -> ReviewDeckLayout {
            ReviewDeckLayout(
                width: 430,
                style: style,
                navigatorWidth: style.columns.navigator,
                hasReview: hasReview,
                hasDiscussion: false,
                focus: hasReview ? .review : .library,
            )
        }
        let review = layout(hasReview: true)
        let home = layout(hasReview: false)
        #expect(review.leading == .library && review.trailing == nil)
        #expect(home.leading == nil && home.trailing == nil)
        #expect(home.library.width == review.reader.width + review.edge)
        #expect(!home.reader.isVisible && !home.discussion.isVisible)
    }

    @Test func openingAndClosingAReviewPreservesTheLibraryPosition() async throws {
        let shelf = ReviewShelf()
        let host = UIHostingController(rootView: DeckFixture(shelf: shelf, activity: DeckActivity())
            .reviewRoot())
        host.traitOverrides.horizontalSizeClass = .compact
        try await show(host) { _ in
            let window = try #require(host.view.window)
            @MainActor func libraryPosition(open: Bool) async throws -> CGFloat {
                var position: CGFloat?
                try await waitForHostedState("Library with review open: \(open)", in: window) {
                    let elements = hostedAccessibilityObjects(in: host.view)
                    guard let home = elements.first(where: { $0.accessibilityLabel == "Home" }),
                          home.accessibilityFrame.intersects(window.bounds),
                          let library = elements
                              .first(where: { $0.accessibilityLabel == "Library" }),
                          library.accessibilityTraits.contains(open ? .button : .header),
                          elements
                              .contains(where: { $0.accessibilityLabel == "Close review" }) == open
                    else { return false }
                    position = home.accessibilityFrame.midY
                    return true
                }
                return try #require(position)
            }

            let initial = try await libraryPosition(open: false)
            let plan = ReviewNavigation()
            plan.showListedPlan("first")
            shelf.show(plan, exact: false)
            try await activateHostedButton("Library", in: window) { $0 == "Library" }
            let parked = try await libraryPosition(open: true)
            #expect(parked == initial)
            try await activateHostedButton("Close review", in: window) { $0 == "Close review" }
            let restored = try await libraryPosition(open: false)
            #expect(restored == initial)
            #expect(shelf.open.isEmpty)
        }
    }

    @Test(arguments: [false, true])
    func presentingANewCardWhileReadingKeepsExistingDocumentsMounted(
        reduceMotion: Bool,
    ) async throws {
        let shelf = ReviewShelf()
        let activity = DeckActivity()
        let host = UIHostingController(rootView: DeckFixture(shelf: shelf, activity: activity)
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(isReduceMotionEnabled: reduceMotion)
            }
            .reviewRoot())
        host.traitOverrides.horizontalSizeClass = .compact
        try await show(host) { _ in
            let first = ReviewNavigation()
            first.showListedPlan("first")
            shelf.show(first, exact: false)
            try await waitForAsync {
                activity.reads[first.id] != nil && activity.opening[first.id]?.last == false
            }
            let expected = reduceMotion ? [false] : [true, false]
            #expect(activity.opening[first.id] == expected)
            let original = try #require(activity.reads[first.id])
            first.visit(.library)
            try await waitForAsync { activity.visible[first.id] == false }

            let next = ReviewNavigation()
            next.showListedPlan("next")
            shelf.show(next, exact: false)
            try await waitForAsync { activity.opening[next.id]?.last == false }
            #expect(activity.opening[next.id] == expected)
            shelf.close()
            try await waitForAsync { activity.visible[first.id] == true }
            #expect(activity.opening[first.id] == expected)
            #expect(activity.reads[first.id]?.identity == original.identity)
        }
    }

    @Test func returningToLibraryDuringEntryWaitsForTheNextVisit() async throws {
        let shelf = ReviewShelf()
        let activity = DeckActivity()
        let host = UIHostingController(rootView: DeckFixture(shelf: shelf, activity: activity)
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(isReduceMotionEnabled: false)
            }
            .reviewRoot())
        host.traitOverrides.horizontalSizeClass = .compact
        try await show(host) { _ in
            let first = ReviewNavigation()
            first.showListedPlan("first")
            activity.interrupt = { first.visit(.library) }
            shelf.show(first, exact: false)
            try await waitForAsync { activity.visible[first.id] == false }

            let next = ReviewNavigation()
            next.showListedPlan("next")
            shelf.show(next, exact: false)
            try await waitForAsync { activity.opening[next.id]?.last == false }
            #expect(activity.opening[first.id] == [true])
            shelf.choose(first.id)
            try await waitForAsync { activity.opening[first.id]?.last == false }
            #expect(activity.visible[first.id] == true)
        }
    }

    @Test func closingDuringEntryDoesNotBlockTheNextPush() async throws {
        let shelf = ReviewShelf()
        let activity = DeckActivity()
        let host = UIHostingController(rootView: DeckFixture(shelf: shelf, activity: activity)
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(isReduceMotionEnabled: false)
            }
            .reviewRoot())
        try await show(host) { _ in
            let interrupted = ReviewNavigation()
            let replacement = ReviewNavigation()
            interrupted.showListedPlan("same")
            replacement.showListedPlan("same")
            activity.interrupt = {
                shelf.close()
                shelf.show(replacement, exact: false)
            }
            shelf.show(interrupted, exact: false)
            try await waitForAsync {
                activity.opening[replacement.id]?.last == false && activity
                    .reads[replacement.id] != nil
            }
            #expect(shelf.active === replacement)
            #expect(activity.opening[replacement.id] == [true, false])
        }
    }

    @Test func losingTheSourceOfALinkKeepsTheLinkedReaderMounted() async throws {
        let shelf = ReviewShelf()
        let source = shelf.active
        source.showListedPlan("source")
        let activity = DeckActivity()
        let host = UIHostingController(rootView: DeckFixture(shelf: shelf, activity: activity)
            .reviewRoot())
        try await show(host) { _ in
            try await waitForAsync { activity.reads[source.id] != nil }
            shelf.follow(ReviewDestination(reviewID: "linked", pageID: "page").url)
            let linked = shelf.active
            try await waitForAsync { activity.reads[linked.id] != nil }
            let mounted = try #require(activity.reads[linked.id])
            shelf.retire(plans: ["linked"], registrations: [])
            activity.refresh += 1
            try await waitForAsync { activity.reads[linked.id]?.refresh == 1 }
            #expect(activity.reads[linked.id]?.identity == mounted.identity)
            #expect(shelf.open == [linked] && !shelf.hasReturnLink(linked))
        }
    }

    @Test func equalWidthSwitchKeepsReaderStateAndOnlyRefreshesTheActiveReview() async throws {
        let shelf = ReviewShelf()
        let first = ReviewNavigation()
        let second = ReviewNavigation()
        first.showListedPlan("first")
        second.showListedPlan("second")
        shelf.show(first, exact: false)
        let activity = DeckActivity()
        let host = UIHostingController(rootView: DeckFixture(shelf: shelf, activity: activity)
            .reviewRoot())
        try await show(host) { _ in
            try await waitForAsync {
                first.columns.readerWidth != nil && activity.reads[first.id] != nil
            }
            let width = try #require(first.columns.readerWidth)
            let original = try #require(activity.reads[first.id])
            shelf.show(second, exact: false)
            // Switching owners doesn't cause a resize. The new reader still needs
            // its own measurements to know whether the file list can stay open.
            try await waitForAsync {
                second.columns.readerWidth == width && activity.reads[second.id] != nil
            }
            activity.refresh += 1
            try await waitForAsync { activity.reads[second.id]?.refresh == 1 }
            #expect(activity.reads[first.id]?.refresh == 0)
            shelf.choose(first.id)
            try await waitForAsync { activity.reads[first.id]?.refresh == 1 }
            #expect(activity.reads[first.id]?.identity == original.identity)
        }
    }
}

@MainActor @Observable
private final class DeckActivity {
    struct Read {
        let identity: UUID
        let refresh: Int
    }

    var opening: [UUID: [Bool]] = [:]
    var visible: [UUID: Bool] = [:]
    var interrupt: (() -> Void)?
    var refresh = 0
    var reads: [UUID: Read] = [:]
}

private struct DeckFixture: View {
    let shelf: ReviewShelf
    let activity: DeckActivity

    var body: some View {
        ReviewSplit(navigation: shelf.active, shelf: shelf) {
            Text("Home")
        } detail: {
            OpenReaders(shelf: shelf) { branch in
                DeckReader(branch: branch, activity: activity)
            }
        }
    }
}

private struct DeckReader: View {
    let branch: ReviewNavigation
    let activity: DeckActivity
    @State private var identity = UUID()
    @Environment(\.openingReview) private var opening
    @Environment(\.reviewActive) private var visible

    var body: some View {
        let refresh = activity.refresh
        Text("Review").reviewRead(id: refresh) {
            activity.reads[branch.id] = .init(identity: identity, refresh: refresh)
        }
        .onChange(of: visible, initial: true) { activity.visible[branch.id] = visible }
        .onChange(of: opening, initial: true) {
            activity.opening[branch.id, default: []].append(opening)
            if opening, let interrupt = activity.interrupt {
                activity.interrupt = nil
                interrupt()
            }
        }
    }
}
