import Foundation
import RegionKit

/// Rebuilds every projection affected by a remote, backup, or device-ledger write.
private struct DerivedDataReconciler {
    let store: any WhereStore
    let arrivals: RegionArrivals
    let liveAttribution: RegionAttribution?
    let resolution: DataIssueScanner
    let reminders: ReminderReconciler
    let summary: DailySummaryReconciler
    let issueAlerts: DataIssueAlertReconciler
    let widgets: WidgetSnapshotPublisher

    func reconcile() async {
        if let liveAttribution {
            await liveAttribution.reconcile()
            await arrivals.setTrackedRegions(Set(liveAttribution.loadedRegions))
        }
        await arrivals.reconcileEvidence(using: store)
        await resolution.invalidate()
        await reminders.reconcile()
        await summary.reconcile()
        await issueAlerts.reconcile()
        await widgets.publish()
    }
}

/// The Where feature's service layer: a small `Sendable` container of the
/// focused collaborators that, together, do everything the old `WhereController`
/// god-actor used to. In the app one is assembled per `WhereScope` — the real
/// world's by `WhereBootstrap` when the launch resolves it, a demo world's in
/// memory — and `WhereSession` holds it and talks to the collaborators directly
/// (`await services.journal.…`, `await services.reports.…`).
///
/// The only cross-cutting operation that doesn't belong to a single
/// collaborator is `reset()` (pause GPS, erase synced user data, retire recording
/// authority, then discard pending fixes) — it lives here so teardown stays in
/// Core rather than leaking into the UI layer.
public struct WhereServices: WhereShutdownable {
    /// Pure reads: `YearReport` + location projections.
    public let reports: ReportReader
    /// Absent for installations configured for local storage only.
    public let cloudSync: CloudSyncStatus?
    /// Lazy, read-only expansion of non-primary history for Elsewhere browsing.
    public let elsewhere: ElsewhereResolver
    /// Pure reads over user-attached evidence (per-year list, per-day keys for
    /// the calendar badge, attachment bytes). Writes go through `journal`.
    public let evidence: EvidenceReader
    /// Widget snapshot publishing + freshness policy.
    public let widgets: WidgetSnapshotPublisher
    /// Daily logging-reminder intent + badge/schedule reconciliation.
    public let reminders: ReminderReconciler
    /// Daily summary recap intent + reconciliation.
    public let summary: DailySummaryReconciler
    /// "Issues to resolve" notification intent + reconciliation. The
    /// unresolved-issue count it tracks also feeds the app-icon badge via
    /// `reminders`.
    public let issueAlerts: DataIssueAlertReconciler
    /// Live GPS ingestion: monitoring, retry queue, authorization.
    public let ingestor: LocationIngestor
    /// Synced per-device recording intent and the current installation's
    /// serialized physical start/stop reconciliation.
    public let recording: DeviceRecordingController
    /// User-sourced writes: manual days, backfills, clears, evidence.
    public let journal: DayJournal
    /// Backup export / import.
    public let backup: BackupCoordinator
    /// The single synced “I’ll be here through…” intent used by location
    /// forecasts.
    public let plannedStays: PlannedStayCoordinator
    /// Best-effort current-location verification for the planned-stay editor.
    public let plannedStayLocation: PlannedStayLocationVerifier
    /// Confidence-gated live tracked-region lookup for presentation acknowledgements.
    public let currentRegion: CurrentRegionResolver
    public let regionArrivals: RegionArrivals
    /// Data-quality issue detection for the Resolve tab.
    public let resolution: DataIssueScanner
    /// Exact GPS correction reviews, transactional Apply, and reset tombstones.
    public let corrections: SampleCorrectionCoordinator
    /// The persistence boundary, retained so `dataChangeUpdates()` can hand out
    /// the store's `changes()` stream — the single read-refresh signal every
    /// write origin (manual edit, live GPS, remote sync) funnels through.
    /// Plumbing, so it stays off the public surface.
    let store: any WhereStore
    /// The attribution policy every collaborator was built with (in production
    /// the live tracked-regions `RegionAttribution`). Retained so a derived
    /// stack (`forIntents(sharingStoreOf:)`) shares the *same* attributor
    /// rather than deriving a second live attribution over the same store.
    let attributor: any RegionAttributing
    /// The notification and widget seams the stack was built with, retained so
    /// a derived stack (`forIntents(sharingStoreOf:)`) reconciles through the
    /// *same* ones. Re-minting real ones would let a stack derived from a demo
    /// world — assembled entirely out of no-ops — post a real notification or
    /// reload the user's widgets.
    let reminderScheduler: any LoggingReminderScheduling
    let summaryScheduler: any DailySummaryScheduling
    let issueAlertScheduler: any DataIssueAlertScheduling
    let widgetRefresher: any WidgetTimelineRefreshing
    /// The aggregation policy (calendar + time zone) the stack was built with,
    /// retained so a derived stack buckets days identically.
    let aggregator: DayAggregator
    /// The clock the stack was built with, retained so a derived stack can't
    /// diverge from an injected test/preview clock.
    let now: @Sendable () -> Date
    /// Device-local installation identity and its explicitly confirmed first policy.
    /// Retained as one composition value so registration, sample attribution, and a derived
    /// App Intents stack cannot accidentally describe different installations.
    let installationContext: InstallationRecordingContext
    /// Owns the remote-import observation task for this service lifetime.
    private let remoteDataChangeReconciler: RemoteDataChangeReconciler
    /// Present only when this stack owns live tracked-region observation.
    private let liveAttribution: RegionAttribution?

