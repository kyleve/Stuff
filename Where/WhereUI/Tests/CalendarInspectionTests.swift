import SwiftUI
import Testing
import WhereCore
@testable import WhereUI

@MainActor
struct CalendarInspectionTests {
    private let first = CalendarDay(year: 2026, month: 10, day: 1)
    private let last = CalendarDay(year: 2026, month: 10, day: 31)
    private let next = CalendarDay(year: 2026, month: 11, day: 1)
    private let viewport = CGRect(x: 0, y: 0, width: 310, height: 200)

    private func layout(offset: CGFloat) -> CalendarZoomTransitionState.Measurement {
        .init(
            mode: .detail,
            frames: [
                .month(first): CGRect(x: 10, y: -offset, width: 290, height: 600),
                .month(next): CGRect(x: 10, y: 620 - offset, width: 290, height: 120),
            ],
            viewport: viewport,
            content: CGRect(x: 0, y: -offset, width: 310, height: 740),
        )
    }

    @Test func tapsRetargetVisibleDatesWithoutStartingADrag() {
        let inspection = CalendarInspection()
        let initial = inspection.liftTrigger
        let second = first.adding(days: 1)
        inspection.updateDays([
            first: CGRect(x: 20, y: 300, width: 40, height: 44),
            second: CGRect(x: 68, y: 300, width: 40, height: 44),
        ])
        inspection.updateLayout(layout(offset: 280))
        let firstPoint = CGPoint(x: 30, y: 40)
        let secondPoint = CGPoint(x: 80, y: 40)
        inspection.tap(at: CGPoint(x: 65, y: 40))
        #expect(inspection.target == nil)
        inspection.tap(at: firstPoint)
        #expect(inspection.target?.selection == first)
        inspection.drag(to: secondPoint)
        #expect(inspection.target?.selection == first)
        inspection.tap(at: secondPoint)
        #expect(inspection.target?.selection == second)
        #expect(inspection.target?.point == nil)
        inspection.lift()
        #expect(inspection.liftTrigger == initial)
        #expect(!inspection.isPinnedByLift)
    }

    @Test func stationaryHoldsOnTheSameDateEachPinExactlyOnce() {
        let inspection = CalendarInspection()
        let cell = CGRect(x: 20, y: 30, width: 44, height: 44)
        let press = CGPoint(x: cell.midX, y: cell.midY)
        inspection.updateDays([first: cell])
        inspection.updateLayout(layout(offset: 0))

        var expected = inspection.liftTrigger
        for _ in 0 ..< 2 {
            inspection.inspect(first, point: press)
            #expect(!inspection.isPinnedByLift)
            #expect(inspection.liftTrigger == expected)
            inspection.lift()
            expected.fire()
            #expect(inspection.liftTrigger == expected)
            #expect(inspection.isPinnedByLift)
            #expect(inspection.target?.selection == first)
            #expect(inspection.target?.rect == cell)
            #expect(inspection.target?.point == nil)
            inspection.lift()
            #expect(inspection.liftTrigger == expected)
        }

        inspection.tap(at: press)
        #expect(!inspection.isPinnedByLift)
        #expect(inspection.liftTrigger == expected)
    }

    @Test func remeasuringThePinnedDayDropsTheEffectWithoutReplayingIt() {
        let inspection = CalendarInspection()
        let cell = CGRect(x: 20, y: 30, width: 44, height: 44)
        let press = CGPoint(x: cell.midX, y: cell.midY)
        inspection.updateDays([first: cell])
        inspection.updateLayout(layout(offset: 0))
        inspection.inspect(first, point: press)
        inspection.lift()
        let lifted = inspection.liftTrigger
        inspection.updateLayout(layout(offset: 10))
        #expect(!inspection.isPinnedByLift)
        #expect(inspection.target?.selection == first)
        #expect(inspection.target?.rect == cell.offsetBy(dx: 0, dy: -10))
        inspection.updateLayout(layout(offset: 0))
        inspection.lift()
        #expect(!inspection.isPinnedByLift)
        #expect(inspection.liftTrigger == lifted)
    }

    @Test(arguments: [false, true])
    func losingTheTrackedCellCancelsTheLift(scrollAway: Bool) {
        let inspection = CalendarInspection()
        let initial = inspection.liftTrigger
        let press = CGPoint(x: 30, y: 40)
        inspection.updateDays([first: CGRect(x: 20, y: 30, width: 44, height: 44)])
        inspection.updateLayout(layout(offset: 0))
        inspection.inspect(first, point: press)
        #expect(inspection.target?.point == press)
        if scrollAway {
            inspection.updateLayout(layout(offset: 100))
        } else {
            inspection.updateDays([:])
        }
        inspection.lift()
        #expect(inspection.target == nil)
        #expect(inspection.liftTrigger == initial)
    }

