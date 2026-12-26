import Foundation
import WhereCore

/// Only the first phone records before midnight. Both miss the same part of
/// the flight, and only the second has to wait days for ground evidence.
struct FlightHistoryFixture {
    let first: FlightAssessment
    let waiting: FlightAssessment
    let second: FlightAssessment
    let periods: [DateInterval]

    var journey: FlightJourney {
        FlightJourney(members: [first, second])
    }

    init(overnightInto day: CalendarDay, calendar: Calendar) {
        let midnight = day.startOfDay(in: calendar)
        let departure = midnight.addingTimeInterval(-1800)
        let gapStart = midnight.addingTimeInterval(3600)
        let gapEnd = midnight.addingTimeInterval(5400)
        let end = midnight.addingTimeInterval(10800)
        let ground = day.adding(days: 2).startOfDay(in: calendar)
        periods = [
            DateInterval(start: departure, end: gapStart),
            DateInterval(start: gapEnd, end: end),
        ]

        func recording(
            id: FlightAssessment.ID,
            start: Date,
            progress: FlightAssessment.Progress,
        ) -> FlightAssessment {
            FlightAssessment(
                id: id,
                startedAt: start,
                lastObservationAt: progress.arrival?.confirmedAt ?? end,
                lastFlightAt: end,
                airborneSampleIDs: [],
                groundSampleIDs: [],
                peakSpeedKMH: 900,
                progress: progress,
                inferredEndpoints: [],
                supportedIntervals: [
                    .init(start: start, end: gapStart, kind: .observedMotion),
                    .init(start: gapEnd, end: end, kind: .observedMotion),
                ],
            )
        }
        let firstID = FlightAssessment.ID(
            recordingSource: .device(.init(rawValue: UUID())),
            departureSampleID: UUID(),
        )
        first = recording(
            id: firstID,
            start: departure,
            progress: .completed(arrival: .observedGround(
                firstObservedAt: end,
                confirmedAt: end.addingTimeInterval(600),
            )),
        )
        waiting = recording(id: firstID, start: departure, progress: .awaitingArrival)
        second = recording(
            id: .init(recordingSource: .device(.init(rawValue: UUID())), departureSampleID: UUID()),
            start: midnight,
            progress: .completed(arrival: .uncertainTiming(
                lastSupportedTravelAt: end,
                firstObservedAt: ground,
                confirmedAt: ground.addingTimeInterval(600),
            )),
        )
    }
}