    /// Lifecycle observation only; consumers do not use this as a second data read path.
    public func remoteDataChangeUpdates() -> AsyncStream<Void> {
        store.remoteChanges()
    }

    /// Retire owned loops and GPS without erasing user data or the durable retry outbox.
    public func shutdown() async {
        await cloudSync?.invalidate()
        await recording.shutdown()
        await regionArrivals.shutdown()
        await remoteDataChangeReconciler.shutdown()
        await liveAttribution?.shutdown()
        await resolution.shutdown()
    }

    #if DEBUG
        /// Builds an isolated test or preview stack with fixed region geometry. The default
        /// schedulers, widget refresher and outbox have no external side effects. Supply a spy
        /// or a real implementation when its behavior is part of the test.
        @_spi(Testing)
        public static func forTesting(
            store: any WhereStore,
            cloudSync: CloudSyncStatus? = nil,
            locationSource: any LocationSource,
            preferences: WherePreferences = WherePreferences(store: InMemoryKeyValueStore()),
            installationContext: InstallationRecordingContext = .testing,
            attributor: any RegionAttributing = RegionAttributor.shared,
            aggregator: DayAggregator = DayAggregator(),
            reminderScheduler: any LoggingReminderScheduling = NoopLoggingReminderScheduler(),
            summaryScheduler: any DailySummaryScheduling = NoopDailySummaryScheduler(),
            issueAlertScheduler: any DataIssueAlertScheduling = NoopDataIssueAlertScheduler(),
            arrivalScheduler: any RegionArrivalNotificationScheduling =
                NoopRegionArrivalScheduler(),
            arrivalActivity: RegionArrivalNotificationActivity = .init(),
            widgetRefresher: any WidgetTimelineRefreshing = NoopWidgetTimelineRefresher(),
            locationOutbox: any LocationOutbox = NoopLocationOutbox(),
            importRecoveryPersistence: any BackupImportRecoveryPersisting =
                NoopBackupImportRecoveryPersistence(),
            updateShareAuthor: @escaping @Sendable (WhereDataGenerationID?) async throws
                -> Void = { _ in },
            now: @escaping @Sendable () -> Date = { Date() },
        ) -> WhereServices {
            WhereServices(
                store: store,
                cloudSync: cloudSync,
                locationSource: locationSource,
                preferences: preferences,
                installationContext: installationContext,
                attributor: attributor,
                liveAttribution: nil,
                aggregator: aggregator,
                reminderScheduler: reminderScheduler,
                summaryScheduler: summaryScheduler,
                issueAlertScheduler: issueAlertScheduler,
                arrivalScheduler: arrivalScheduler,
                arrivalActivity: arrivalActivity,
                widgetRefresher: widgetRefresher,
                locationOutbox: locationOutbox,
                importRecoveryPersistence: importRecoveryPersistence,
                updateShareAuthor: updateShareAuthor,
                now: now,
            )
        }
    #endif

