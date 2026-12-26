import Foundation
import WhereCore

/// The calendar and timeline share one projection of the scan, independent of
/// whether any of the day's correction proposals are still visible.
struct FlightHistory {
    struct Journey: Identifiable, Hashable {
        let id: FlightJourney.ID
        let startedAt: Date
        let periods: [DateInterval]
        let days: Set<CalendarDay>
        let arrival: FlightAssessment.Arrival

        fileprivate init?(_ journey: FlightJourney, calendar: Calendar) {
            guard let arrival = journey.progress.arrival,
                  let first = journey.completedPeriods.first else { return nil }
            id = journey.id
            // The phone confirming arrival may have missed the start. A pending
            // recording may begin earlier still, but cannot extend history.
            startedAt = first.start
            periods = journey.completedPeriods
            days = journey.completedDays(in: calendar)
            self.arrival = arrival
        }

        static func chronological(_ lhs: Self, _ rhs: Self) -> Bool {
            lhs.startedAt == rhs.startedAt ? lhs.id < rhs.id : lhs.startedAt < rhs.startedAt
        }
    }

    let journeys: [Journey]
    let byDay: [CalendarDay: [Journey]]

    init() {
        journeys = []
        byDay = [:]
    }

    init(_ groups: [FlightJourney], calendar: Calendar) {
        var seen: Set<FlightJourney.ID> = []
        journeys = groups.compactMap { group -> Journey? in
            guard let journey = Journey(group, calendar: calendar),
                  seen.insert(journey.id).inserted else { return nil }
            return journey
        }.sorted(by: Journey.chronological)
        var index: [CalendarDay: [Journey]] = [:]
        for journey in journeys {
            for day in journey.days {
                index[day, default: []].append(journey)
            }
        }
        byDay = index
    }
}
