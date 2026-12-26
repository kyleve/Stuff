import Foundation
import RegionKit
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct CalendarDayInspectionTests {
    @Test func failedRefreshRetainsTheSameYearGridAndOffersRetry() async throws {
        let store = try TestStore()
        let report = YearReportModel(
            services: PlanningModelTestSupport.services(store: store),
            selectedYear: PreviewSupport.year,
            preferences: PreviewSupport.previewPreferences(),
        )
        await report.activate()
        defer { report.deactivate() }
        let original = try #require(report.report)
        #expect(!report.hasCalendarInspectionFailure)
        await store.failSamples()
        await report.refresh()
        #expect(report.report == original)
        #expect(report.hasCalendarInspectionFailure)
        let attempts = await store.sampleReadCount
        await report.retryCalendarInspection()
        #expect(await store.sampleReadCount > attempts)
        let clearFailure = YearReportModel.LoadState.failed(.clearFailed(message: "Clear failed"))
        #expect(!clearFailure.isReportUnavailable)
    }

    @Test func retryStopsBeforeTheNextFailedSourceWhenTheSceneDeactivates() async throws {
        let store = try TestStore()
        let preferences = PreviewSupport.previewPreferences()
        preferences.showsEstimatedTimeAndPlanning = true
        let report = YearReportModel(
            services: PlanningModelTestSupport.services(store: store),
            selectedYear: PreviewSupport.year,
            preferences: preferences,
        )
        await report.activate()
        await store.failNextEvidenceRead()
        await report.refreshEvidenceDayKeys()
        await store.failPlanningReads()
        await report.forecasts.refresh()
        try #require(report.evidenceError != nil && report.forecasts.loadFailure != nil)

        await store.allowPlanningReads()
        let gate = TestStore.OperationGate()
        await store.gateNextEvidenceRead(with: gate)
        let retry = Task { await report.retryCalendarInspection() }
        await gate.waitUntilReached()
        report.deactivate()
        await gate.release()
        await retry.value
        #expect(report.forecasts.loadFailure != nil)
    }

    @Test func focusedPresenceKeepsDateWideItemsFreshWithoutChangingGridKeys() throws {
        let report = PreviewSupport.interruptedStayYearReportModel()
        let flight = try #require(report.flightHistory.journeys.first)
        let day = CalendarDay(from: flight.startedAt, in: report.calendar)
        let month = try PresenceCalendar.month(
            year: day.year,
            month: day.month,
            regionsByDay: [day: [.california, .newYork]],
            calendar: report.calendar,
            referenceDate: flight.startedAt,
            missingDates: [day],
            evidenceDays: [day],
            flightDays: report.flightDayKeys,
        )
        let match = month.days.first { $0.hasFlight }
        let cell = try #require(match)
        let items = PreviewSupport.sampleEvidence().prefix(2).map {
            Evidence(
                kind: $0.kind,
                capturedAt: flight.startedAt,
                region: .newYork,
                note: $0.note,
                contentType: $0.contentType,
            )
        }
        report.setEvidenceByDay([day: items])
        let focused = CalendarDayInspection(cell: cell, report: report, focusedRegion: .california)
        #expect(focused.presence.regions == [.california])
        #expect(focused.needsAttention)
        #expect(focused.flights == [flight])
        #expect(focused.attachmentCount == 2)
        report.setEvidenceByDay([day: Array(items.prefix(1))])
        let current = CalendarDayInspection(cell: cell, report: report, focusedRegion: nil)
        #expect(current.attachmentCount == 1)
        #expect(Set(current.presence.regions) == [.california, .newYork])
        #expect(report.evidenceDayKeys == [day])
    }

    @Test func dayShowsOnlyVisibleHomeAndTravelPlans() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let arrival = CalendarDay(year: report.selectedYear, month: 10, day: 3)
        let stay = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .newYork,
            arrival: .init(earliest: arrival, latest: arrival.adding(days: 2)),
            departure: .init(exact: arrival.adding(days: 9)),
        )
        report.forecasts.setPlanning(.init(stays: [stay], homeRegion: .california))
        let month = try PresenceCalendar.month(
            year: arrival.year,
            month: arrival.month,
            regionsByDay: [:],
            calendar: report.calendar,
            referenceDate: report.referenceDate,
            flightDays: [],
        )
        let cell = try #require(month.days.first { $0.dayOfMonth == arrival.day })
        let all = CalendarDayInspection(cell: cell, report: report, focusedRegion: nil)
        #expect(all.presence.memberships == [
            .california: .homeAssumed(.possible),
            .newYork: .planned(.possible),
        ])
        let focused = CalendarDayInspection(cell: cell, report: report, focusedRegion: .newYork)
        #expect(focused.presence.regions == [.newYork])
        let hidden = PreviewSupport.plannedStayYearReportModel(showsEstimatedTimeAndPlanning: false)
        hidden.forecasts.setPlanning(report.forecasts.planning)
        let withoutPlans = CalendarDayInspection(cell: cell, report: hidden, focusedRegion: nil)
        #expect(withoutPlans.presence.regions.isEmpty)
    }

    @Test func regroupingOvernightFlightsRefreshesTheSameDayWithoutChangingTotals() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let original = report.report
        let day = CalendarDay(year: report.selectedYear, month: 10, day: 14)
        let previous = day.adding(days: -1)
        let trip = FlightHistoryFixture(overnightInto: day, calendar: report.calendar)
        let completed = [trip.first, trip.second]
        func publish(_ journeys: [FlightJourney]) {
            report.setDataIssueScan(DataIssueScanResult(
                revision: UUID(),
                issues: [],
                reviews: [],
                completedFlights: completed,
                journeys: journeys,
                nextReassessmentAt: nil,
            ))
        }
        let separate = completed.map(FlightJourney.init)
        publish(separate)
        let month = try PresenceCalendar.month(
            year: day.year,
            month: day.month,
            regionsByDay: [:],
            calendar: report.calendar,
            referenceDate: report.referenceDate,
            flightDays: report.flightDayKeys,
        )
        let cell = try #require(month.days.first { $0.dayOfMonth == day.day })
        func facts() -> CalendarDayInspection {
            CalendarDayInspection(cell: cell, report: report, focusedRegion: nil)
        }
        #expect(facts().flights.map(\.id) == separate.map(\.id))
        publish([trip.journey])
        let flights = facts().flights
        try #require(flights.count == 1)
        #expect(flights[0].id == trip.journey.id)
        #expect(flights[0].periods == trip.periods)
        #expect(flights[0].arrival == trip.second.progress.arrival)
        #expect(report.flightHistory.byDay[previous] == flights)
        #expect(report.flightDayKeys == [previous, day])
        #expect(report.correctionReviews.isEmpty)
        publish(separate.reversed())
        #expect(facts().flights.map(\.id) == separate.map(\.id))
        #expect(report.report == original)
    }

    @Test(arguments: [false, true])
    func groupsOnlySupportedTravelAndReplacesTimingUnderTheSameBadge(reversed: Bool) throws {
        let report = PreviewSupport.loadedYearReportModel()
        let start = CalendarDay(year: report.selectedYear, month: 10, day: 14)
        let first = start.startOfDay(in: report.calendar)
        let later = start.adding(days: 2).startOfDay(in: report.calendar)
        let ground = start.adding(days: 4).startOfDay(in: report.calendar)
        let complete = FlightAssessment.Progress.completed(arrival: .uncertainTiming(
            lastSupportedTravelAt: later,
            firstObservedAt: ground,
            confirmedAt: ground,
        ))
        let split = [
            FlightAssessment.TravelInterval(
                start: first,
                end: first.addingTimeInterval(1800),
                kind: .observedMotion,
            ),
            FlightAssessment.TravelInterval(start: later, end: later, kind: .displacement),
        ]
        let firstID = FlightAssessment.ID(recordingSource: .legacy, departureSampleID: UUID())
        func assessment(
            _ id: FlightAssessment.ID,
            _ intervals: [FlightAssessment.TravelInterval],
            _ progress: FlightAssessment.Progress,
        ) -> FlightAssessment {
            FlightAssessment(
                id: id,
                startedAt: intervals[0].start,
                lastObservationAt: ground,
                lastFlightAt: intervals[0].end,
                airborneSampleIDs: [],
                groundSampleIDs: [],
                peakSpeedKMH: 900,
                progress: progress,
                inferredEndpoints: [],
                supportedIntervals: intervals,
            )
        }
        let morning = assessment(firstID, split, complete)
        // Conflicting samples can reuse the same departure ID at different times.
        let evening = assessment(
            firstID,
            [.init(
                start: first.addingTimeInterval(36000),
                end: first.addingTimeInterval(39600),
                kind: .observedMotion,
            )],
            complete,
        )
        let pending = assessment(firstID, split, .awaitingArrival)
        let unique = FlightHistory(
            [pending, morning, morning].map(FlightJourney.init),
            calendar: report.calendar,
        )
        #expect(unique.byDay[start]?.map(\.id) == [FlightJourney(morning).id])
        func publish(_ flights: [FlightAssessment]) {
            let journeys = flights.map(FlightJourney.init)
            report.setDataIssueScan(DataIssueScanResult(
                revision: UUID(),
                issues: [],
                reviews: [],
                completedFlights: flights,
                journeys: reversed ? journeys.reversed() : journeys,
                nextReassessmentAt: nil,
            ))
        }
        publish([evening, morning])
        let keys = report.flightDayKeys
        #expect(keys == [start, start.adding(days: 2)])
        let order = [morning, evening].map { FlightJourney($0).id }
        #expect(report.flightHistory.byDay[start]?.map(\.id) == order)
        let laterFlights = try #require(report.flightHistory.byDay[start.adding(days: 2)])
        #expect(laterFlights.map(\.id) == [FlightJourney(morning).id])
        #expect(laterFlights.first?.periods.count == 2)
        #expect(laterFlights.first?.arrival.isTimingUncertain == true)
        let observed = assessment(firstID, split, .completed(arrival: .observedGround(
            firstObservedAt: later,
            confirmedAt: later,
        )))
        publish([evening, observed])
        #expect(report.flightDayKeys == keys)
        #expect(report.flightHistory.byDay[start]?.map(\.id) == order)
        #expect(report.flightHistory.byDay[start]?.first?.arrival == observed.progress.arrival)
        let extended = assessment(firstID, [
            .init(start: first, end: first.addingTimeInterval(3600), kind: .observedMotion),
            split[1],
        ], observed.progress)
        publish([evening, extended])
        #expect(report.flightDayKeys == keys)
        #expect(report.flightHistory.byDay[start]?.first?.periods == extended.supportedPeriods)
        publish([])
        #expect(report.flightDayKeys.isEmpty)
        #expect(report.flightHistory.byDay.isEmpty)
    }
}