    init(
        store: any WhereStore,
        cloudSync: CloudSyncStatus?,
        locationSource: any LocationSource,
        preferences: WherePreferences,
        installationContext: InstallationRecordingContext,
        attributor: any RegionAttributing,
        liveAttribution: RegionAttribution?,
        aggregator: DayAggregator,
        reminderScheduler: any LoggingReminderScheduling,
        summaryScheduler: any DailySummaryScheduling,
        issueAlertScheduler: any DataIssueAlertScheduling,
        arrivalScheduler: any RegionArrivalNotificationScheduling,
        arrivalActivity: RegionArrivalNotificationActivity,
        widgetRefresher: any WidgetTimelineRefreshing,
        locationOutbox: any LocationOutbox,
        importRecoveryPersistence: any BackupImportRecoveryPersisting,
        updateShareAuthor: @escaping @Sendable (WhereDataGenerationID?) async throws -> Void,
        now: @escaping @Sendable () -> Date,
    ) {
        let currentDevice = installationContext.currentDevice
        let arrivals = RegionArrivals(
            preferences: preferences,
            deviceID: currentDevice.id,
            scheduler: arrivalScheduler,
            activity: arrivalActivity,
        )
        let elsewhere = ElsewhereResolver()
        let welcome = WelcomeTracking(
            arrivals: arrivals,
            tracked: attributor,
            elsewhere: elsewhere,
            now: now,
        )
        let reports = ReportReader(store: store, aggregator: aggregator, attributor: attributor)
        let evidence = EvidenceReader(store: store, aggregator: aggregator)
        // Built before the reconcilers that consume it: the reminder reconciler
        // folds its unresolved-issue count into the app-icon badge, and the
        // issue-alert reconciler drives the "issues to resolve" notification off
        // it. Subscribes to `store.changes()` and drops its cache on every commit,
        // so a `force: false` read stays honest even when no session is alive to
        // force a rescan (e.g. a headless background GPS ingest).
        let resolution = DataIssueScanner(
            reportReader: reports,
            attributor: attributor,
            calendar: aggregator.calendar,
            now: now,
            storeChanges: store.changes(),
        )
        let reminders = ReminderReconciler(
            scheduler: reminderScheduler,
            reportReader: reports,
            issueScanner: resolution,
            calendar: aggregator.calendar,
            now: now,
        )
        let summary = DailySummaryReconciler(
            scheduler: summaryScheduler,
            reportReader: reports,
            calendar: aggregator.calendar,
            now: now,
        )
        let issueAlerts = DataIssueAlertReconciler(
            scheduler: issueAlertScheduler,
            scanner: resolution,
            calendar: aggregator.calendar,
            now: now,
        )
        // The reader runs in *this* (app) process and shares the store, calendar,
        // and attributor so the published snapshot's day/year line up with
        // everything else reported.
        let widgetReader = WidgetDataReader(
            store: store,
            aggregator: aggregator,
            attributor: attributor,
        )
        let widgets = WidgetSnapshotPublisher(
            widgetReader: widgetReader,
            widgetRefresher: widgetRefresher,
            attributor: attributor,
            calendar: aggregator.calendar,
            now: now,
        )
        let derivedData = DerivedDataReconciler(
            store: store,
            arrivals: arrivals,
            liveAttribution: liveAttribution,
            resolution: resolution,
            reminders: reminders,
            summary: summary,
            issueAlerts: issueAlerts,
            widgets: widgets,
        )
        // After each committed GPS persist, reconcile the badge/reminders and
        // republish the widget snapshot. A live single sample uses the cheap
        // change-detection unless a drain also re-persisted other days; a
        // resume/drain-only batch reconciles fully and publishes only if it
        // actually persisted anything.
        let ingestor = LocationIngestor(
            store: store,
            locationSource: locationSource,
            recordingDeviceID: currentDevice.id,
            calendar: aggregator.calendar,
            outbox: locationOutbox,
            welcome: welcome,
            onPersisted: { outcome in
                if let sample = outcome.liveSample {
                    // Hot live-sample path: the reminder reconcile carries the
                    // badge (including its issue count) and self-throttles once
                    // today is covered. The issue-alert notification is less
                    // latency-sensitive and refreshes on the drain/write paths
                    // and every foreground, so it stays off this per-sample path.
                    await reminders.reconcileAfterIngest(changedDays: outcome.changedDays)
                    if outcome.needsFullWidgetRebuild {
                        await widgets.publish()
                    } else {
                        await widgets.publishAfterIngest(of: sample)
                    }
                } else if !outcome.changedDays.isEmpty {
                    await reminders.reconcile()
                    await issueAlerts.reconcile()
                    if outcome.needsFullWidgetRebuild {
                        await widgets.publish()
                    }
                }
            },
        )
        let recording = DeviceRecordingController(
            store: store,
            ingestor: ingestor,
            installationContext: installationContext,
            updateShareAuthor: updateShareAuthor,
            now: now,
            onPolicyChanged: {
                // A cutoff can remove already-materialized history, so every derived output
                // must rebuild rather than waiting for its normal freshness window.
                await derivedData.reconcile()
            },
        )
        let journal = DayJournal(
            store: store,
            aggregator: aggregator,
            reminders: reminders,
            issueAlerts: issueAlerts,
            issueScanner: resolution,
            widgets: widgets,
            currentDeviceID: currentDevice.id,
            now: now,
        )
        let backup = BackupCoordinator(
            store: store,
            currentDeviceID: currentDevice.id,
            now: now,
            importLifecycle: .init(
                prepare: { _ in try await recording.pause() },
                didCommit: { strategy in
                    do {
                        try await recording.resumeAfterImport(
                            discardPendingSamples: strategy == .replace,
                        )
                    } catch {
                        // The data transaction committed even though privacy-critical sidecar
                        // cleanup did not. Rebuild every projection before surfacing that honest
                        // partial-success error; never leave widgets/notifications on old data.
                        await derivedData.reconcile()
                        throw error
                    }
                    await derivedData.reconcile()
                },
                didRollBack: { _ in await recording.resumeAfterImportRollback() },
            ),
            importRecoveryPersistence: importRecoveryPersistence,
        )
        // Local writers await their focused fan-out above. A CloudKit/sibling-process import has
        // no local caller, so observe the remote-only stream and rebuild every derived output.
        let remoteDataChangeReconciler = RemoteDataChangeReconciler(
            changes: store.remoteChanges(),
            reconcile: { await derivedData.reconcile() },
        )
        let plannedStays = PlannedStayCoordinator(
            store: store,
            currentDeviceID: currentDevice.id,
            now: now,
        )
        let plannedStayLocation = PlannedStayLocationVerifier(
            ingestor: ingestor,
            attributor: attributor,
        )
        let currentRegion = CurrentRegionResolver(ingestor: ingestor)
        self.reports = reports
        self.elsewhere = elsewhere
        regionArrivals = arrivals
        self.evidence = evidence
        self.reminders = reminders
        self.summary = summary
        self.issueAlerts = issueAlerts
        self.widgets = widgets
        self.ingestor = ingestor
        self.recording = recording
        self.journal = journal
        self.backup = backup
        self.plannedStays = plannedStays
        self.plannedStayLocation = plannedStayLocation
        self.currentRegion = currentRegion
        self.resolution = resolution
        corrections = SampleCorrectionCoordinator(
            store: store,
            reports: reports,
            currentDeviceID: currentDevice.id,
            calendar: aggregator.calendar,
            now: now,
            onCommitted: { await derivedData.reconcile() },
        )
        self.store = store
        self.cloudSync = cloudSync
        self.attributor = attributor
        self.liveAttribution = liveAttribution
        self.aggregator = aggregator
        self.reminderScheduler = reminderScheduler
        self.summaryScheduler = summaryScheduler
        self.issueAlertScheduler = issueAlertScheduler
        self.widgetRefresher = widgetRefresher
        self.now = now
        self.installationContext = installationContext
        self.remoteDataChangeReconciler = remoteDataChangeReconciler
    }

