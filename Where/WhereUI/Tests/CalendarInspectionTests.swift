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
        inspection.inspect(.day(day), point: press)
        #expect(inspection.target?.rect.origin == CGPoint(x: 240, y: 20))
        #expect(inspection.previousDay == nil)
        let movement = CGPoint(x: 256, y: 43)
        inspection.drag(to: movement)
        #expect(inspection.target?.point == movement)
        inspection.drag(to: CGPoint(x: 200, y: 67))
        #expect(inspection.target?.selection == .day(first))
        inspection.drag(to: CGPoint(x: 35, y: 128))
        inspection.lift()
        inspection.drag(to: press)
        #expect(inspection.target?.selection == .day(first.adding(days: 1)))
        #expect(inspection.target?.point == nil)
        #expect(inspection.previousDay == first)
        #expect(inspection.nextDay == nil)
        inspection.target = nil
        #expect(inspection.returnFocus == .month(first))
    }

    @Test func inspectingPartiallyVisibleMonthsUsesTheTileAndDismissesOnRemoval() {
        let inspection = CalendarInspection()
        let october = CGRect(x: 8, y: -70, width: 140, height: 100)
        let november = CGRect(x: 160, y: 170, width: 140, height: 100)
        inspection.updateLayout(.init(
            mode: .overview,
            frames: [.month(first): october, .month(next): november],
            viewport: viewport,
            content: viewport,
        ))
        inspection.inspect(.month(first))
        #expect(inspection.target?.rect == october)
        #expect(inspection.target?.viewport == viewport)
        #expect(inspection.day(at: CGPoint(x: 40, y: 10)) == nil)
        inspection.inspect(.month(next))
        #expect(inspection.target?.rect == november)
        #expect(inspection.returnFocus == nil)
        inspection.target = nil
        #expect(inspection.returnFocus == .month(next))
        inspection.inspect(.month(first))
        inspection.updateLayout(.init(
            mode: .overview,
            frames: [.month(next): november],
            viewport: viewport,
            content: viewport,
        ))
        #expect(inspection.target == nil)
        #expect(inspection.returnFocus == nil)
    }

    @Test func cancelledPressCannotReopenOrRestoreFocus() {
        let inspection = CalendarInspection()
        inspection.updateDays([first: CGRect(x: 10, y: 30, width: 40, height: 50)])
        inspection.updateLayout(layout(offset: 0))
        let point = CGPoint(x: 20, y: 65)
        inspection.inspect(.day(first), point: point)
        inspection.dismiss()
        inspection.drag(to: point)
        inspection.lift()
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
        #expect(inspection.target?.selection == .day(middle))
        #expect(inspection.target?.rect.midY == viewport.midY)
        #expect(inspection.reveal(first)?.anchor == .top)
        #expect(inspection.reveal(last)?.anchor == .bottom)
        inspection.updateLayout(layout(offset: 400))
        #expect(inspection.target?.selection == .day(last))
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
        inspection.inspect(.day(last))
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
        inspection.inspect(.day(next))
        #expect(inspection.previousDay == last)
        #expect(inspection.nextDay == nil)
    }
}
