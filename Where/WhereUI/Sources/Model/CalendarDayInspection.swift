import Foundation
import RegionKit
import WhereCore

extension YearReportModel.LoadState {
    var isReportUnavailable: Bool {
        if case .failed(.reportUnavailable) = self {
            return true
        }
        return false
    }
}

extension YearReportModel {
    /// A failed refresh can leave the last good grid for this year visible.
    /// A failed clear leaves the source data intact and has its own error UI.
    var hasCalendarInspectionFailure: Bool {
        loadState.isReportUnavailable || evidenceError != nil || dataIssueScanError != nil
            || (showsEstimatedTimeAndPlanning && forecasts.loadFailure != nil)
    }

    func retryCalendarInspection() async {
        if loadState.isReportUnavailable {
            await refresh()
        }
        if evidenceError != nil {
            await refreshEvidenceDayKeys()
        }
        if dataIssueScanError != nil {
            await rescanForIssues()
        }
        if showsEstimatedTimeAndPlanning, forecasts.loadFailure != nil {
            await forecasts.refresh()
        }
    }
}

/// The grid, day card and month ranges use the same visible planning memberships.
/// A plan that happens to share a region with a recorded visit is still a distinct fact.
struct CalendarDayPresence: Equatable {
    let recorded: Set<Region>
    let memberships: [Region: PlanningDayPresence.Membership]

    init(
        cell: CalendarDayCell,
        planned: PlanningDayPresence?,
        focusedRegion: Region?,
    ) {
        // CalendarMonth normally contains pre-filtered cells. Keep the same
        // restriction if a caller shares an unfiltered month across calendars.
        recorded = Set(cell.regions.filter { focusedRegion == nil || $0 == focusedRegion })
        guard let planned else {
            memberships = [:]
            return
        }
        var regions = planned.possibleRegions
        if let home = planned.homeAssumption {
            regions.insert(home.region)
        }
        if let focusedRegion {
            regions = regions.intersection([focusedRegion])
        }
        memberships = Dictionary(uniqueKeysWithValues: regions.compactMap { region in
            planned.membership(in: region).map { (region, $0) }
        })
    }

    var regions: [Region] {
        Region.inCanonicalOrder(recorded.union(memberships.keys))
    }
}

/// Date-wide actions stay available when the calendar filters presence by region.
struct CalendarDayInspection: Identifiable {
    let id: CalendarDay
    let presence: CalendarDayPresence
    let needsAttention: Bool
    let flights: [FlightAssessment]
    let attachmentCount: Int

    @MainActor
    init(cell: CalendarDayCell, report: YearReportModel, focusedRegion: Region?) {
        let day = CalendarDay(from: cell.date, in: report.calendar)
        id = day
        presence = CalendarDayPresence(
            cell: cell,
            planned: report.showsEstimatedTimeAndPlanning ? report.forecasts
                .plannedPresence(on: day) : nil,
            focusedRegion: focusedRegion,
        )
        needsAttention = cell.needsAttention
        flights = report.calendarFlights[day] ?? []
        attachmentCount = report.evidenceByDay[day]?.count ?? 0
    }

    static func flightsByDay(
        _ flights: [FlightAssessment],
        calendar: Calendar,
    ) -> [CalendarDay: [FlightAssessment]] {
        var result: [CalendarDay: [FlightAssessment]] = [:]
        var seen: Set<FlightAssessment.ID> = []
        for flight in flights.sorted(by: PresenceJourneyItem.flightOrder) {
            guard !flight.isPending, seen.insert(flight.id).inserted else { continue }
            // A late ground confirmation must not fill gaps in supported travel.
            for day in flight.completedDays(in: calendar) {
                result[day, default: []].append(flight)
            }
        }
        return result
    }
}
