import Foundation
import Testing
import WhereCore
@testable import WhereUI

struct YearRibbonLayoutTests {
    @Test(arguments: [2024, 2026])
    func readingBracketsUseBothInclusiveDayEdgesAndRejectAnotherYear(year: Int) throws {
        let calendar = Calendar(identifier: .gregorian)
        let size = CGSize(width: 240, height: 18)
        let days = calendar.dayCount(ofYear: year)
        let width = size.width / CGFloat(days)
        func span(_ first: CalendarDay, _ last: CalendarDay) throws -> CGRect {
            let stay = RegionStint(
                region: .california,
                start: first.startOfDay(in: calendar),
                end: last.startOfDay(in: calendar),
                dayCount: first.days(through: last).count,
            )
            #expect(YearRibbonLayout
                .stayRect(stay, year: year + 1, calendar: calendar, size: size) == nil)
            return try #require(YearRibbonLayout.stayRect(
                stay,
                year: year,
                calendar: calendar,
                size: size,
            ))
        }

        let january = CalendarDay(year: year, month: 1, day: 1)
        let december = CalendarDay(year: year, month: 12, day: 31)
        let first = try span(january, january)
        let last = try span(december, december)
        #expect(first.minX == 0)
        #expect(first.width == width)
        #expect(abs(last.maxX - size.width) < 0.0001)
        #expect(abs(last.width - width) < 0.0001)

        let march = CalendarDay(year: year, month: 3, day: 1)
        let visit = try span(march.adding(days: -1), march)
        let precedingDays = year == 2024 ? 59 : 58
        #expect(abs(visit.minX - width * CGFloat(precedingDays)) < 0.0001)
        #expect(abs(visit.width - width * 2) < 0.0001)
        #expect(visit.height == size.height)
    }

    @Test func mapsEachDayToItsExactCalendarWidth() {
        let rect = YearRibbonLayout.segmentRect(
            ordinal: 32,
            daysInYear: 365,
            size: CGSize(width: 365, height: 18),
            lane: 0,
            laneCount: 1,
        )

        #expect(rect == CGRect(x: 31, y: 0, width: 1, height: 18))
    }

    @Test func leavesMissingDaysBetweenRecordedSegmentsUnpainted() {
        let size = CGSize(width: 365, height: 18)
        let beforeGap = YearRibbonLayout.segmentRect(
            ordinal: 3,
            daysInYear: 365,
            size: size,
            lane: 0,
            laneCount: 1,
        )
        let afterGap = YearRibbonLayout.segmentRect(
            ordinal: 6,
            daysInYear: 365,
            size: size,
            lane: 0,
            laneCount: 1,
        )

        #expect(afterGap.minX - beforeGap.maxX == 2)
    }

    @Test func dividesMultiRegionDaysIntoEqualLanes() {
        let rect = YearRibbonLayout.segmentRect(
            ordinal: 1,
            daysInYear: 366,
            size: CGSize(width: 366, height: 18),
            lane: 1,
            laneCount: 3,
        )

        #expect(rect == CGRect(x: 0, y: 6, width: 1, height: 6))
    }
}
