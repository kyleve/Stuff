import Foundation
import RegionKit
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct CalendarInspectionRangeTests {
    private func day(_ number: Int) -> CalendarDay {
        CalendarDay(year: PreviewSupport.year, month: 10, day: number)
    }

    private func grouped(
        _ month: CalendarMonth,
        _ report: YearReportModel,
        focus: Region? = nil,
    ) -> [CalendarInspectionRange] {
        let days = month.days.map {
            CalendarDayInspection(cell: $0, report: report, focusedRegion: focus)
        }
        let rows = CalendarInspectionRange.grouped(days)
        #expect(rows.flatMap { $0.id.days(through: $0.end) } == days.map(\.id))
        return rows
    }

    @Test func separateNoteSplitsAnOtherwiseIdenticalStayAndRejoinsOnRemoval() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let regions: [CalendarDay: Set<Region>] = Dictionary(uniqueKeysWithValues: (1 ... 31).map {
            (day($0), $0 <= 14 ? [.california] : [.newYork])
        })
        let month = try PresenceCalendar.month(
            year: PreviewSupport.year,
            month: 10,
            regionsByDay: regions,
            calendar: report.calendar,
            referenceDate: day(17).startOfDay(in: report.calendar),
            missingDates: [day(14)],
            flightDays: [],
        )
        func note(_ number: Int) -> Evidence {
            Evidence(
                kind: .email,
                capturedAt: day(number).startOfDay(in: report.calendar),
                note: "Reservation",
                contentType: .plainText,
            )
        }
        report.setEvidenceByDay([day(14): [note(14), note(14)]])
        let original = grouped(month, report)
        #expect(original.map(\.dates) == [
            day(1) ... day(13),
            day(14) ... day(14),
            day(15) ... day(31),
        ])
        #expect(original[1].first.attachmentCount == 2)
        #expect(original[1].first.needsAttention)
        report.setEvidenceByDay([day(14): [note(14)], day(20): [note(20)], day(21): [note(21)]])
        let split = grouped(month, report)
        #expect(split.map(\.end) == [13, 14, 19, 20, 21, 31].map(day))
        #expect(split.filter { $0.first.attachmentCount > 0 }.map(\.id) == [14, 20, 21].map(day))
        report.setEvidenceByDay([:])
        #expect(grouped(month, report).map(\.dates) == original.map(\.dates))
    }

    @Test func completedFlightAloneInterruptsAnEmptyRun() throws {
        let report = PreviewSupport.interruptedStayYearReportModel()
        let flight = try #require(report.completedFlights.first)
        let travel = CalendarDay(from: flight.startedAt, in: report.calendar)
        let month = try PresenceCalendar.month(
            year: travel.year,
            month: travel.month,
            regionsByDay: [:],
            calendar: report.calendar,
            referenceDate: report.referenceDate,
            flightDays: report.flightDayKeys,
        )
        let ranges = grouped(month, report)
        // The same observed travel can cross midnight in the report's timezone.
        #expect(ranges.count == report.flightDayKeys.count + 2)
        let row = try #require(ranges.first(where: { $0.id == travel }))
        #expect(row.dates == travel ... travel)
        #expect(row.first.flights == [flight])
    }

    @Test func sharedTravelDayReflectsBothPlansOnlyWhenBothAreVisible() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let month = try PresenceCalendar.month(
            year: PreviewSupport.year,
            month: 10,
            regionsByDay: [:],
            calendar: report.calendar,
            referenceDate: report.referenceDate,
            flightDays: [],
        )
        for boundary in [14, 15] {
            report.forecasts.setPlanning(.init(stays: [
                PreviewSupport.plannedStay(
                    region: .california,
                    from: day(1),
                    through: day(boundary),
                ),
                PreviewSupport.plannedStay(
                    region: .newYork,
                    from: day(boundary),
                    through: day(31),
                    id: UUID(),
                ),
            ], homeRegion: nil))
            let year = grouped(month, report)
            #expect(year.map(\.end) == [boundary - 1, boundary, 31].map(day))
            let shared = year[1].first
            #expect(Set(shared.presence.regions) == [.california, .newYork])
            #expect(shared.flights.isEmpty)
            #expect(shared.attachmentCount == 0)
            let state = grouped(month, report, focus: .california)
            #expect(state.map(\.end) == [boundary, 31].map(day))
            #expect(state[1].first.presence.regions.isEmpty)
        }
        let hidden = PreviewSupport.plannedStayYearReportModel(showsEstimatedTimeAndPlanning: false)
        hidden.forecasts.setPlanning(report.forecasts.planning)
        #expect(grouped(month, hidden).map(\.dates) == [day(1) ... day(31)])
    }

    @Test func possibleHomeAndCertainPlansSplitIdenticalRegionColors() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let stay = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .newYork,
            arrival: .init(earliest: day(3), latest: day(5)),
            departure: .init(exact: day(12)),
        )
        report.forecasts.setPlanning(.init(stays: [stay], homeRegion: .california))
        let month = try PresenceCalendar.month(
            year: PreviewSupport.year,
            month: 10,
            regionsByDay: [:],
            calendar: report.calendar,
            referenceDate: report.referenceDate,
            flightDays: [],
        )
        let home = grouped(month, report, focus: .california)
        #expect(home.map(\.end) == [2, 4, 12, 31].map(day))
        #expect(home[0].first.presence.memberships[.california] == .homeAssumed(.certain))
        #expect(home[1].first.presence.memberships[.california] == .homeAssumed(.possible))
        let planned = grouped(month, report, focus: .newYork)
        #expect(planned[1].first.presence.memberships[.newYork] == .planned(.possible))
        #expect(planned[2].first.presence.memberships[.newYork] == .planned(.certain))
    }

    @Test func emptyLeapMonthAndFullyFlaggedMonthKeepEveryDay() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let first = CalendarDay(year: 2024, month: 2, day: 1)
        let all = first.days(through: first.adding(days: 28))
        for flagged in [false, true] {
            let month = try PresenceCalendar.month(
                year: 2024,
                month: 2,
                regionsByDay: [:],
                calendar: report.calendar,
                referenceDate: report.referenceDate,
                missingDates: flagged ? Set(all) : [],
                flightDays: [],
            )
            let ranges = grouped(month, report)
            #expect(ranges.count == (flagged ? 29 : 1))
        }
    }
}
