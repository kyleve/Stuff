import Foundation
import RegionKit
import Testing
import WhereCore
@testable import WhereUI

struct PresenceJourneyItemTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ day: Int, month: Int = 1, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func flight(
        day: Int,
        month: Int = 1,
        hour: Int = 12,
        pending: Bool = false,
        departureSampleID: UUID = UUID(),
    ) -> FlightAssessment {
        FlightAssessment(
            id: .init(recordingSource: .legacy, departureSampleID: departureSampleID),
            startedAt: date(day, month: month, hour: hour),
            lastObservationAt: date(
                day,
                month: month,
                hour: hour + 2,
            ),
            lastFlightAt: date(day, month: month, hour: hour + 1),
            airborneSampleIDs: [],
            groundSampleIDs: [],
            peakSpeedKMH: 900,
            progress: pending ? .awaitingArrival : .completed(arrival: .observedGround(
                firstObservedAt: date(day, month: month, hour: hour + 2),
                confirmedAt: date(day, month: month, hour: hour + 2),
            )),
            inferredEndpoints: [],
            supportedIntervals: [.init(
                start: date(day, month: month, hour: hour),
                end: date(day, month: month, hour: hour + 1),
                kind: .observedMotion,
            )],
        )
    }

    @Test func uncertainArrivalKeepsTheFlightWithoutSplittingUnobservedDays() throws {
        let original = flight(day: 3)
        let uncertain = FlightAssessment(
            id: original.id,
            startedAt: original.startedAt,
            lastObservationAt: date(7),
            lastFlightAt: original.lastFlightAt,
            airborneSampleIDs: [],
            groundSampleIDs: [],
            peakSpeedKMH: 900,
            progress: .completed(arrival: .uncertainTiming(
                lastSupportedTravelAt: original.lastFlightAt,
                firstObservedAt: date(7),
                confirmedAt: date(7, hour: 1),
            )),
            inferredEndpoints: [],
            supportedIntervals: original.supportedIntervals,
        )
        let history = FlightHistory([FlightJourney(uncertain)], calendar: calendar)
        let journey = try #require(history.journeys.first)
        #expect(journey.days == [CalendarDay(
            year: 2026,
            month: 1,
            day: 3,
        )])
        #expect(PresenceJourneyItem.items(
            stints: [],
            flightHistory: history,
            year: 2026,
            calendar: calendar,
        ) == [.flight(journey)])
    }

    @Test func splitsOverlappingStaysWithoutChangingAnyRegionDay() throws {
        let stints = [Region.california, .newYork].map {
            RegionStint(region: $0, start: date(1), end: date(5), dayCount: 5)
        }
        let flight = FlightJourney(flight(day: 3))
        let history = FlightHistory([flight, flight], calendar: calendar)
        let journey = try #require(history.journeys.first)
        let items = PresenceJourneyItem.items(
            stints: stints,
            flightHistory: history,
            year: 2026,
            calendar: calendar,
        )
        try #require(items.count == 5)
        #expect(items[2] == .flight(journey))
        for region in [Region.california, .newYork] {
            let segments = items.compactMap { item -> RegionStint? in
                if case let .stay(stint) = item, stint.region == region {
                    return stint
                }
                return nil
            }
            #expect(segments.map(\.dayCount) == [2, 3])
            #expect(segments.first?.end == date(2))
            #expect(segments.last?.start == date(3))
        }
        #expect(Set(items.map(\.id)).count == items.count)
    }

    @Test(arguments: ["America/Los_Angeles", "America/New_York", "UTC"])
    func departureOnLastStayDaySeparatesCaliforniaAndNewYork(timeZone: String) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZone))
        let start = CalendarDay(year: 2026, month: 9, day: 20)
        let departure = CalendarDay(year: 2026, month: 10, day: 14)
        let end = CalendarDay(year: 2026, month: 10, day: 23)
        let days = start.days(through: end).map { day in
            var regions: Set<Region> = []
            if day <= departure {
                regions.insert(.california)
            }
            if day == start || day >= departure {
                regions.insert(.newYork)
            }
            return DayPresence(day: day, regions: regions)
        }
        let report = YearReport(year: 2026, days: days, totals: [:])
        let stints = PresenceTimeline.stints(from: report, calendar: calendar)
        let departedAt = try #require(calendar.date(
            bySettingHour: 12,
            minute: 0,
            second: 0,
            of: departure.startOfDay(in: calendar),
        ))
        let arrivedAt = try #require(calendar.date(byAdding: .hour, value: 6, to: departedAt))
        let flight = FlightAssessment(
            id: .init(recordingSource: .legacy, departureSampleID: UUID()),
            startedAt: departedAt,
            lastObservationAt: arrivedAt,
            lastFlightAt: departedAt,
            airborneSampleIDs: [],
            groundSampleIDs: [],
            peakSpeedKMH: 900,
            progress: .completed(arrival: .observedGround(
                firstObservedAt: arrivedAt,
                confirmedAt: arrivedAt,
            )),
            inferredEndpoints: [],
            supportedIntervals: [.init(start: departedAt, end: arrivedAt, kind: .observedMotion)],
        )

        let history = FlightHistory([FlightJourney(flight)], calendar: calendar)
        let journey = try #require(history.journeys.first)
        let items = PresenceJourneyItem.items(
            stints: stints,
            flightHistory: history,
            year: 2026,
            calendar: calendar,
        )

        #expect(items == [
            .stay(RegionStint(
                region: .newYork,
                start: start.startOfDay(in: calendar),
                end: start.startOfDay(in: calendar),
                dayCount: 1,
            )),
            .stay(RegionStint(
                region: .california,
                start: start.startOfDay(in: calendar),
                end: departure.startOfDay(in: calendar),
                dayCount: 25,
            )),
            .flight(journey),
            .stay(RegionStint(
                region: .newYork,
                start: departure.startOfDay(in: calendar),
                end: end.startOfDay(in: calendar),
                dayCount: 10,
            )),
        ])
        #expect(Set(items.map(\.id)).count == items.count)
    }

    @Test(arguments: [false, true])
    func shorterVisitInterruptsNewYorkBeforeTheSeptember20Flight(reversed: Bool) throws {
        let days = (13 ... 23).map { day in
            var regions: Set<Region> = []
            if day <= 20 {
                regions.insert(.newYork)
            }
            if day == 14 {
                regions.insert(.other)
            }
            if day >= 20 {
                regions.insert(.california)
            }
            return DayPresence(day: CalendarDay(year: 2026, month: 9, day: day), regions: regions)
        }
        let report = YearReport(year: 2026, days: days, totals: [:])
        let stints = PresenceTimeline.stints(from: report, calendar: calendar)
        let history = FlightHistory([FlightJourney(flight(day: 20, month: 9))], calendar: calendar)
        let journey = try #require(history.journeys.first)
        let items = PresenceJourneyItem.items(
            stints: reversed ? stints.reversed() : stints,
            flightHistory: history,
            year: 2026,
            calendar: calendar,
        )

        #expect(items == [
            .stay(RegionStint(
                region: .newYork,
                start: date(13, month: 9),
                end: date(13, month: 9),
                dayCount: 1,
            )),
            .stay(RegionStint(
                region: .other,
                start: date(14, month: 9),
                end: date(14, month: 9),
                dayCount: 1,
            )),
            .stay(RegionStint(
                region: .newYork,
                start: date(14, month: 9),
                end: date(20, month: 9),
                dayCount: 7,
            )),
            .flight(journey),
            .stay(RegionStint(
                region: .california,
                start: date(20, month: 9),
                end: date(23, month: 9),
                dayCount: 4,
            )),
        ])
        #expect(Set(items.map(\.id)).count == items.count)
    }

    @Test(arguments: [false, true])
    func conflictingDepartureIDsKeepSeparateEventsAndExcludePendingAndOtherYears(reversed: Bool) {
        let sampleID = UUID()
        let morning = FlightJourney(flight(day: 3, hour: 8, departureSampleID: sampleID))
        let evening = FlightJourney(flight(day: 3, hour: 18, departureSampleID: sampleID))
        let groups = [morning, FlightJourney(flight(day: 4, pending: true)), evening]
        let history = FlightHistory(reversed ? groups.reversed() : groups, calendar: calendar)
        let items = PresenceJourneyItem.items(
            stints: [],
            flightHistory: history,
            year: 2026,
            calendar: calendar,
        )
        #expect(items.map(\.id) == [.flight(morning.id), .flight(evening.id)])
        #expect(PresenceJourneyItem.items(
            stints: [],
            flightHistory: history,
            year: 2027,
            calendar: calendar,
        ).isEmpty)
    }

    @Test func equalDepartureTimesKeepDeviceIdentitiesAndStableOrdering() {
        let first = flight(day: 3)
        let second = FlightAssessment(
            id: .init(
                recordingSource: .device(RecordingDeviceID(rawValue: UUID())),
                departureSampleID: first.id.departureSampleID,
            ),
            startedAt: first.startedAt,
            lastObservationAt: first.lastObservationAt,
            lastFlightAt: first.lastFlightAt,
            airborneSampleIDs: [],
            groundSampleIDs: [],
            peakSpeedKMH: first.peakSpeedKMH,
            progress: first.progress,
            inferredEndpoints: [],
            supportedIntervals: [.init(
                start: first.startedAt,
                end: first.lastFlightAt,
                kind: .observedMotion,
            )],
        )
        let forward = PresenceJourneyItem.items(
            stints: [],
            flightHistory: FlightHistory(
                [first, second].map(FlightJourney.init),
                calendar: calendar,
            ),
            year: 2026,
            calendar: calendar,
        )
        let reverse = PresenceJourneyItem.items(
            stints: [],
            flightHistory: FlightHistory(
                [second, first].map(FlightJourney.init),
                calendar: calendar,
            ),
            year: 2026,
            calendar: calendar,
        )
        #expect(forward.count == 2)
        #expect(forward == reverse)
    }

    @Test(arguments: [false, true])
    func onlyCompletedRecordingsSplitAStayAtTheFirstSupportedDeparture(bothComplete: Bool) throws {
        let trip = FlightHistoryFixture(
            overnightInto: CalendarDay(year: 2026, month: 1, day: 4),
            calendar: calendar,
        )
        let group = FlightJourney(members: [trip.second, bothComplete ? trip.first : trip.waiting])
        let history = FlightHistory([group], calendar: calendar)
        let journey = try #require(history.journeys.first)
        let boundary = bothComplete ? 3 : 4
        let departureDay = CalendarDay(year: 2026, month: 1, day: 3)
        #expect(history.byDay.keys.contains(departureDay) == bothComplete)
        let stint = RegionStint(region: .california, start: date(1), end: date(6), dayCount: 6)
        let items = PresenceJourneyItem.items(
            stints: [stint],
            flightHistory: history,
            year: 2026,
            calendar: calendar,
        )
        #expect(items == [
            .stay(RegionStint(
                region: .california,
                start: date(1),
                end: date(boundary - 1),
                dayCount: boundary - 1,
            )),
            .flight(journey),
            .stay(RegionStint(
                region: .california,
                start: date(boundary),
                end: date(6),
                dayCount: 7 - boundary,
            )),
        ])
        try #require(items.count == 3)
        #expect(items[1].start == (bothComplete ? trip.first.startedAt : trip.second.startedAt))
        #expect(journey.periods == (bothComplete ? trip.periods : trip.second.supportedPeriods))
        #expect(journey.arrival == trip.second.progress.arrival)
    }

    @Test func flightCrossingNewYearPrecedesFirstStay() throws {
        let trip = FlightHistoryFixture(
            overnightInto: CalendarDay(year: 2026, month: 1, day: 1),
            calendar: calendar,
        )
        let history = FlightHistory([trip.journey], calendar: calendar)
        let crossing = try #require(history.journeys.first)
        let stint = RegionStint(region: .california, start: date(1), end: date(3), dayCount: 3)
        #expect(PresenceJourneyItem.items(
            stints: [stint],
            flightHistory: history,
            year: 2026,
            calendar: calendar,
        ) == [.flight(crossing), .stay(stint)])
        #expect(PresenceJourneyItem.items(
            stints: [],
            flightHistory: history,
            year: 2025,
            calendar: calendar,
        ) == [.flight(crossing)])
    }
}
