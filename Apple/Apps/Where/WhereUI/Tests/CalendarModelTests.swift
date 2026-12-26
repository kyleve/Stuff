import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct CalendarModelTests {
    @Test func onlyTheCurrentYearExtendsAndOnlyThroughNextDecember() {
        let today = CalendarDay(year: 2026, month: 12, day: 31)
        let stay = PreviewSupport.plannedStay(
            region: .newYork,
            from: .init(year: 2027, month: 11, day: 29),
            through: .init(year: 2028, month: 1, day: 2),
        )
        let planning = PlanningSnapshot(stays: [stay], homeRegion: nil)
        let current = YearPlanning(planning: planning, year: today.year, today: today)
        #expect(current.range.upperBound == CalendarDay.lastDay(ofYear: 2027))
        #expect(current.additionalMonths.map(\.month) == Array(1 ... 12))
        for year in [2025, 2027] {
            let selected = YearPlanning(planning: planning, year: year, today: today)
            #expect(selected.range == CalendarDay.yearRange(year))
            #expect(selected.additionalMonths.isEmpty)
        }
    }

    @Test func onlyYourYearExtendsThroughTheLastEstimateAndTracksEdits() throws {
        let report = PreviewSupport.newYearItinerary()
        let model = CalendarModel(report: report, persistenceKey: .year)
        let yearReport = try #require(report.report)
        let load = model.loadID(for: yearReport, focusedRegion: nil)
        let months = try model.months(for: load).get()
        let nextYear = report.selectedYear + 1
        let january = CalendarDay(year: nextYear, month: 1, day: 1)
        let february = CalendarDay(year: nextYear, month: 2, day: 1)
        let march = CalendarDay(year: nextYear, month: 3, day: 1)
        let extra = months.filter { $0.year == nextYear }
        #expect(extra.map(\.firstCalendarDay) == [january, february, march])
        #expect(extra.allSatisfy { $0.regionTotals.isEmpty })
        let emptyMonth = try #require(extra.first { $0.firstCalendarDay == february })
        let withoutHome = try #require(report.yearPlanning)
        #expect(withoutHome.summaries(in: emptyMonth).isEmpty)
        let visible = CalendarModel.visibleMonths(months, report: report, focusedRegion: nil)
        #expect(visible.map(\.firstCalendarDay) == months.map(\.firstCalendarDay))
        let focused = model.loadID(for: yearReport, focusedRegion: .newYork)
        #expect(try model.months(for: focused).get().allSatisfy { $0.year == report.selectedYear })

        let stays = report.forecasts.planning.stays
        report.forecasts.setPlanning(PlanningSnapshot(stays: stays, homeRegion: .ontario))
        let withHome = model.loadID(for: yearReport, focusedRegion: nil)
        #expect(load == withHome)
        let lastMonth = try #require(extra.last)
        let planning = try #require(report.yearPlanning)
        #expect(planning.summaries(in: emptyMonth).map(\.region) == [.ontario])
        #expect(planning.summaries(in: lastMonth).map(\.region) == [.newYork])
        #expect(planning.presence(on: march.adding(days: 6))?
            .membership(in: .newYork) == .planned(.certain))
        #expect(planning.presence(on: march.adding(days: 7)) == nil)

        report.forecasts.setPlanning(PlanningSnapshot(stays: [], homeRegion: .ontario))
        #expect(model.loadID(for: yearReport, focusedRegion: nil).additionalMonths.isEmpty)
    }

    @Test func aFirstTripNextMarchKeepsEveryInterveningMonthAvailable() throws {
        let report = PreviewSupport.plannedStayYearReportModel()
        let nextYear = report.selectedYear + 1
        let march = PreviewSupport.plannedStay(
            region: .newYork,
            from: .init(year: nextYear, month: 3, day: 1),
            through: .init(year: nextYear, month: 3, day: 7),
        )
        report.forecasts.setPlanning(PlanningSnapshot(stays: [march], homeRegion: nil))
        let model = CalendarModel(report: report, persistenceKey: .year)
        let yearReport = try #require(report.report)
        let load = model.loadID(for: yearReport, focusedRegion: nil)
        let months = try model.months(for: load).get()
        let visible = CalendarModel.visibleMonths(months, report: report, focusedRegion: nil)
        #expect(visible.map(\.month) == Array(1 ... 12) + [1, 2, 3])
    }

    @Test func preferencesRemainIndependentAcrossRecreationAndYearChanges() async {
        let report = PreviewSupport.loadedYearReportModel()
        let california = CalendarModel(report: report, persistenceKey: .region(.california))
        let newYork = CalendarModel(report: report, persistenceKey: .region(.newYork))
        california.setOverview(true)
        newYork.setOverview(false)
        #expect(CalendarModel(report: report, persistenceKey: .region(.california))
            .isOverview(fallback: false))
        await report.select(year: report.selectedYear - 1)
        #expect(california.isOverview(fallback: false))
        #expect(!newYork.isOverview(fallback: true))
        let sessionOnly = CalendarModel(report: report, persistenceKey: nil)
        sessionOnly.setOverview(true)
        #expect(!sessionOnly.isOverview(fallback: false))
    }

    @Test func overviewAvailabilityMatchesDetailedPlanningVisibility() throws {
        let report = PreviewSupport.plannedStayYearReportModel()
        let yearReport = try #require(report.report)
        let months = try yearReport.calendarMonths(
            calendar: report.calendar,
            referenceDate: report.referenceDate,
            flightDays: [],
        )
        let visible = CalendarModel.visibleMonths(
            months,
            report: report,
            focusedRegion: nil,
        )
        #expect(months.count == 12)
        #expect(visible.contains { $0.month > 7 })
        let hidden = PreviewSupport.plannedStayYearReportModel(showsEstimatedTimeAndPlanning: false)
        let hiddenMonths = CalendarModel.visibleMonths(
            months,
            report: hidden,
            focusedRegion: nil,
        )
        #expect(hiddenMonths.map(\.month) == Array(1 ... 7))
    }
}