    /// Assemble services whose attributor is derived from the store's **tracked
    /// regions** (the synced set the user chose, or the defaults) and stays
    /// live: the returned `RegionAttribution` rebuilds on `store.changes()` when
    /// that set changes — a local edit or a remote CloudKit import.
    ///
    /// The app bootstrap awaits this factory so its readers use the stored tracked regions.
    /// App Intents share the assembled services. Tests and previews can supply fixed geometry
    /// through the synchronous `forTesting` factory.
    public static func make(
        store: any WhereStore,
        cloudSync: CloudSyncStatus?,
        locationSource: any LocationSource,
        preferences: WherePreferences,
        installationContext: InstallationRecordingContext,
        aggregator: DayAggregator,
        reminderScheduler: any LoggingReminderScheduling,
        summaryScheduler: any DailySummaryScheduling,
        issueAlertScheduler: any DataIssueAlertScheduling,
        arrivalScheduler: any RegionArrivalNotificationScheduling,
        arrivalActivity: RegionArrivalNotificationActivity,
        widgetRefresher: any WidgetTimelineRefreshing,
        locationOutbox: any LocationOutbox,
        importRecoveryPersistence: any BackupImportRecoveryPersisting,
        updateShareAuthor: @escaping @Sendable (WhereDataGenerationID?) async throws -> Void,
        now: @escaping @Sendable () -> Date,
    ) async throws -> WhereServices {
        let tracked = try await store.trackedRegions()
        let attribution = RegionAttribution(
            store: store,
            changes: store.changes(),
            // Canonical order (not `Array(Set)`) so the attributor's first-match
            // priority is deterministic and matches the catalog order.
            initial: RegionAttributor(for: Region.inCanonicalOrder(tracked)),
            trackedIDs: Set(tracked.map(\.rawValue)),
        )
        let services = WhereServices(
            store: store,
            cloudSync: cloudSync,
            locationSource: locationSource,
            preferences: preferences,
            installationContext: installationContext,
            attributor: attribution,
            liveAttribution: attribution,
            aggregator: aggregator,
            reminderScheduler: reminderScheduler,
            summaryScheduler: summaryScheduler,
            issueAlertScheduler: issueAlertScheduler,
            arrivalScheduler: arrivalScheduler,
            arrivalActivity: arrivalActivity,
            widgetRefresher: widgetRefresher,
            locationOutbox: locationOutbox,
            importRecoveryPersistence: importRecoveryPersistence,
            updateShareAuthor: updateShareAuthor,
            now: now,
        )
        await services.regionArrivals.setTrackedRegions(tracked)
        return services
    }