    @Test func onlyMeasuredDaysRespondAndScrubbingRetainsTheLastDateThroughGaps() throws {
        let inspection = CalendarInspection()
        // A shortened first week followed by a row with taller cells.
        inspection.updateDays([
            first: CGRect(x: 240, y: 40, width: 40, height: 44),
            first.adding(days: 1): CGRect(x: 20, y: 92, width: 40, height: 62),
        ])
        inspection.updateLayout(layout(offset: 20))
        #expect(inspection.day(at: CGPoint(x: 35, y: 30)) == nil)
        #expect(inspection.day(at: CGPoint(x: 35, y: 140)) == nil)
        let press = CGPoint(x: 245, y: 30)
        let day = try #require(inspection.day(at: press))
        #expect(day == first)
        inspection.inspect(day, point: press)
        #expect(inspection.target?.rect.origin == CGPoint(x: 240, y: 20))
        #expect(inspection.previousDay == nil)
        let movement = CGPoint(x: 256, y: 43)
        inspection.drag(to: movement)
        #expect(inspection.target?.point == movement)
        inspection.drag(to: CGPoint(x: 200, y: 67))
        #expect(inspection.target?.selection == first)
        inspection.drag(to: CGPoint(x: 35, y: 128))
        inspection.lift()
        inspection.drag(to: press)
        #expect(inspection.target?.selection == first.adding(days: 1))
        #expect(inspection.target?.point == nil)
        #expect(inspection.previousDay == first)
        #expect(inspection.nextDay == nil)
        inspection.target = nil
        #expect(!inspection.isPinnedByLift)
        #expect(inspection.returnFocus == .month(first))
    }

    @Test func overviewCannotInspectStaleDetailFrames() {
        let inspection = CalendarInspection()
        let cell = CGRect(x: 20, y: 30, width: 44, height: 44)
        let point = CGPoint(x: cell.midX, y: cell.midY)
        inspection.updateDays([first: cell])
        inspection.updateLayout(layout(offset: 0))
        inspection.inspect(first)
        #expect(inspection.target?.selection == first)

        inspection.updateLayout(.init(
            mode: .overview,
            frames: [.month(first): viewport],
            viewport: viewport,
            content: viewport,
        ))
        #expect(inspection.target == nil)
        #expect(inspection.day(at: point) == nil)
        inspection.inspect(first)
        #expect(inspection.target == nil)
        #expect(inspection.returnFocus == nil)
    }

    @Test func cancelledPressCannotReopenOrRestoreFocus() {
        let inspection = CalendarInspection()
        let initial = inspection.liftTrigger
        inspection.updateDays([first: CGRect(x: 10, y: 30, width: 40, height: 50)])
        inspection.updateLayout(layout(offset: 0))
        let point = CGPoint(x: 20, y: 65)
        inspection.inspect(first, point: point)
        inspection.dismiss()
        inspection.drag(to: point)
        inspection.lift()
        #expect(inspection.liftTrigger == initial)
        #expect(inspection.target == nil)
        #expect(inspection.returnFocus == nil)
    }

    @Test func firstMiddleAndFinalRowsOfTallMonthsKeepTheMonthTarget() throws {
        let inspection = CalendarInspection()
        let middle = first.adding(days: 14)
        inspection.updateDays([
            first: CGRect(x: 40, y: 40, width: 44, height: 44),
            middle: CGRect(x: 40, y: 278, width: 44, height: 44),
            last: CGRect(x: 40, y: 510, width: 44, height: 44),
        ])
        inspection.updateLayout(layout(offset: 0))
        #expect(inspection.firstDayToInspect(in: first) == first)
        let command = try #require(inspection.reveal(middle))
        #expect(command.month == first)
        #expect(command.anchor == .center)
        #expect(inspection.target == nil)
        inspection.updateLayout(layout(offset: 200))
        #expect(inspection.firstDayToInspect(in: first) == middle)
        #expect(inspection.target?.selection == middle)
        #expect(inspection.target?.rect.midY == viewport.midY)
        #expect(inspection.reveal(first)?.anchor == .top)
        #expect(inspection.reveal(last)?.anchor == .bottom)
        inspection.updateLayout(layout(offset: 400))
        #expect(inspection.target?.selection == last)
        inspection.updateLayout(layout(offset: 560))
        #expect(inspection.target == nil)
        #expect(inspection.firstDayToInspect(in: first) == last)
    }

    @Test func revealCrossesMonthBoundaryAndCancelsWhenTheDestinationDisappears() {
        let inspection = CalendarInspection()
        let lastRect = CGRect(x: 20, y: 520, width: 44, height: 44)
        let nextRect = CGRect(x: 68, y: 665, width: 44, height: 44)
        inspection.updateDays([last: lastRect, next: nextRect])
        inspection.updateLayout(layout(offset: 400))
        inspection.inspect(last)
        #expect(inspection.nextDay == next)
        #expect(inspection.reveal(next)?.month == next)
        inspection.dismiss()
        inspection.updateLayout(layout(offset: 540))
        #expect(inspection.target == nil)
        inspection.updateLayout(layout(offset: 400))
        #expect(inspection.reveal(next)?.anchor == .center)
        inspection.updateDays([last: lastRect])
        inspection.updateLayout(layout(offset: 540))
        inspection.updateDays([last: lastRect, next: nextRect])
        #expect(inspection.target == nil)
        inspection.inspect(next)
        #expect(inspection.previousDay == last)
        #expect(inspection.nextDay == nil)
    }
}
