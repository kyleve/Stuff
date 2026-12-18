import Foundation
import RegionKit
@_spi(Testing) import WhereCore
@testable import WhereUI

/// Deterministic production-shaped fixtures shared by the planning model tests.
@MainActor
enum PlanningTestSupport {
    static let today = CalendarDay(year: 2026, month: 9, day: 13)

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    static var now: Date {
        today.startOfDay(in: calendar)
    }

    static func report(store: any WhereStore, today: CalendarDay = today) -> YearReportModel {
        let referenceDate = today.startOfDay(in: calendar)
        return YearReportModel(
            services: WhereServices.forTesting(
                store: store,
                locationSource: ScriptedLocationSource(),
                now: { referenceDate },
            ),
            selectedYear: today.year,
            preferences: makePreferences(),
            now: { referenceDate },
        )
    }

    static func sharedDayEditor() async throws -> PlannedStayEditorModel {
        let arrival = CalendarDay(year: 2026, month: 7, day: 15)
        let shared = CalendarDay(year: 2026, month: 8, day: 15)
        let report = try report(store: SwiftDataStore.inMemory(), today: arrival)
        let first = try stay(region: .newYork, from: arrival, through: shared)
        let next = try stay(region: .california, from: shared, through: shared.adding(days: 7))
        try await report.forecasts.create(stay: first)
        try await report.forecasts.create(stay: next)
        await report.forecasts.refresh()
        return PlannedStayEditorModel(report: report, mode: .edit(first))
    }

    static func stay(
        region: Region,
        from arrival: CalendarDay,
        through departure: CalendarDay,
    ) throws -> PlannedStay {
        try PlannedStay(
            id: PlannedStay.ID(rawValue: UUID()),
            region: region,
            arrival: .init(exact: arrival),
            departure: .init(exact: departure),
        )
    }
}
