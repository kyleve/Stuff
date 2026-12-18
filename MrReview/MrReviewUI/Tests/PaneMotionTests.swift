@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PaneMotionTests {
    private let first = UUID()
    private let second = UUID()
    private let owner = UUID()
    private let motion = PaneMotion()

    private var trail: PaneTrail {
        PaneTrail(focus: .review, hasDiscussion: true, selected: first, order: [first, second])
    }

    @Test func onlyStartsInsideAnAvailableEdgeArmTheDeck() {
        let both = PaneEdges(width: 390, leading: .library, trailing: .discussion)
        let left = PaneMotion.Source.edge(destination: .library, backwards: true)
        let right = PaneMotion.Source.edge(destination: .discussion, backwards: false)
        #expect(both.source(at: 44, rightToLeft: false) == left)
        #expect(both.source(at: 45, rightToLeft: false) == nil)
        #expect(both.source(at: 345, rightToLeft: false) == nil)
        #expect(both.source(at: 346, rightToLeft: false) == right)
        #expect(both.source(at: 30, rightToLeft: true) == right)
        #expect(both.source(at: 360, rightToLeft: true) == left)
        let single = PaneEdges(width: 390, leading: nil, trailing: .review)
        #expect(single.source(at: 10, rightToLeft: false) == nil)
    }

    @Test func edgeRequiresInwardHorizontalMovementBeforeCompetingWithScrolling() {
        let back = PaneMotion.Source.edge(destination: .library, backwards: true)
        let forward = PaneMotion.Source.edge(destination: .discussion, backwards: false)
        let right = CGPoint(x: 20, y: 2)
        let down = CGPoint(x: 2, y: 20)
        let diagonal = CGPoint(x: 19, y: 18)
        #expect(!PaneEdges.accepts(back, translation: down, velocity: right))
        #expect(!PaneEdges.accepts(back, translation: diagonal, velocity: .zero))
        #expect(!PaneEdges.accepts(forward, translation: right, velocity: .zero))
        #expect(!PaneEdges.accepts(back, translation: .zero, velocity: .zero))
        #expect(PaneEdges.accepts(back, translation: right, velocity: .zero))
        #expect(PaneEdges.accepts(back, translation: .zero, velocity: right))
    }

    @Test func verticalGesturesSwitchOnlyFromTheHeaderWithoutWrappingOrMovingTheCards() {
        let up = CGPoint(x: 0, y: -96)
        let down = CGPoint(x: 0, y: 96)
        let edge = PaneMotion.Source.edge(destination: .discussion, backwards: false)
        #expect(swipe(edge, by: up) == nil)
        #expect(swipe(.header(trail), by: down) == nil)
        #expect(swipe(.header(trail), by: up) == .review(second))
        let other = PaneTrail(
            focus: .discussion,
            hasDiscussion: true,
            selected: second,
            order: [first, second],
        )
        #expect(swipe(.header(other), by: down) == .review(first))
        #expect(swipe(.header(other), by: up) == nil)
    }

    @Test func draggingIsLimitedToOpenCardsAndCancelsOnReplacement() {
        let left = CGPoint(x: -120, y: 0)
        let source = PaneMotion.Source.header(trail)
        motion.begin(owner: owner, source: source, offset: left)
        motion.move(owner: owner, offset: left, width: 320)
        #expect(motion.translation == -120)
        #expect(motion.destination == .discussion)
        let changed = PaneTrail(
            focus: .review,
            hasDiscussion: false,
            selected: second,
            order: [first, second],
        )
        #expect(motion.end(
            owner: owner,
            source: .header(changed),
            offset: left,
            velocity: .zero,
            width: 320,
        ) == nil)
        #expect(!motion.dragging)
        #expect(motion.destination == nil)
        #expect(motion.translation == 0)
        #expect(swipe(.header(changed), by: left) == nil)
        #expect(swipe(.header(changed), by: CGPoint(x: 110, y: 0)) == .pane(.library))
    }

    @Test func cancelledPanCannotFinishOrInterruptTheNextGesture() {
        let right = CGPoint(x: 120, y: 0)
        let edge = PaneMotion.Source.edge(destination: .library, backwards: true)
        motion.begin(owner: owner, source: edge, offset: right)
        motion.move(owner: owner, offset: right, width: 320)
        motion.cancel(owner: owner)
        #expect(!motion.dragging)
        #expect(motion.translation == 0)
        let nextOwner = UUID()
        motion.begin(owner: nextOwner, source: edge, offset: right)
        #expect(motion
            .end(owner: owner, source: edge, offset: right, velocity: .zero, width: 320) == nil)
        #expect(motion.end(
            owner: nextOwner,
            source: edge,
            offset: right,
            velocity: .zero,
            width: 320,
        ) == .pane(.library))
    }

    @Test func zeroTranslationAtRecognitionStillLocksOntoTheFirstClearDirection() {
        let source = PaneMotion.Source.header(trail)
        motion.begin(owner: owner, source: source, offset: .zero)
        motion.move(owner: owner, offset: CGPoint(x: -35, y: 0), width: 320)
        #expect(motion.destination == .discussion)
        let release = CGPoint(x: -100, y: -140)
        #expect(motion.end(
            owner: owner,
            source: source,
            offset: release,
            velocity: .zero,
            width: 320,
        ) == .pane(.discussion))
    }

    @Test func smallMovementsAndAmbiguousSwipesDoNotNavigate() {
        #expect(swipe(.header(trail), by: CGPoint(x: 10, y: 2)) == nil)
        #expect(swipe(.header(trail), by: CGPoint(x: 90, y: -88)) == nil)
    }

    private func swipe(_ source: PaneMotion.Source, by offset: CGPoint) -> PaneMotion.Target? {
        motion.begin(owner: owner, source: source, offset: offset)
        motion.move(owner: owner, offset: offset, width: 320)
        if offset.x == 0 {
            #expect(!motion.dragging)
        }
        return motion.end(owner: owner, source: source, offset: offset, velocity: .zero, width: 320)
    }

    @Test func compactHeaderKeepsTheTrailAccessibleAndClosesOnlyTheLastCard() async throws {
        var visits: [ReviewPane] = []
        var closed: [ReviewPane] = []
        let header = ReviewPaneHeader(
            focus: .review,
            hasDiscussion: true,
            reviews: [PaneChoice(id: first, title: "Example #715", label: "#715")],
            selected: first,
            motion: motion,
            visit: { visits.append($0) },
            choose: { _ in },
            close: { closed.append($0) },
        )
        let host = UIHostingController(rootView: header
            .frame(width: 320)
            .reviewRoot()
            .dynamicTypeSize(.accessibility5))
        try await show(host) { _ in
            let window = try #require(host.view.window)
            for label in ["Library", "#715", "Discussion", "Close discussion"] {
                try await activateHostedButton(label, in: window) { $0 == label }
            }
            #expect(visits == [.library, .review, .discussion])
            #expect(closed == [.discussion])
        }
    }
}
