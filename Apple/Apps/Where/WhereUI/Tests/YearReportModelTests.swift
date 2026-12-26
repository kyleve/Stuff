import Foundation
import RegionKit
import Synchronization
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

/// Covers `YearReportModel`: the year report load (out-of-order year fetches, failed
/// manual saves), the missing-day computation the banner / backfill read, the
/// Resolve badge count, and the store-change observer that keeps them honest.
@MainActor
struct YearReportModelTests {
    @Test func locationsUsesAllVisitedConfiguredRegionsWithStableTies() {
        let days = [
            DayPresence(
                day: Self.cday(2026, 6, 1),
                regions: [.other, .ontario, .newYork, .california],
            ),
            DayPresence(day: Self.cday(2026, 6, 2), regions: [.other, .ontario]),
            DayPresence(day: Self.cday(2026, 6, 3), regions: [.other]),
        ]
        let model = YearReportModel(
            services: PreviewSupport.previewServices(),
            details: YearReportDetails(
                primaryRegions: [.california, .newYork, .ontario, .france],
                report: YearReport(year: 2026, days: days, totals: [
                    .other: 3,
                    .ontario: 2,
                    .newYork: 1,
                    .california: 1,
                    .france: 0,
                ]),
                primaryRegionLocations: [:],
            ),
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        #expect(model.locationRegions.map(\.region) == [.ontario, .california, .newYork])
        #expect(model.locationRegions.map(\.days) == [2, 1, 1])
        #expect(model.ranking.primary.count == 2)
        #expect(model.hasElsewhere)
        #expect(model.elsewhereDayCount == 3)
    }

    @Test func estimateRowsFollowSavedRegionsWhileEveryStayCountsTowardTimeAway() async throws {
        let model = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let today = PlanningTestSupport.today
        let home = PrimaryRegion(region: .california, appearance: nil, order: 0)
        try await model.services.setPrimaryRegions([home])
        try await model.forecasts.setHomeRegion(.california)
        try await model.services.journal.addManualDay(
            date: PlanningTestSupport.now,
            regions: [.newYork],
            audit: nil,
        )
        let stay = try PlanningTestSupport.stay(
            region: .ontario,
            from: today.adding(days: 1),
            through: today.adding(days: 3),
        )
        try await model.forecasts.create(stay: stay)
        await model.refresh()
        await model.forecasts.refresh()

        let daysAtHome = today.adding(days: 4).days(through: .lastDay(ofYear: today.year)).count
        let forecasts = model.primaryRegionForecasts
        #expect(forecasts.map(\.region) == [.california])
        #expect(forecasts.first?.estimatedTotalDays == DayBounds(exact: daysAtHome))
        #expect(model.primaryRegionForecast(for: .ontario) == nil)

        try await model.services.setPrimaryRegions([
            home,
            PrimaryRegion(region: .ontario, appearance: nil, order: 1),
        ])
        await model.refresh()
        let updated = model.primaryRegionForecasts
        #expect(updated.map(\.region) == [.california, .ontario])
        #expect(updated.last?.estimatedTotalDays == DayBounds(exact: 3))
    }

    @Test func olderSameYearReadCannotUndoNewCoordinates() async throws {
        let store = try TestStore()
        let services = PlanningModelTestSupport.services(store: store)
        let model = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        let timestamp = Self.day(2026, 6, 1)
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: timestamp,
                coordinate: ElsewherePreview.vegas,
                horizontalAccuracy: 10,
                source: .gpsVisit,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }
        await model.refresh()
        let originalReport = model.report
        await store.enableFirstSamplesGate()
        let older = Task { await model.refresh() }
        await store.awaitFirstSamplesCall()
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: timestamp,
                coordinate: ElsewherePreview.portland,
                horizontalAccuracy: 10,
                source: .gpsVisit,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }
        await model.refresh()
        #expect(model.elsewhereInput?.history.samples.count == 2)
        await store.releaseFirstSamplesCall()
        await older.value
        #expect(model.report == originalReport)
        #expect(model.elsewhereInput?.history.samples.count == 2)
    }

    @Test func elsewhereAvailabilitySurvivesRefreshFailureAndFollowsYearAndLastVisit() async throws {
        let store = try TestStore()
        let services = PlanningModelTestSupport.services(store: store)
        let model = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        let day = Self.cday(2026, 6, 1)
        try await services.journal.addManualDay(
            date: day.startOfDay(in: Self.calendar),
            regions: [.other],
            audit: nil,
        )
        await model.refresh()
        #expect(model.hasElsewhere)

        await store.enableFirstSamplesGate()
        let refresh = Task { await model.refresh() }
        await store.awaitFirstSamplesCall()
        #expect(model.hasElsewhere)
        await store.releaseFirstSamplesCall()
        await refresh.value

        await model.select(year: 2025)
        #expect(!model.hasElsewhere)
        #expect(model.elsewhereDayCount == 0)
        await model.select(year: 2026)
        #expect(model.hasElsewhere)
        try await services.journal.addManualDay(
            date: day.startOfDay(in: Self.calendar),
            regions: [.california],
            audit: nil,
        )
        await model.refresh()
        #expect(!model.hasElsewhere)

        try await services.journal.addManualDay(
            date: day.startOfDay(in: Self.calendar),
            regions: [.other],
            audit: nil,
        )
        await model.refresh()
        await store.failSamples()
        await model.refresh()
        #expect(model.hasElsewhere)
        #expect(model.elsewhereDayCount == 1)
        guard case .failed = model.loadState else {
            Issue.record("Expected a failed report refresh")
            return
        }
    }

    private func date(year: Int, month: Int, day: Int) -> Date {
        Calendar.current.date(
            from: DateComponents(year: year, month: month, day: day, hour: 12),
        )!
    }

    /// Build dates in the same calendar `YearReportModel` uses (gregorian, current
    /// time zone), so the day keys line up regardless of the host machine.
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private static func cday(_ year: Int, _ month: Int, _ day: Int) -> CalendarDay {
        CalendarDay(year: year, month: month, day: day)
    }

    private func makeServices() throws -> WhereServices {
        try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            summaryScheduler: NoopDailySummaryScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
    }

    @Test func historicalFlightsRefreshWithoutChangingTheReportOrRestoringReviews() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let original = report.report
        let flight = try #require(PreviewSupport.flightReview(state: .completed).flight)
        let journey = FlightJourney(flight)
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [],
            completedFlights: [flight],
            journeys: [journey],
            nextReassessmentAt: nil,
        ))
        #expect(report.flightHistory.journeys.map(\.id) == [journey.id])
        #expect(report.flightDayKeys == flight.completedDays(in: report.calendar))
        #expect(report.correctionReviews.isEmpty)
        #expect(report.dataIssueCount == 0)
        #expect(report.report == original)
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [],
            completedFlights: [],
            journeys: [],
            nextReassessmentAt: nil,
        ))
        #expect(report.flightDayKeys.isEmpty)
        #expect(report.report == original)
    }

    @Test func recordedLocationDotsDefaultOnAndPersistAcrossModels() throws {
        let preferences = makePreferences()
        let services = try makeServices()
        let model = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: preferences,
        )

        #expect(model.showsRecordedLocationDots)
        model.showsRecordedLocationDots = false
        #expect(model.showsRecordedLocationDots == false)

        let reloaded = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: preferences,
        )
        #expect(reloaded.showsRecordedLocationDots == false)
    }

    // MARK: - Year load / stale fetches / save errors

    @Test func futureItineraryYearsRemainReachableWithoutEnablingAnnualEstimates() async throws {
        let store = try TestStore()
        let services = PlanningModelTestSupport.services(store: store)
        let model = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { PlanningModelTestSupport.now },
        )
        let stay = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .newYork,
            arrival: .init(exact: CalendarDay(year: 2027, month: 12, day: 20)),
            departure: .init(exact: CalendarDay(year: 2028, month: 1, day: 5)),
        )
        try await services.plannedStays.create(stay)
        await model.forecasts.refresh()
        #expect(model.selectableYears == Array((2021 ... 2028).reversed()))

        await model.select(year: 2028)
        #expect(model.primaryRegionForecasts.isEmpty)
        #expect(model.forecasts.plannedIntervals(intersecting: 2028).count == 1)
        try await model.setEstimatedTimeAndPlanningEnabled(false)
        #expect(model.selectableYears.contains(2028))
        await model.select(year: 2026)
        #expect(model.selectableYears.first == 2026)
        try await model.setEstimatedTimeAndPlanningEnabled(true)
        #expect(model.selectableYears.first == 2028)
    }

    @Test func staleYearFetchDoesNotOverwriteNewerSelection() async throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )

        // Seed each year with a distinct region so we can tell which report won.
        try await services.journal.addManualDay(
            date: date(year: 2024, month: 3, day: 1),
            regions: [.newYork],
            audit: nil,
        )
        try await services.journal.addManualDay(
            date: date(year: 2026, month: 3, day: 1),
            regions: [.california],
            audit: nil,
        )

        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        await store.enableFirstSamplesGate()

        // Start the 2024 fetch; it suspends inside the gated `samples(in:)`.
        let stale = Task { await report.select(year: 2024) }
        await store.awaitFirstSamplesCall()

        // The 2026 fetch runs to completion while 2024 is still in flight.
        await report.select(year: 2026)
        #expect(report.report?.year == 2026)

        // Now let the slower 2024 fetch finish — it must be discarded.
        await store.releaseFirstSamplesCall()
        await stale.value

        #expect(report.selectedYear == 2026)
        #expect(report.report?.year == 2026)
        #expect(report.report?.totals[.california] == 1)
        #expect(report.report?.totals[.newYork] == nil)
        #expect(report.loadState == .loaded)
    }

    @Test func failedManualSaveThrowsAndLeavesLoadStateAlone() async throws {
        let store = try TestStore()
        await store.failManualDays()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )

        await #expect(throws: ManualSaveFailure.self) {
            try await report.setManualDay(
                date: self.date(year: 2026, month: 1, day: 2),
                regions: [.california],
            )
        }

        // A failed save must not flip the whole screen into the error state;
        // the form surfaces the error inline instead.
        #expect(report.loadState == .idle)
    }

    @Test func failedManualRangeSaveThrows() async throws {
        let store = try TestStore()
        await store.failManualDays()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )

        await #expect(throws: ManualSaveFailure.self) {
            try await report.setManualDays(
                from: self.date(year: 2026, month: 1, day: 2),
                through: self.date(year: 2026, month: 1, day: 4),
                regions: [.california],
            )
        }
    }

    /// A failed year-report load parks `loadState` at `.failed(.reportUnavailable)`
    /// — the typed reason the error screens present — rather than a bare string.
    @Test func failedReportLoadParksInReportUnavailable() async throws {
        let store = try TestStore()
        await store.failSamples()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )

        await report.refresh()

        guard case let .failed(.reportUnavailable(message)) = report.loadState else {
            Issue.record("expected .failed(.reportUnavailable), got \(report.loadState)")
            return
        }
        #expect(!message.isEmpty)
    }

    // MARK: - Missing days

    @Test func missingDaysSurfacePastGapsAndExcludeToday() throws {
        let today = Self.day(2026, 1, 5)
        let present = [Self.day(2026, 1, 2), Self.day(2026, 1, 4)]
        let report = try YearReportModel(
            services: makeServices(),
            details: Self.details(YearReport(
                year: 2026,
                days: present
                    .map { DayPresence(date: $0, in: Self.calendar, regions: [.california]) },
                totals: [.california: present.count],
            )),
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { today },
        )

        // Jan 1 and Jan 3 are past gaps. Jan 5 (today) is still loggable, so it
        // isn't surfaced even though it's unlogged.
        #expect(report.missingDays.map(\.start) == [
            Self.cday(2026, 1, 1),
            Self.cday(2026, 1, 3),
        ])
        #expect(report.missingDayCount == 2)
        #expect(!report.missingDays.contains { $0.start == Self.cday(2026, 1, 5) })
    }

    @Test func missingDaysAreEmptyWhenViewingAPastYear() throws {
        let today = Self.day(2026, 6, 1)
        let report = try YearReportModel(
            services: makeServices(),
            details: Self.details(YearReport(year: 2025, days: [], totals: [:])),
            selectedYear: 2025,
            preferences: makePreferences(),
            now: { today },
        )

        #expect(report.missingDays.isEmpty)
        #expect(report.missingDayCount == 0)
    }

    // MARK: - Data-issue badge count

    @Test func refreshDataIssueCountCountsMissingDays() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 2, day: 10)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )

        try await services.journal.addManualDay(
            date: date(year: 2026, month: 1, day: 1),
            regions: [.california],
            audit: nil,
        )
        await report.refresh()
        await report.refreshDataIssueCount(force: true)

        #expect(report.dataIssueCount > 0)
    }

    @Test func driftThresholdChangePersists() throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
        let preferences = makePreferences()
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: preferences,
        )

        report.driftThreshold = .km25
        #expect(preferences.driftThresholdMeters == DriftThreshold.km25.rawValue)
    }

    @Test func estimatedTimeVisibilityMirrorsAndPersists() async throws {
        let preferences = makePreferences()
        preferences.showsEstimatedTimeAndPlanning = false
        let report = try YearReportModel(
            services: makeServices(),
            selectedYear: 2026,
            preferences: preferences,
        )

        #expect(report.showsEstimatedTimeAndPlanning == false)

        try await report.setEstimatedTimeAndPlanningEnabled(true)
        #expect(preferences.showsEstimatedTimeAndPlanning)
    }

    @Test func welcomeScopeIsCommittedOnlyOnDoneEvenWithUnreadablePrimaryRegions() async throws {
        let preferences = makePreferences()
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: ScriptedLocationSource(),
            preferences: preferences,
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: preferences,
        )
        let saved = try await services.primaryRegions()
        let draft = RegionsSettingsDraft(existing: nil, welcomeScope: report.regionWelcomeScope)
        draft.welcomeScope = .tracked
        #expect(draft.canSave && !draft.canEditRegions)
        #expect(preferences.regionWelcomeScope == .all)
        try await draft.save(using: report)
        #expect(report.regionWelcomeScope == .tracked)
        #expect(preferences.regionWelcomeScope == .tracked)
        #expect(try await services.primaryRegions() == saved)
    }

    @Test func failedRegionSaveRetainsTheWelcomeDraftForRetry() async throws {
        let preferences = makePreferences()
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            preferences: preferences,
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: preferences,
        )
        let saved = try await services.primaryRegions()
        let draft = RegionsSettingsDraft(existing: saved, welcomeScope: .all)
        draft.welcomeScope = .tracked
        draft.regions.toggle(.ontario)
        await store.failNextPrimaryRegionsWrite()

        await #expect(throws: PrimaryRegionSaveFailure.self) { try await draft.save(using: report) }
        #expect(try await services.primaryRegions() == saved)
        #expect(preferences.regionWelcomeScope == .all)
        #expect(draft.welcomeScope == .tracked && draft.canSave)

        try await draft.save(using: report)
        #expect(try await services.primaryRegions().contains { $0.region == .ontario })
        #expect(report.regionWelcomeScope == .tracked)
    }

    /// The Resolve list keys its scan `.task(id:)` on `dataIssueScanInputs`, so a
    /// drift-threshold change must change that identity — otherwise the list keeps
    /// a stale scan while the badge count moves and the two visibly disagree. The
    /// mirror also has to be observable (it can't read straight through the
    /// non-observable `WherePreferences`) or a dependent view's `body` would never
    /// re-run to re-key the task.
    @Test func dataIssueScanInputsTrackTheDriftThreshold() throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
        let preferences = makePreferences()
        let report = YearReportModel(
            services: services,
            details: Self.details(YearReport(year: 2026, days: [], totals: [:])),
            selectedYear: 2026,
            preferences: preferences,
        )

        let before = report.dataIssueScanInputs
        report.driftThreshold = .km25

        #expect(report.dataIssueScanInputs != before)
        #expect(report.dataIssueScanInputs.driftThreshold == .km25)
    }

    /// A manual "Find issues now" must re-key `dataIssueScanInputs` even though
    /// year / report / threshold are unchanged, so an already-open Resolve list
    /// reloads from the freshly-forced scan rather than keeping a stale one.
    @Test func rescanForIssuesRekeysScanInputs() async throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
        let report = YearReportModel(
            services: services,
            details: Self.details(YearReport(year: 2026, days: [], totals: [:])),
            selectedYear: 2026,
            preferences: makePreferences(),
        )

        let before = report.dataIssueScanInputs
        await report.rescanForIssues()

        #expect(report.dataIssueScanInputs != before)
    }

    @Test func rawGPSWriteRekeysReviewWhenYearReportIsUnchanged() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        let first = LocationSample(
            timestamp: FlightReviewTestSupport.date(hour: 17),
            coordinate: FlightReviewTestSupport.destination,
            horizontalAccuracy: 20,
            source: .gpsSignificantChange,
            recordingDeviceID: CurrentRecordingDevice.preview.id,
        )
        try await store.perform { try await store.add(sample: first) }
        await report.activate()
        defer { report.deactivate() }
        let beforeReport = report.report
        let beforeInputs = report.dataIssueScanInputs
        let beforeScan = report.dataIssueScan?.revision
        let later = LocationSample(
            timestamp: FlightReviewTestSupport.date(hour: 17.5),
            coordinate: FlightReviewTestSupport.destination,
            horizontalAccuracy: 20,
            source: .gpsSignificantChange,
            recordingDeviceID: CurrentRecordingDevice.preview.id,
        )

        try await store.perform { try await store.add(sample: later) }
        await waitUntil { report.dataIssueScan?.revision != beforeScan }

        #expect(report.report == beforeReport)
        #expect(report.dataIssueScanInputs != beforeInputs)
    }

    @Test(arguments: [false, true])
    func flightLabelsRetainNamesForRemovedDevices(removedBeforeLoad: Bool) async throws {
        let store = try TestStore()
        let services = FlightReviewTestSupport.services(store: store, now: Self.day(2026, 3, 16))
        _ = try await services.recording.register(authorization: .always)
        let remoteID = RecordingDeviceID(rawValue: UUID())
        let registeredAt = Self.day(2026, 3, 1)
        try await store.perform {
            try await store.addRecordingDeviceProfile(RecordingDeviceProfile(
                id: remoteID,
                systemName: "iPad",
                kind: .tablet,
                registeredAt: registeredAt,
                registrationGenerationID: .initial,
            ))
        }
        _ = try await services.recording.rename(remoteID, to: "Travel tablet")
        if removedBeforeLoad {
            _ = try await services.recording.remove(remoteID)
        }
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        let flight = FlightReviewTestSupport.flight(recordingSource: .device(remoteID))
        await report.refreshDataIssueCount(force: true)
        #expect(report
            .flightDeviceLabel(flight) ==
            String(localized: .flightStatusDeviceNamed("Travel tablet")))
        if !removedBeforeLoad {
            _ = try await services.recording.remove(remoteID)
            await report.refreshDataIssueCount(force: true)
            #expect(report
                .flightDeviceLabel(flight) ==
                String(localized: .flightStatusDeviceNamed("Travel tablet")))
        }
        #expect(try await services.recording.devices().contains { $0.id == remoteID } == false)
        let unknownID = RecordingDeviceID(rawValue: UUID())
        #expect(report
            .flightDeviceLabel(FlightReviewTestSupport.flight(recordingSource: .device(unknownID)))
            == String(localized: .flightStatusDeviceNamed(unknownID.rawValue.uuidString)))
        #expect(report.flightDeviceLabel(FlightReviewTestSupport.flight(recordingSource: .legacy))
            == String(localized: .flightStatusDeviceLegacy))
        #expect(report
            .flightDeviceLabel(FlightReviewTestSupport
                .flight(recordingSource: .device(services.recording.currentDevice.id)))
            == String(localized: .flightStatusDeviceCurrent))
    }

    @Test func deactivationDiscardsAnInFlightDeviceNameRefresh() async throws {
        let store = try TestStore()
        let services = FlightReviewTestSupport.services(store: store, now: Self.day(2026, 3, 16))
        let remoteID = RecordingDeviceID(rawValue: UUID())
        let registeredAt = Self.day(2026, 3, 1)
        try await store.perform {
            let profile = RecordingDeviceProfile(
                id: remoteID,
                systemName: "iPad",
                kind: .tablet,
                registeredAt: registeredAt,
                registrationGenerationID: .initial,
                hardwareModelIdentifier: "iPad13,18",
            )
            try await store.addRecordingDeviceProfile(profile)
        }
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        let flight = FlightReviewTestSupport.flight(recordingSource: .device(remoteID))
        let gate = TestStore.OperationGate()
        await store.gateNextProfileRead(with: gate)
        let refresh = Task { await report.refreshDataIssueCount(force: true) }
        await gate.waitUntilReached()
        report.deactivate()
        await gate.release()
        await refresh.value
        #expect(report
            .flightDeviceLabel(flight) ==
            String(localized: .flightStatusDeviceNamed(remoteID.rawValue.uuidString)))
        await report.refreshDataIssueCount(force: true)
        #expect(report
            .flightDeviceLabel(flight) ==
            String(localized: .flightStatusDeviceNamed("iPad (10th generation)")))
    }

    @Test func identicalDeviceLabelsStayDistinctAcrossScans() throws {
        let report = PreviewSupport.pairedFlightReport()
        let first = PreviewSupport.secondFlightDevice
        let other =
            try RecordingDeviceID(
                rawValue: #require(UUID(uuidString: "00000000-0000-0000-0000-000000010809")),
            )
        let scan = PreviewSupport.pairedFlightScan()
        report.setDataIssueScan(scan, deviceNames: [first: "Phone", other: "Phone"])
        let label = report.flightDeviceLabel(.device(first))
        #expect(label != report.flightDeviceLabel(.device(other)))
        report.setDataIssueScan(scan, deviceNames: [other: "Phone", first: "Phone"])
        #expect(report.flightDeviceLabel(.device(first)) == label)
        report.setDataIssueScan(scan, deviceNames: [first: "this device"])
        #expect(report
            .flightDeviceLabel(.device(first)) != String(localized: .flightStatusDeviceCurrent))
    }

    @Test(arguments: [true, false])
    func dismissalSurvivesRemountAndScanFailure(hasWait: Bool) async throws {
        let store = try TestStore()
        let report = flightReport(store: store, local: CurrentRecordingDevice.preview.id) {
            PreviewSupport.referenceNow
        }
        let scan = hasWait ? PreviewSupport.pairedFlightScan(ready: true) : PreviewSupport
            .flightScan(state: .ready)
        report.setDataIssueScan(scan)
        let resolve = ResolveModel(services: report.services, source: report)
        let issue = try #require(resolve.dataIssues.first)
        await resolve.dismiss(issue)
        #expect(report.dataIssueCount == 0)
        #expect(report.liveFlightNotice?.journey.isPending == (hasWait ? false : nil))
        await store.failSamples()
        await report.rescanForIssues()
        let reopened = ResolveModel(services: report.services, source: report)
        #expect(reopened.loadError != nil)
        #expect(reopened.dataIssues.isEmpty)
        #expect(reopened.reviews == resolve.reviews)
        #expect(reopened.reviews.count == (hasWait ? 1 : 0))
        #expect(reopened.reviews.first?.proposal == nil)
        #expect(report.dataIssueScan?.journeys == scan.journeys)
        #expect(report.liveFlightNotice?.journey.isPending == (hasWait ? false : nil))
    }

    @Test func liveFlightNoticeIsCurrentDeviceOnlyAndExpiresWithoutRemovingHistory() throws {
        let report = PreviewSupport.loadedYearReportModel()
        let current = PreviewSupport.flightReview(state: .flightLikely)
        let flight = try #require(current.flight)
        let remoteFlight = FlightAssessment(
            id: .init(
                recordingSource: .device(RecordingDeviceID(rawValue: UUID())),
                departureSampleID: flight.id.departureSampleID,
            ),
            startedAt: flight.startedAt,
            lastObservationAt: flight.lastObservationAt,
            lastFlightAt: flight.lastFlightAt,
            airborneSampleIDs: flight.airborneSampleIDs,
            groundSampleIDs: flight.groundSampleIDs,
            peakSpeedKMH: flight.peakSpeedKMH,
            progress: flight.progress,
            inferredEndpoints: flight.inferredEndpoints,
            supportedIntervals: [.init(
                start: flight.startedAt,
                end: flight.lastFlightAt,
                kind: .observedMotion,
            )],
        )
        let remote = GPSCorrectionReview(
            id: current.id,
            day: current.day,
            points: [],
            state: .pending(remoteFlight),
        )
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [remote],
            completedFlights: [],
            journeys: remote.flights.map(FlightJourney.init),
            nextReassessmentAt: nil,
        ))
        #expect(report.liveFlightReview == nil)
        #expect(report.hasCorrectionReviews)
        #expect(report.dataIssueCount == 0)

        let shared = GPSCorrectionReview(
            id: current.id,
            day: current.day,
            points: [],
            state: .pending(remoteFlight),
            flights: [flight, remoteFlight],
        )
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [shared],
            completedFlights: [],
            journeys: shared.flights.map(FlightJourney.init),
            nextReassessmentAt: nil,
        ))
        #expect(report.liveFlightReview == shared)
        #expect(report.liveFlightNotice?.journey.representative == flight)

        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [current],
            completedFlights: [],
            journeys: current.flights.map(FlightJourney.init),
            nextReassessmentAt: nil,
        ))
        #expect(report.liveFlightReview == current)

        let expiredFlight = FlightAssessment(
            id: flight.id,
            startedAt: flight.startedAt.addingTimeInterval(-24 * 60 * 60),
            lastObservationAt: flight.lastObservationAt,
            lastFlightAt: flight.lastFlightAt.addingTimeInterval(-24 * 60 * 60),
            airborneSampleIDs: flight.airborneSampleIDs,
            groundSampleIDs: flight.groundSampleIDs,
            peakSpeedKMH: flight.peakSpeedKMH,
            progress: .awaitingArrival,
            inferredEndpoints: flight.inferredEndpoints,
            supportedIntervals: [.init(
                start: flight.startedAt.addingTimeInterval(-24 * 60 * 60),
                end: flight.lastFlightAt.addingTimeInterval(-24 * 60 * 60),
                kind: .observedMotion,
            )],
        )
        let expired = GPSCorrectionReview(
            id: current.id,
            day: current.day,
            points: [],
            state: .pending(expiredFlight),
        )
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [expired],
            completedFlights: [],
            journeys: expired.flights.map(FlightJourney.init),
            nextReassessmentAt: nil,
        ))
        #expect(report.liveFlightReview == nil)
        #expect(report.correctionReviews == [expired])
    }

    @Test(arguments: [false, true])
    func sharedArrivalCanJoinAndSplitWithoutChangingReviews(localConfirmed: Bool) throws {
        let matched = PreviewSupport.pairedFlightScan()
        let split = PreviewSupport.pairedFlightScan(matched: false)
        let now = PreviewSupport.referenceNow
        let device = localConfirmed ? PreviewSupport.secondFlightDevice : CurrentRecordingDevice
            .preview.id
        let report = try flightReport(store: TestStore(), local: device, now: { now })
        #expect(matched.reviews == split.reviews)
        #expect(matched.completedFlights == split.completedFlights)
        for scan in [split, matched, split, matched] {
            report.setDataIssueScan(scan)
            let notice = try #require(report.liveFlightNotice)
            #expect(notice.review == scan.reviews.first)
            #expect(notice.journey.members.count == (scan.journeys.count == 1 ? 2 : 1))
            #expect(notice.journey.isPending == (!localConfirmed && scan.journeys.count == 2))
        }
        let ready = PreviewSupport.pairedFlightScan(ready: true)
        let dismissed = try #require(ready.reviews.first?.dismissingProposal())
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [dismissed],
            completedFlights: ready.completedFlights,
            journeys: ready.journeys,
            nextReassessmentAt: nil,
        ))
        #expect(report.liveFlightNotice?.journey.isPending == false)
        #expect(report.liveFlightReview?.proposal == nil)
        report.setDataIssueScan(DataIssueScanResult(
            revision: UUID(),
            issues: [],
            reviews: [],
            completedFlights: ready.completedFlights,
            journeys: ready.journeys,
            nextReassessmentAt: nil,
        ))
        #expect(report.liveFlightNotice == nil)
    }

    private func flightReport(
        store: TestStore,
        local: RecordingDeviceID,
        now: @escaping @Sendable () -> Date,
    ) -> YearReportModel {
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            installationContext: InstallationRecordingContext(
                currentDevice: CurrentRecordingDevice(id: local, systemName: "Phone", kind: .phone),
                registeredAt: .distantPast,
                recordingChoice: .on(enabledAt: .distantPast),
                isRejoining: false,
            ),
            now: now,
        )
        return YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: now,
        )
    }

    @Test(arguments: [false, true], [false, true])
    func cruiseExpiresDuringAReadAcrossNewYear(localFirst: Bool, deactivate: Bool) async throws {
        let store = try TestStore()
        let midnight = Self.day(2026, 1, 1)
        let first = CurrentRecordingDevice.preview.id
        let second = PreviewSupport.secondFlightDevice
        let remote = localFirst ? second : first
        let fixes: [(RecordingDeviceID, Double, Double)] = [
            (first, -10.25, 0),
            (first, -5.25, 75),
            (first, -0.25, 150),
            (first, 0.25, 157.5),
            (second, -10.25, 0),
            (second, -5.25, 75),
            (second, 0.25, 157.5),
            (second, 1.25, 157.5),
        ]
        try await store.perform {
            try await store.addRecordingDeviceProfile(RecordingDeviceProfile(
                id: remote,
                systemName: "Phone",
                kind: .phone,
                registeredAt: midnight,
                registrationGenerationID: .initial,
                nickname: "Travel phone",
            ))
            for (device, minutes, east) in fixes {
                try await store.add(sample: LocationSample(
                    timestamp: midnight.addingTimeInterval(minutes * 60),
                    coordinate: Coordinate(latitude: 0, longitude: east / 111.195),
                    horizontalAccuracy: 5,
                    source: .gpsSignificantChange,
                    recordingDeviceID: device,
                ))
            }
        }
        let clock = Mutex(midnight.addingTimeInterval(120))
        let report = flightReport(store: store, local: localFirst ? first : second) {
            clock.withLock { $0 }
        }
        await report.activate()
        defer { report.deactivate() }
        let initial = try #require(report.dataIssueScan)
        #expect(initial.reviews.flatMap(\.flights).map(\.progress) == [.awaitingArrival])
        try #require(report.liveFlightNotice?.journey.progress == .flightLikely)
        report.setDataIssueScan(initial, deviceNames: [:])
        let names = TestStore.OperationGate()
        if !deactivate {
            await store.gateNextProfileRead(with: names)
        }
        let gate = TestStore.OperationGate()
        await store.gateNextSamplesRead(with: gate)
        let reads = await store.sampleReadCount
        let request = Task { await report.refreshDataIssueCount(force: true) }
        await gate.waitUntilReached()
        clock.withLock { $0 = midnight.addingTimeInterval(31 * 60) }
        if deactivate {
            report.deactivate()
        }
        await gate.release()
        if !deactivate {
            await names.waitUntilReached()
            await names.release()
        }
        await request.value
        if deactivate {
            #expect(report.dataIssueScan?.revision == initial.revision)
            #expect(await store.sampleReadCount == reads + 1)
        } else {
            try await waitForAsync { report.liveFlightNotice?.journey.progress == .awaitingArrival }
            #expect(report.dataIssueScan?.nextReassessmentAt == nil)
            #expect(report.correctionReviews == initial.reviews)
            #expect(await store.sampleReadCount == reads + 2)
            try await waitForAsync {
                report
                    .flightDeviceLabel(.device(remote)) ==
                    String(localized: .flightStatusDeviceNamed("Travel phone"))
            }
        }
    }

    @Test func sharedNoticeNavigatesToLatestVisibleTravelDayInEitherOrder() throws {
        let day = Self.cday(2026, 3, 15)
        let trip = FlightHistoryFixture(overnightInto: day, calendar: Self.calendar)
        guard case let .device(local) = trip.first.id.recordingSource else {
            Issue.record("Expected a local recording")
            return
        }
        let now = trip.journey.noticeDate
        let report = try flightReport(store: TestStore(), local: local, now: { now })
        func review(_ date: CalendarDay, _ flight: FlightAssessment) -> GPSCorrectionReview {
            GPSCorrectionReview(
                id: .flightDay(day: date),
                day: DayPresence(day: date, regions: []),
                points: [],
                state: .completed(flight),
            )
        }
        let departure = review(day.adding(days: -1), trip.first)
        let arrival = review(day, trip.second)
        let restoration = review(day.adding(days: 2), trip.second)
        for reviews in [[departure, arrival, restoration], [restoration, arrival, departure]] {
            report.setDataIssueScan(DataIssueScanResult(
                revision: UUID(),
                issues: [],
                reviews: reviews,
                completedFlights: [trip.first, trip.second],
                journeys: [trip.journey],
                nextReassessmentAt: nil,
            ))
            let notice = try #require(report.liveFlightNotice)
            #expect(notice.review == arrival)
            #expect(notice.journey.progress.arrival?.isTimingUncertain == true)
            #expect(notice.journey.noticeDate == now)
        }
    }

    @Test func changingFlightNoticeDurationUpdatesTheCurrentBannerAndPreservesItsReview() throws {
        let review = PreviewSupport.flightReview(state: .completed)
        let flight = try #require(review.flight)
        let preferences = makePreferences()
        let now = flight.lastObservationAt.addingTimeInterval(3 * 3600)
        let report = YearReportModel(
            services: PreviewSupport.previewServices(),
            preferences: preferences,
            now: { now },
        )
        report.setDataIssueScan(PreviewSupport.flightScan(state: .completed))

        #expect(report.liveFlightReview == review)
        report.flightNoticeDuration = .hours3
        #expect(report.liveFlightReview == nil)
        #expect(report.correctionReviews == [review])
        #expect(preferences.flightNoticeDuration == .hours3)
        report.flightNoticeDuration = .hours6
        #expect(report.liveFlightReview == review)
    }

    @Test func activeFlightNoticeExpiresWithoutStartingAnotherScan() async throws {
        let scan = PreviewSupport.flightScan(state: .completed)
        let review = try #require(scan.reviews.first)
        let flight = try #require(review.flight)
        let cutoff = flight.lastObservationAt.addingTimeInterval(3600)
        let clock = Mutex(cutoff.addingTimeInterval(-0.1))
        let preferences = makePreferences()
        preferences.flightNoticeDuration = .hour1
        let report = YearReportModel(
            services: PreviewSupport.previewServices(),
            preferences: preferences,
            now: { clock.withLock { $0 } },
        )
        await report.activate()
        defer { report.deactivate() }
        report.setDataIssueScan(scan)
        try #require(report.liveFlightReview == review)

        clock.withLock { $0 = cutoff }
        try await waitForAsync { report.liveFlightReview == nil }
        #expect(report.correctionReviews == [review])
        #expect(report.dataIssueScan?.revision == scan.revision)
    }

    @Test func deactivationPreventsAnInFlightActivationFromStartingNewScans() async throws {
        let store = try TestStore()
        let now = FlightReviewTestSupport.date(hour: 18)
        let services = FlightReviewTestSupport.services(store: store, now: now)
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        await store.enableFirstSamplesGate()
        let activation = Task { await report.activate() }
        await store.awaitFirstSamplesCall()

        report.deactivate()
        await store.releaseFirstSamplesCall()
        await activation.value

        #expect(report.report == nil)
        #expect(report.dataIssueScan == nil)
    }

    // MARK: - Store-change observer

    /// The write path no longer refreshes inline: a manual edit commits, the
    /// store pings `changes()`, and the data-change observer re-pulls the report
    /// + badge count. Proves the single read path keeps the UI honest.
    @Test func manualWriteRefreshesViaDataChangeObserver() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 2, day: 10)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )

        // Observer only — no `refresh()` called here, so any state change must
        // arrive through the committed write's ping.
        report.observeDataChanges()
        #expect(report.report == nil)

        try await report.setManualDay(
            date: date(year: 2026, month: 1, day: 1),
            regions: [.california],
        )

        // The observer re-pulls the report first, then the badge count, so wait
        // for the *count* to land rather than just the report — otherwise this
        // races the two awaits and can read a stale 0 count between them.
        await waitUntil { report.report?.days.isEmpty == false && report.dataIssueCount > 0 }
        #expect(report.report?.days.isEmpty == false)
        #expect(report.dataIssueCount > 0)
    }

    /// Guards against a retain cycle through the long-lived data-change observer:
    /// it captures `[weak self]` and `deinit` cancels it, so dropping the last
    /// strong reference deallocates the model even while the task is parked in
    /// `for await` (a quiet store emits nothing on its own).
    @Test func deinitsWhileObservingDataChanges() throws {
        let store = try TestStore()
        weak var weakReport: YearReportModel?
        do {
            let services = WhereServices.forTesting(
                store: store,
                locationSource: ScriptedLocationSource(),
                reminderScheduler: NoopLoggingReminderScheduler(),
                widgetRefresher: NoopWidgetTimelineRefresher(),
            )
            let report = YearReportModel(
                services: services,
                selectedYear: 2026,
                preferences: makePreferences(),
            )
            weakReport = report
            report.observeDataChanges()
            #expect(weakReport != nil)
        }
        #expect(weakReport == nil)
    }

    // MARK: - Scene activate / deactivate (the background-rescan leak fix)

    /// `activate()` subscribes and pulls, so the scene shows fresh data the moment
    /// it appears and stays live for later writes without a second `activate()`.
    @Test func activatePullsFreshDataAndStaysLive() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 2, day: 10)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )
        try await services.journal.addManualDay(
            date: date(year: 2026, month: 1, day: 1),
            regions: [.california],
            audit: nil,
        )

        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        await report.activate()
        #expect(report.report?.days.count == 1)
        #expect(report.loadState == .loaded)

        // Still subscribed — a later committed write re-pulls on its own.
        try await report.setManualDay(
            date: date(year: 2026, month: 1, day: 2),
            regions: [.california],
        )
        await waitUntil { report.report?.days.count == 2 }
    }

    /// The leak fix: once the scene backgrounds, `deactivate()` cancels the
    /// subscription so a committed write drives no refresh. Proven against a live
    /// probe sharing the same store — both subscribe to the same fan-out, so by
    /// the time the probe reacts to the write the paused model has already seen
    /// (and ignored) the same ping.
    @Test func deactivateStopsRefreshingOnWrites() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 2, day: 10)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )

        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        await report.activate()
        #expect(report.report?.days.count == 0)
        report.deactivate()

        let probe = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        await probe.activate()

        try await services.journal.addManualDay(
            date: date(year: 2026, month: 1, day: 1),
            regions: [.california],
            audit: nil,
        )
        await waitUntil { probe.report?.days.count == 1 }

        // The paused model never re-pulled off the same signal.
        #expect(report.report?.days.count == 0)
    }

    /// Reactivating on foreground re-subscribes *and* pulls, so a write that
    /// landed while the scene was backgrounded (live GPS, a remote sync) is caught
    /// up — the deactivate/activate pair can't strand the UI on stale data.
    @Test func reactivatingAfterBackgroundPullsTheGap() async throws {
        let store = try TestStore()
        let now = date(year: 2026, month: 2, day: 10)
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
            reminderScheduler: NoopLoggingReminderScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
            now: { now },
        )

        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
            now: { now },
        )
        await report.activate()
        #expect(report.report?.days.count == 0)
        report.deactivate()

        // A write while "backgrounded" — the paused model can't observe it.
        try await services.journal.addManualDay(
            date: date(year: 2026, month: 1, day: 1),
            regions: [.california],
            audit: nil,
        )
        #expect(report.report?.days.count == 0)

        // Foregrounding re-subscribes and pulls the gap.
        await report.activate()
        #expect(report.report?.days.count == 1)
    }

    // MARK: - Evidence day keys

    @Test func calendarEvidenceKeepsLastGoodRowsOnFailureAndRetriesSameDay() async throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        let day = Self.cday(2026, 10, 14)
        let date = Self.day(2026, 10, 14)
        #expect(report.isLoadingEvidence)
        await store.failNextEvidenceRead()
        await report.refreshEvidenceDayKeys()
        #expect(!report.isLoadingEvidence)
        #expect(report.evidenceError is EvidenceReadFailure)
        await report.refreshEvidenceDayKeys()
        #expect(report.evidenceError == nil)
        #expect(report.evidenceByDay.isEmpty)

        let note = Evidence(
            kind: .document,
            capturedAt: date,
            note: "Trip",
            contentType: .plainText,
        )
        try await services.journal.addEvidence(note)
        await report.refreshEvidenceDayKeys()
        let file = Evidence(kind: .photo, capturedAt: date, contentType: .image)
        try await services.journal.addEvidence(file, blob: Data([1]))
        await store.failNextEvidenceRead()
        await report.refreshEvidenceDayKeys()
        #expect(report.evidenceByDay[day]?.map(\.id) == [note.id])
        #expect(report.evidenceDayKeys == [day])
        #expect(report.evidenceError is EvidenceReadFailure)
        await report.refreshEvidenceDayKeys()
        let items = try #require(report.evidenceByDay[day])
        #expect(Set(items.map(\.id)) == [note.id, file.id])
        #expect(report.evidenceDayKeys == [day])
        #expect(report.evidenceError == nil)
        #expect(await store.blobReadCount == 0)
    }

    @Test(arguments: [false, true])
    func newerEvidenceWinsOverLateResults(failOlderRead: Bool) async throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        let gate = TestStore.OperationGate()
        await store.gateNextEvidenceRead(with: gate)
        if failOlderRead {
            await store.failNextEvidenceRead()
        }
        let pending = Task { await report.refreshEvidenceDayKeys() }
        await gate.waitUntilReached()
        let item = Evidence(
            kind: .email,
            capturedAt: Self.day(2026, 10, 14),
            contentType: .plainText,
        )
        try await services.journal.addEvidence(item)
        await report.refreshEvidenceDayKeys()
        await gate.release()
        await pending.value
        #expect(report.evidenceError == nil)
        #expect(report.evidenceByDay[Self.cday(2026, 10, 14)]?.first?.id == item.id)
    }

    @Test func yearAndLifecycleChangesInvalidateSuspendedCalendarReads() async throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        let gate = TestStore.OperationGate()
        await store.gateNextEvidenceRead(with: gate)
        let pending = Task { await report.refreshEvidenceDayKeys() }
        await gate.waitUntilReached()
        await report.select(year: 2025)
        let item = Evidence(
            kind: .email,
            capturedAt: Self.day(2026, 10, 14),
            contentType: .plainText,
        )
        try await services.journal.addEvidence(item)
        await report.select(year: 2026)
        await gate.release()
        await pending.value
        #expect(report.evidenceDayKeys == [Self.cday(2026, 10, 14)])

        let failure = TestStore.OperationGate()
        await store.gateNextEvidenceRead(with: failure)
        await store.failNextEvidenceRead()
        let refresh = Task { await report.refreshEvidenceDayKeys() }
        await failure.waitUntilReached()
        report.deactivate()
        await failure.release()
        await refresh.value
        #expect(report.evidenceError == nil)
        #expect(report.evidenceDayKeys == [Self.cday(2026, 10, 14)])
    }

    /// `activate()` loads the evidence day-keys the calendar badge reads, keyed
    /// to the capture day (in the model's calendar).
    @Test func activateLoadsEvidenceDayKeys() async throws {
        let services = try makeServices()
        let captured = date(year: 2026, month: 3, day: 4)
        try await services.journal.addEvidence(
            Evidence(kind: .planeTicket, capturedAt: captured, contentType: .pdf),
            blob: nil,
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )

        await report.activate()

        #expect(report.evidenceDayKeys == [Self.cday(2026, 3, 4)])
    }

    /// Adding evidence pings the store-change signal, so the observer re-pulls
    /// the day-keys without an explicit refresh — the calendar lights up on its
    /// own.
    @Test func addingEvidenceRefreshesDayKeysViaObserver() async throws {
        let services = try makeServices()
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        report.observeDataChanges()

        try await services.journal.addEvidence(
            Evidence(
                kind: .document,
                capturedAt: date(year: 2026, month: 7, day: 9),
                contentType: .pdf,
            ),
            blob: nil,
        )

        await waitUntil { report.evidenceDayKeys == [Self.cday(2026, 7, 9)] }
    }

    /// Switching years clears the previous year's markers immediately so the
    /// calendar can't badge the new year's days with the old year's evidence.
    @Test func selectingYearClearsEvidenceDayKeys() async throws {
        let services = try makeServices()
        try await services.journal.addEvidence(
            Evidence(
                kind: .photo,
                capturedAt: date(year: 2026, month: 5, day: 2),
                contentType: .image,
            ),
            blob: nil,
        )
        let report = YearReportModel(
            services: services,
            selectedYear: 2026,
            preferences: makePreferences(),
        )
        await report.activate()
        #expect(report.evidenceDayKeys == [Self.cday(2026, 5, 2)])

        await report.select(year: 2025)
        #expect(report.evidenceDayKeys.isEmpty)
    }

    private func waitUntil(
        timeout: Duration = .seconds(2),
        _ predicate: () -> Bool,
    ) async {
        let deadline = ContinuousClock.now.advanced(by: timeout)
        while ContinuousClock.now < deadline {
            if predicate() {
                return
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(predicate(), "condition was not met before timeout")
    }

    private static func details(_ report: YearReport) -> YearReportDetails {
        YearReportDetails(
            primaryRegions: [.california, .newYork],
            report: report,
            primaryRegionLocations: [:],
        )
    }
}
