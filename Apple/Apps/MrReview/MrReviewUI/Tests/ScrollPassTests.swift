import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ScrollPassTests {
    private let review = ProgressReview.pull(PullReader(PullRuleExample().review).destination())

    private func file(_ section: Int) -> ScrollPass.File {
        let id = "file-\(section)"
        let target = ProgressTarget(review: review, fileID: id, fingerprint: id, generation: UUID())
        return .init(section: section, version: 1, target: target)
    }

    private struct Viewport {
        private let start = ContinuousClock.Instant.now
        private var pass = ScrollPass()

        mutating func show(
            _ file: ScrollPass.File,
            top: CGFloat,
            end: CGFloat?,
            ms: Int,
            motion: PullScrollInput.Motion = .reading,
            atStart: Bool = true,
        ) -> ProgressTarget? {
            pass.update(
                file: file,
                leadingSection: file.section,
                atStart: atStart,
                visibleEnd: end,
                top: top,
                height: 400,
                motion: motion,
                now: start + .milliseconds(ms),
            )
        }
    }

    @Test func readingForwardFinishesOnlyTheFileThatPassedAboveTheViewport() {
        var view = Viewport()
        let first = file(1)
        #expect(view.show(first, top: 0, end: nil, ms: 0, motion: .stationary) == nil)
        #expect(view.show(first, top: 160, end: 420, ms: 300, atStart: false) == nil)
        #expect(view.show(first, top: 320, end: 420, ms: 600, atStart: false) == nil)
        #expect(view.show(file(2), top: 425, end: nil, ms: 900) == first.target)
    }

    @Test(arguments: [CGFloat?.none, 125])
    func changingSectionsRequiresAnObservedEndAboveTheNewTop(end: CGFloat?) {
        var view = Viewport()
        #expect(view.show(file(1), top: 0, end: end, ms: 0) == nil)
        #expect(view.show(file(2), top: 120, end: 220, ms: 500) == nil)
    }

    @Test func momentumCanFinishTheCurrentFileButCannotStartTheNextOne() {
        var view = Viewport()
        let first = file(1)
        #expect(view.show(first, top: 0, end: 100, ms: 0) == nil)
        let second = file(2)
        let result = view.show(second, top: 100, end: 200, ms: 400, motion: .coasting)
        #expect(result == first.target)
        // A new layout at the same offset isn't another user gesture.
        #expect(view.show(second, top: 100, end: 200, ms: 401, motion: .stationary) == nil)
        #expect(view.show(file(3), top: 200, end: 300, ms: 800, motion: .coasting) == nil)
    }

    @Test func flyingPastAShortFileOrJumpingAcrossFilesDoesNotFinishThem() {
        var view = Viewport()
        #expect(view.show(file(1), top: 0, end: 100, ms: 0) == nil)
        #expect(view.show(file(2), top: 100, end: 200, ms: 349) == nil)
        #expect(view.show(file(8), top: 700, end: 800, ms: 900) == nil)
    }

    @Test(arguments: [PullScrollInput.Motion.bypass, .stationary])
    func layoutAndProgrammaticMovementCannotFinishAFile(motion: PullScrollInput.Motion) {
        var view = Viewport()
        #expect(view.show(file(1), top: 0, end: 100, ms: 0) == nil)
        #expect(view.show(file(2), top: 100, end: 200, ms: 500, motion: motion) == nil)
    }

    @Test func changingTheTargetOrPatchInvalidatesThePreviousVisit() {
        let first = file(1)
        let reloaded = ScrollPass.File(section: 1, version: 2, target: first.target)
        for replacement in [reloaded, file(1)] {
            var view = Viewport()
            #expect(view.show(first, top: 0, end: 100, ms: 0) == nil)
            #expect(view.show(replacement, top: 50, end: 100, ms: 400, atStart: false) == nil)
            #expect(view.show(file(2), top: 100, end: 200, ms: 900) == nil)
        }
    }

    @Test func onlyThePanOffsetAndItsMomentumCountAsReading() {
        var scroll = PullScrollInput()
        scroll.begin(nearIndicator: false)
        scroll.moved(to: 10, panning: true, coasting: false, speed: 250, height: 400)
        #expect(scroll.consume(at: 10) == .reading)
        #expect(scroll.consume(at: 10) == .stationary)
        scroll.moved(to: 20, panning: false, coasting: true, speed: 150, height: 400)
        #expect(scroll.consume(at: 20) == .coasting)
        scroll.moved(to: 30, panning: false, coasting: true, speed: 100, height: 400)
        #expect(scroll.consume(at: 35) == .bypass)
        scroll.moved(to: 40, panning: false, coasting: false, speed: 0, height: 400)
        #expect(scroll.consume(at: 40) == .bypass)
    }

    @Test func indicatorDragScrollToTopAndFlingBypassReadingEvenAsTheySlow() {
        var scroll = PullScrollInput()
        scroll.begin(nearIndicator: true)
        scroll.moved(to: 10, panning: true, coasting: false, speed: 100, height: 400)
        #expect(scroll.consume(at: 10) == .bypass)
        scroll.begin(nearIndicator: false)
        scroll.moved(to: 20, panning: true, coasting: false, speed: 100, height: 400)
        scroll.cancel()
        #expect(scroll.consume(at: 20) == .bypass)
        scroll.begin(nearIndicator: false)
        scroll.moved(to: 30, panning: true, coasting: false, speed: -1300, height: 400)
        #expect(scroll.consume(at: 30) == .bypass)
        scroll.moved(to: 40, panning: false, coasting: true, speed: 50, height: 400)
        #expect(scroll.consume(at: 40) == .bypass)
    }
}