    /// A fresh stream that fires whenever persisted data changes — local commits
    /// (manual edits, live GPS ingestion) and, for a CloudKit-backed store,
    /// remote imports synced from another device. `WhereSession` subscribes and
    /// re-pulls its report + data-issue scan, so the UI it mirrors can't go stale
    /// behind a write it didn't initiate. Each subscriber gets an isolated stream
    /// (see `StoreChangeBroadcaster`).
    public func dataChangeUpdates() -> AsyncStream<Void> {
        store.changes()
    }

    /// The user's tracked regions (the synced set the app attributes against),
    /// read fresh from the store. Exposed for the App Intents layer, whose "pick
    /// a region" suggestions and Spotlight index surface the tracked set (rather
    /// than every available region).
    public func trackedRegions() async throws -> Set<Region> {
        try await store.trackedRegions()
    }

    /// Ordered tracked regions and named visits across recorded history through the supplied day.
    public func regionVisitHistory(through day: CalendarDay) async throws -> RegionVisitHistory {
        try await reports.regionVisitHistory(through: day, resolvingWith: elsewhere)
    }

    /// The user's primary (tracked) regions with their picked appearance and
    /// order — the store's ``PrimaryRegion`` rows. Drives the region picker /
    /// customization UI and seeds the presentation layer's region styling.
    public func primaryRegions() async throws -> [PrimaryRegion] {
        try await store.primaryRegions()
    }

