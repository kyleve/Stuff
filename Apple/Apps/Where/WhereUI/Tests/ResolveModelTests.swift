import Foundation
import RegionKit
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

/// Covers `ResolveModel` — the Resolve tab's issue list and dismiss action.
@MainActor
struct ResolveModelTests {
    private func date(year: Int, month: Int, day: Int) -> Date {
        Calendar.current.date(
            from: DateComponents(year: year, month: month, day: day, hour: 12),
        )!
    }

    @Test func loadPopulatesMissingDayIssues() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 2, day: 10)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )
        let resolve = ResolveModel(
            services: services,
            preferences: makePreferences(),
        )

        try await services.journal.addManualDay(
            date: date(year: 2026, month: 1, day: 1),
            regions: [.california],
            audit: nil,
        )
        await resolve.load(year: 2026, primaryRegions: [.california])

        #expect(!resolve.dataIssues.isEmpty)
        #expect(resolve.dataIssues.contains { $0.category == .missingDays })
    }

    @Test func dismissWritesToStoreAndRemovesRow() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 6, day: 15)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )
        let resolve = ResolveModel(
            services: services,
            preferences: makePreferences(),
        )

        // Two calendar-adjacent days with disjoint regions produce a real,
        // dismissible abrupt-change issue, so `dismiss` runs against an issue the
        // scanner returned from `load(...)`.
        try await services.journal.addManualDay(
            date: date(year: 2026, month: 3, day: 1),
            regions: [.california],
            audit: nil,
        )
        try await services.journal.addManualDay(
            date: date(year: 2026, month: 3, day: 2),
            regions: [.newYork],
            audit: nil,
        )
        await resolve.load(year: 2026, primaryRegions: [.california, .newYork])

        let issue = try #require(resolve.dataIssues.first { $0.isDismissible })
        await resolve.dismiss(issue)
        #expect(!resolve.dataIssues.contains { $0.id == issue.id })

        let ids = try await store.dismissedIssueIDs()
        #expect(ids.contains(issue.id))
    }

    @Test func dismissingAMixedDayKeepsPendingFlightVisibleImmediately() async throws {
        let review = PreviewSupport.mixedFlightReview()
        let proposal = try #require(review.proposal)
        let issue = SampleCorrectionIssue(proposal: proposal)
        let resolve = ResolveModel(
            services: PreviewSupport.previewServices(),
            source: FixtureResolutionSource(scan: DataIssueScanResult(
                revision: UUID(),
                issues: [issue],
                reviews: [review],
                completedFlights: [],
                journeys: review.flights.map(FlightJourney.init),
                nextReassessmentAt: nil,
            )),
        )

        await resolve.dismiss(issue)

        #expect(resolve.dataIssues.isEmpty)
        let row = try #require(resolve.flightMonths.first?.rows.first)
        guard case let .notice(retained) = row else {
            Issue.record("Expected the same flight day to become informational")
            return
        }
        #expect(retained.id == review.id)
        #expect(retained.isPending)
        #expect(retained.proposal == nil)
        #expect(retained.flights == review.flights)
    }

    @Test(arguments: [false, true])
    func dismissingAnEditPreservesTheJourneysAndTheirPointActions(matched: Bool) async throws {
        let report = PreviewSupport.pairedFlightReport(matched: matched, ready: true)
        let resolve = ResolveModel(services: report.services, source: report)
        let issue = try #require(resolve.dataIssues.first)
        let ready = try #require(resolve.review(for: issue))
        let journeys = resolve.journeys(for: ready)
        #expect(journeys.first?.isPending == false)
        #expect(journeys.count == (matched ? 1 : 2))
        #expect(!ready.pointCorrections.isEmpty)

        await resolve.dismiss(issue)

        let retained = try #require(resolve.reviews.first)
        #expect(resolve.dataIssues.isEmpty)
        #expect(retained.id == ready.id)
        #expect(retained.proposal == nil)
        #expect(retained.pointCorrections == ready.pointCorrections)
        let remaining = resolve.journeys(for: retained)
        #expect(remaining.first?.isPending == !matched)
        #expect(Set(remaining.map(\.id)) == Set(journeys.map(\.id)))

        // The source can briefly return the pre-dismissal revision.
        await resolve.load(year: report.selectedYear, primaryRegions: [])
        #expect(resolve.reviews == [retained])
        #expect(resolve.dataIssues.isEmpty)
        let original = try #require(report.dataIssueScan)
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [retained],
            completedFlights: original.completedFlights,
            journeys: Array(original.journeys.reversed()),
            nextReassessmentAt: nil,
        ))
        await resolve.load(year: report.selectedYear, primaryRegions: [])
        #expect(resolve.journeys(for: retained) == remaining)
        #expect(resolve.flightMonths.flatMap(\.rows).map(\.id) == [issue.id])
    }

    @Test func failedStandaloneLoadRetainsOnlyTheSameYearsRowsAndJourneys() async throws {
        let store = try TestStore()
        let services = FlightReviewTestSupport.services(
            store: store,
            now: FlightReviewTestSupport.date(hour: 18),
        )
        let resolve = ResolveModel(services: services, preferences: makePreferences())
        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await resolve.load(year: 2026, primaryRegions: [.california, .newYork])
        let review = try #require(resolve.reviews.first { !$0.flights.isEmpty })
        let journeys = resolve.journeys(for: review)
        try #require(!journeys.isEmpty)

        await store.failSamples()
        await services.resolution.invalidate()
        await resolve.load(year: 2026, primaryRegions: [.california, .newYork])
        #expect(resolve.loadError == SampleReadFailure().localizedDescription)
        #expect(resolve.reviews.contains(review))
        #expect(resolve.journeys(for: review) == journeys)

        await resolve.load(year: 2025, primaryRegions: [.california, .newYork])
        #expect(resolve.hasLoaded(year: 2025))
        #expect(resolve.loadError == SampleReadFailure().localizedDescription)
        #expect(resolve.dataIssues.isEmpty)
        #expect(resolve.reviews.isEmpty)
        #expect(resolve.journeys(for: review).isEmpty)
        #expect(resolve.flightMonths.isEmpty)
    }

    @Test(arguments: [true, false])
    func interruptedStandaloneLoadCannotRestoreThePreviousYear(cancel: Bool) async throws {
        let store = try TestStore()
        let services = FlightReviewTestSupport.services(
            store: store,
            now: FlightReviewTestSupport.date(hour: 18),
        )
        try await FlightReviewTestSupport.seed(into: store, includeArrival: false)
        let source = ScannerResolutionSource(
            scanner: services.resolution,
            preferences: makePreferences(),
        )
        let resolve = ResolveModel(services: services, source: source)
        await store.enableFirstSamplesGate()
        let first = Task { await resolve.load(year: 2026, primaryRegions: []) }
        await store.awaitFirstSamplesCall()
        if cancel {
            first.cancel()
        } else {
            await resolve.load(year: 2025, primaryRegions: [])
        }
        await store.releaseFirstSamplesCall()
        await first.value
        #expect(source.resolutionState.year == (cancel ? nil : 2025))
        #expect(resolve.hasLoaded == !cancel)
        #expect(resolve.loadError == nil)
        #expect(resolve.flightMonths.isEmpty)
    }

    @Test func flightMonthsMixStatusesAndSortMonthsAndDaysNewestFirst() {
        let resolve = PreviewSupport.flightHistoryResolveModel()

        let months = resolve.flightMonths
        #expect(months.map(\.id.month) == [11, 10])
        #expect(months.map { $0.rows.map(\.day.day) } == [[20, 5], [29, 15]])
        #expect(months.flatMap(\.rows).filter {
            if case .issue = $0 {
                return true
            }
            return false
        }.map(\.day.day) == [5])
    }

    /// End-to-end: seeded cruise-speed GPS fixes for one day surface a
    /// `.flightDay` issue through the real scanner, keeping the endpoints and
    /// dropping the fly-over `.other`.
    @Test func loadSurfacesFlightDayIssue() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 6, day: 15)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let resolve = ResolveModel(
            services: services,
            preferences: makePreferences(),
        )

        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await resolve.load(year: 2026, primaryRegions: [.california, .newYork])

        let flight = try #require(resolve.dataIssues.first { $0.category == .flightDay })
        guard case let .correctSamples(proposal) = flight.resolution else {
            Issue.record("expected sample correction resolution")
            return
        }
        #expect(proposal.resultingRegions == [.newYork, .california])
        #expect(!proposal.edits.isEmpty)
        #expect(resolve.review(for: flight)?.flight?.peakSpeedKMH ?? 0 > 450)
    }

    /// Applying reviewed samples clears the actionable issue while retaining
    /// the completed flight information.
    @Test func applyingFlightFixClearsTheIssue() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 6, day: 15)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let resolve = ResolveModel(
            services: services,
            preferences: makePreferences(),
        )

        try await FlightReviewTestSupport.seed(into: store, includeArrival: true)
        await resolve.load(year: 2026, primaryRegions: [.california, .newYork])

        let flight = try #require(resolve.dataIssues.first { $0.category == .flightDay })
        guard case let .correctSamples(proposal) = flight.resolution else {
            Issue.record("expected sample correction resolution")
            return
        }
        let result = try await services.corrections.apply(proposal)
        guard case .applied = result else {
            Issue.record("expected correction to apply")
            return
        }
        await services.resolution.invalidate()
        await resolve.load(year: 2026, primaryRegions: [.california, .newYork])

        #expect(!resolve.dataIssues.contains { $0.category == .flightDay })
    }

    @Test func ongoingFlightRemainsReviewableWithoutAnActionableFlightIssue() async throws {
        let store = try TestStore()
        let services = FlightReviewTestSupport.services(
            store: store,
            now: FlightReviewTestSupport.date(hour: 16.5),
        )
        let resolve = ResolveModel(services: services, preferences: makePreferences())
        try await FlightReviewTestSupport.seed(into: store, includeArrival: false)

        await resolve.load(year: 2026, primaryRegions: [.newYork, .california])

        #expect(resolve.dataIssues.allSatisfy { $0.category != .flightDay })
        #expect(resolve.reviews.count == 1)
        #expect(resolve.reviews.first?.isPending == true)
    }

    /// The empty-state guard: `hasLoaded` starts false and flips once the first
    /// scan lands, so `ResolutionView` can hold a spinner instead of flashing
    /// "all clear" under a non-zero badge.
    @Test func loadMarksTheModelLoaded() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 2, day: 10)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )
        let resolve = ResolveModel(
            services: services,
            preferences: makePreferences(),
        )

        #expect(!resolve.hasLoaded)
        await resolve.load(year: 2026, primaryRegions: [.california])
        #expect(resolve.hasLoaded)
    }

    /// Both `PreviewSupport.resolveModel` modes come back loaded, so a preview or
    /// snapshot renders the state it asked for on its first frame. The empty mode
    /// used to skip seeding entirely, leaving `hasLoaded` false — indistinguishable
    /// from "the first scan hasn't landed", so `ResolutionView` showed the loading
    /// placeholder and then whatever a live scan of the empty store found. That
    /// made `resolution.Empty`'s capture a race, which CI lost once the snapshot
    /// pipeline stopped spending a spare second per image.
    @Test(arguments: [true, false])
    func theResolveFixtureIsLoadedUpFront(seededWithIssues: Bool) {
        let resolve = PreviewSupport.resolveModel(seededWithIssues: seededWithIssues)

        #expect(resolve.hasLoaded)
        #expect(resolve.dataIssues.isEmpty == !seededWithIssues)
    }

    @Test func fixtureUsesTheSourceProtocolDuringRefresh() async {
        let resolve = PreviewSupport.resolveModel(seededWithIssues: false)
        #expect(resolve.hasLoaded)
        await resolve.load(year: 2026, primaryRegions: [.california])
        #expect(resolve.hasLoaded)
        #expect(resolve.dataIssues.isEmpty)
        #expect(resolve.reviews.isEmpty)
    }
}
