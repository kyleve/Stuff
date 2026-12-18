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

    @Test(arguments: [true, false])
    func allClearRequiresBothResultsAndConsumesThePairOnce(scanFirst: Bool) throws {
        let report = PreviewSupport.flightYearReportModel(state: .ready)
        let scan = try #require(report.dataIssueScan)
        let issue = try #require(scan.issues.first)
        let stamp = ResolutionStamp(report: report)
        let submission = try #require(stamp.action(for: issue.id).submit())

        report.setDataIssueScan(scan)
        if scanFirst {
            report.setDataIssueScan(ResolutionTestSupport.scan())
        } else {
            submission.finish(success: true)
        }
        #expect(stamp.ready == nil)

        if scanFirst {
            submission.finish(success: true)
        } else {
            report.setDataIssueScan(ResolutionTestSupport.scan())
        }
        // Completed flights can remain in history after all reviews are gone.
        let flight = try #require(PreviewSupport.flightReview(state: .completed).flight)
        report.setDataIssueScan(ResolutionTestSupport.scan(history: [flight]))
        #expect(stamp.ready == submission.id)
        stamp.consume(submission.id)
        #expect(stamp.lastPress == submission.id)
        report.setDataIssueScan(ResolutionTestSupport.scan())
        #expect(stamp.ready == nil)
    }

    @Test(arguments: [true, false])
    func skippedResultInvalidatesAnAttemptEvenBeforeItsWriteReturns(failed: Bool) throws {
        let report = PreviewSupport.flightYearReportModel(state: .ready)
        let target = try #require(report.correctionReviews.first?.id)
        let stamp = ResolutionStamp(report: report)
        let submission = try #require(stamp.action(for: target).submit())
        if failed {
            report.setDataIssueScanFailure(SampleReadFailure())
        } else {
            let retained = try #require(PreviewSupport.mixedFlightReview().dismissingProposal())
            report.setDataIssueScan(ResolutionTestSupport.scan(reviews: [retained]))
        }
        report.setDataIssueScan(ResolutionTestSupport.scan())
        submission.finish(success: true)
        #expect(stamp.ready == nil)
    }

    @Test func sameYearReopeningAndNewerSubmissionsIgnoreOldCallbacks() throws {
        let report = PreviewSupport.flightYearReportModel(state: .waiting)
        let target = try #require(report.correctionReviews.first?.id)
        let resolve = ResolveModel(services: report.services, source: report)
        resolve.setActiveSheet(report)
        let first = try #require(resolve.stamp)
        let old = try #require(first.action(for: target).submit())
        resolve.setActiveSheet(nil)
        resolve.setActiveSheet(report)
        let reopened = try #require(resolve.stamp)
        let action = reopened.action(for: target)
        let superseded = try #require(action.submit())
        let latest = try #require(action.submit())
        report.setDataIssueScan(ResolutionTestSupport.scan())
        old.finish(success: true)
        superseded.finish(success: true)
        #expect(first.ready == nil)
        #expect(reopened.ready == nil)
        latest.finish(success: true)
        reopened.consume(old.id)
        #expect(reopened.ready == latest.id)
    }

    @Test func failedOrCancelledWriteCannotBeRevivedBySync() async throws {
        let report = PreviewSupport.flightYearReportModel(state: .ready)
        let scan = try #require(report.dataIssueScan)
        let target = try #require(scan.issues.first?.id)
        let stamp = ResolutionStamp(report: report)
        let action = stamp.action(for: target)
        let failed = try #require(action.submit())
        failed.finish(success: false)
        report.setDataIssueScan(ResolutionTestSupport.scan())
        #expect(stamp.ready == nil)
        report.setDataIssueScan(scan)
        let cancelled = try #require(action.submit())
        let task = Task { @MainActor in cancelled.finish(success: true) }
        task.cancel()
        await task.value
        report.setDataIssueScan(ResolutionTestSupport.scan())
        #expect(stamp.ready == nil)
        report.setDataIssueScan(scan)
        let retry = try #require(action.submit())
        retry.finish(success: true)
        report.setDataIssueScan(ResolutionTestSupport.scan())
        #expect(stamp.ready == retry.id)
    }

    @Test func backfillMustStillTargetCurrentMissingDays() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let start = CalendarDay(year: report.selectedYear, month: 4, day: 1)
        let end = start.adding(days: 2)
        let issue = MissingDaysIssue(range: MissingDayRange(start: start, end: end, dayCount: 3))
        let stamp = ResolutionStamp(report: report)
        let action = stamp.action(for: issue.id)
        #expect(action.submit(backfill: start ... end) == nil)
        report.setDataIssueScan(ResolutionTestSupport.scan(issues: [issue]))
        let related = try #require(action.submit(backfill: end ... end))
        let unrelated = end.adding(days: 1)
        #expect(action.submit(backfill: unrelated ... unrelated) == nil)
        related.finish(success: true)
        report.setDataIssueScan(ResolutionTestSupport.scan())
        #expect(stamp.ready == nil)
        #expect(action.submit(backfill: start ... end) == nil)
        report.setDataIssueScan(ResolutionTestSupport.scan(issues: [issue]))
        report.setDataIssueScanFailure(SampleReadFailure())
        #expect(action.submit(backfill: start ... end) == nil)
    }
}