    /// Recheck setup against the store that the finished scope actually opened.
    public func onboardingRegionState() async throws -> OnboardingRegionState {
        try await store.onboardingRegionState()
    }

    /// False means setup needs to read the current history again. A skipped picker
    /// still belongs to the original history, but has no choices to reconcile.
    public func finishOnboardingRegions(
        _ regions: [PrimaryRegion],
        from original: OnboardingRegionState,
    ) async throws -> Bool {
        guard store.openingID == original.storeID else { return false }
        if regions.isEmpty {
            return try await store.dataGeneration().id == original.generationID
        }
        guard !original.hasSavedRegions else { return false }
        do {
            let result = try await store.saveInitialPrimaryRegions(
                regions,
                changedBy: recording.currentDevice.id,
                expectedDataGenerationID: original.generationID,
            )
            guard result == .saved else { return false }
        } catch RecordingPersistenceError.dataGenerationChanged {
            return false
        }
        try await reconcilePrimaryRegions()
        return true
    }

    /// Replace the user's primary (tracked) regions with `regions` — the
    /// picker/customization commit path. One `perform`, so the whole change
    /// (upserts + removals-by-omission) is a single atomic transaction that
    /// pings `changes()` once.
    public func setPrimaryRegions(_ regions: [PrimaryRegion]) async throws {
        try await store.performInCurrentGeneration {
            try await store.setPrimaryRegions(regions, changedBy: recording.currentDevice.id)
        }
        try await reconcilePrimaryRegions()
    }

    private func reconcilePrimaryRegions() async throws {
        if let liveAttribution {
            await liveAttribution.reconcile()
            await regionArrivals.setTrackedRegions(Set(liveAttribution.loadedRegions))
        } else {
            try await regionArrivals.setTrackedRegions(store.trackedRegions())
        }
    }

    /// Return the services to a clean slate for the app's "erase all data & reset" teardown:
    /// pause GPS ingestion, atomically erase user data and retire this installation's authority,
    /// then discard its pending sample backlog after the transaction commits.
    ///
    /// This is the one inherently cross-collaborator operation; keeping it here
    /// keeps teardown ordering in Core rather than the UI. A failed transaction resumes the
    /// exact old authority and backlog. Throws on persistence failure so the caller can surface
    /// it rather than silently half-erasing.
    public func reset() async throws {
        try await recording.pause()
        do {
            try await journal.eraseAllData()
        } catch {
            await recording.resumeAfterFailedReset()
            throw error
        }
        // The erase committed even if sidecar cleanup below fails. Refresh every derived
        // projection that `DayJournal` does not already own before reporting that partial result.
        await resolution.invalidate()
        await summary.reconcile()
        do {
            try await recording.finishReset()
        } catch {
            throw ResetCleanupError(underlying: error)
        }
    }

    /// Synced data committed as erased, but the local raw-location sidecar could not be removed.
    /// The installation context is deliberately retained so retrying reset can finish safely.
    public struct ResetCleanupError: LocalizedError, @unchecked Sendable {
        public let underlying: any Error

        public init(underlying: any Error) {
            self.underlying = underlying
        }

        public var errorDescription: String? {
            String(localized: .dataResetErrorCommittedCleanup)
        }
    }
}
