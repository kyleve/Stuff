import Foundation
import PeriscopeCore
import RegionKit

/// Owns live GPS ingestion: the location-monitoring lifecycle, the
/// single-consumer sample stream, the retry queue (mirrored to a durable
/// `LocationOutbox` so it survives transient persistence failures *and* app
/// relaunches), and authorization. Persisted samples are reported back through
/// an injected post-persist hook, so this actor stays unaware of reminders and
/// widgets — the assembler wires those in.
public actor LocationIngestor: WhereShutdownable {
    /// What a persist batch changed, handed to the post-persist hook so the
    /// assembler can reconcile reminders + republish widgets appropriately.
    struct IngestOutcome {
        /// Day keys whose presence may have changed.
        let changedDays: Set<Date>
        /// The single live GPS sample just ingested, when this batch came from
        /// the live stream — enables the widget's cheap same-day/region skip.
        /// `nil` for a resume/drain-only batch, which reconciles fully.
        let liveSample: LocationSample?
        /// Whether the widget must do a full rebuild rather than the cheap
        /// single-sample change-detection. Set when draining re-persisted
        /// samples for *other* days alongside the live one.
        let needsFullWidgetRebuild: Bool
    }

    /// Invoked after each committed persist so the assembler can reconcile the
    /// badge/reminders and republish the widget snapshot.
    typealias PostPersistHook = @Sendable (IngestOutcome) async -> Void

    private let store: any WhereStore
    private let locationSource: any LocationSource
    private let recordingDeviceID: RecordingDeviceID
    private let calendar: Calendar
    private let onPersisted: PostPersistHook
    private let welcome: WelcomeTracking?
    private var visitFix: Task<Void, Never>?
    /// Durable mirror of `retryQueue`, so a backlog survives the process dying
    /// mid-outage. Loaded once on the first `start()` and rewritten whenever the
    /// queue changes; cleared only by `discardRetryBacklog()` (directly or via
    /// `quiesce()`).
    private let outbox: any LocationOutbox

    private var ingestTask: Task<Void, Never>?

    /// The in-flight one-shot capture spawned by `captureTodayIfNeeded(now:)`,
    /// if any. Tracked so overlapping foreground / launch triggers coalesce onto
    /// a single fix (single-flight) and so teardown can cancel it. Cleared when
    /// the work completes. This spans the (slow, up to ~10s) fix acquisition, so
    /// `pause()` cancels it but does *not* await it — see `capturePersistTask`.
    private var captureTask: Task<Void, Never>?

    /// The capture's *persist* step, once a fix is in hand — separate from
    /// `captureTask` (which also covers the slow fix) so `pause()` can await a
    /// commit already in progress without stalling on a slow GPS fix. A single
    /// writer (capture is single-flight via `captureTask`), so it never clobbers
    /// the stream loop's `inFlightIngest` the way a shared slot would.
    private var capturePersistTask: Task<Void, Never>?

    /// The persist the stream loop is currently awaiting, if any. Tracked so
    /// `pause()` can wait for an in-flight write to commit before a teardown
    /// wipes the store — gating alone can't, since a persist that already
    /// started has an actor hop across `store.perform`.
    private var inFlightIngest: Task<Void, Never>?

    /// Whether the underlying location monitoring is currently active. Tracked
    /// separately from `ingestTask` because the ingestion task outlives a
    /// `stop()` pause (see `start()` for why).
    private var isMonitoring = false
    private var isRetired = false

    /// Whether the resolved device policy currently authorizes automatic samples. Closed before
    /// registration, while policy is Off/unavailable, and during teardown. This is independent
    /// of background monitoring: an enabled When-In-Use device may take a foreground fix while
    /// monitoring remains paused.
    /// The automatic-sample gate. An open authority always carries both the logical generation
    /// that may receive writes and the consent cutoff for buffered Core Location callbacks.
    private enum RecordingAuthority {
        case closed
        case open(dataGenerationID: WhereDataGenerationID, effectiveAt: Date)
    }

    private var recordingAuthority = RecordingAuthority.closed

    /// Samples whose persist call failed (e.g. transient SwiftData / CloudKit
    /// error). Drained before each new GPS save and on the next `start()` so a
    /// brief I/O outage doesn't silently drop measurements. Mirrored to `outbox`
    /// on every change so the backlog also survives a relaunch.
    private var retryQueue: [LocationOutboxEntry] = []

    #if DEBUG
        /// Test-only acknowledgement that the stream loop finished processing
        /// an emitted sample. This lets rejection tests wait for consumption
        /// itself rather than assume a scheduler delay was long enough.
        private var testingConsumedSampleIDs: Set<UUID> = []
    #endif

    /// Whether the durable backlog has been merged into `retryQueue` yet. Loaded
    /// exactly once (first `start()`); afterwards `retryQueue` is authoritative
    /// and a reload could lose items the outbox failed to persist.
    private var didLoadDurableBacklog = false
    /// A failed rewrite must be retried even if every rejected entry has left the in-memory queue.
    private var needsOutboxRewrite = false

    /// Hard cap on the retry queue. Once reached, the oldest pending sample is
    /// dropped to make room for the newest. Production uses ~12 hours of
    /// significant-change/Visits ingestion; tests inject a smaller cap.
    private let retryQueueCapacity: Int

    private static let logger = WhereLog.location(LocationIngestorLog.self)

    init(
        store: any WhereStore,
        locationSource: any LocationSource,
        recordingDeviceID: RecordingDeviceID,
        calendar: Calendar,
        outbox: any LocationOutbox,
        retryQueueCapacity: Int = 1000,
        welcome: WelcomeTracking?,
        onPersisted: @escaping PostPersistHook,
    ) {
        precondition(retryQueueCapacity > 0, "retryQueueCapacity must be positive")
        self.store = store
        self.locationSource = locationSource
        self.recordingDeviceID = recordingDeviceID
        self.calendar = calendar
        self.outbox = outbox
        self.retryQueueCapacity = retryQueueCapacity
        self.onPersisted = onPersisted
        self.welcome = welcome
    }

    deinit {
        visitFix?.cancel()
        ingestTask?.cancel()
        captureTask?.cancel()
        capturePersistTask?.cancel()
    }

    /// Begin (or resume) GPS ingestion. Idempotent: a second call while
    /// monitoring is already active is a no-op, so the lifecycle is safe to
    /// drive from multiple call sites (e.g. scene activation + a manual toggle).
    ///
    /// The task that drains `locationSource.sampleStream` is created once and
    /// then kept alive for the actor's lifetime; `stop()` only pauses the
    /// underlying monitoring. Cancelling that task would terminate the
    /// single-consumer `AsyncStream`, so a later `start()` would iterate an
    /// already-finished stream and silently drop every subsequent sample.
    public func start(effectiveAt: Date, dataGenerationID: WhereDataGenerationID) async throws {
        try await authorizeRecording(effectiveAt: effectiveAt, dataGenerationID: dataGenerationID)
        guard !isRetired else { throw CancellationError() }
        guard !isMonitoring else { return }
        isMonitoring = true
        await locationSource.start()
        guard !isRetired else {
            await locationSource.stop()
            throw CancellationError()
        }
        guard isMonitoring else { return }
        Self.logger.monitoringStarted()
        installIngestTaskIfNeeded()
    }

    /// Authorize automatic foreground samples without requiring background monitoring. Used
    /// when policy is On but authorization is only When-In-Use. Re-enabling also restores and
    /// drains the durable backlog before accepting a new foreground fix.
    public func authorizeRecording(
        effectiveAt: Date,
        dataGenerationID: WhereDataGenerationID,
    ) async throws {
        guard !isRetired else { throw CancellationError() }
        let currentGenerationID: WhereDataGenerationID
        do {
            currentGenerationID = try await store
                .readSnapshot { try await (store.dataGeneration()).id }
        } catch {
            await closeRecordingAuthority()
            throw error
        }
        guard !isRetired else { throw CancellationError() }
        guard currentGenerationID == dataGenerationID else {
            await closeRecordingAuthority()
            throw RecordingPersistenceError.dataGenerationChanged
        }
        if case let .open(currentDataGenerationID, currentCutoff) = recordingAuthority,
           currentDataGenerationID == dataGenerationID, currentCutoff == effectiveAt
        {
            return
        }

        // Changing authority is fail-closed. In particular, if a remote reset
        // crosses backlog restoration/draining, the previous generation must not
        // remain authorized while the replacement attempt fails.
        await closeRecordingAuthority()
        try await prepareRetryBacklog()
        let retained = retryQueue.filter {
            $0.dataGenerationID == dataGenerationID && $0.hasReplayableOrigin
        }
        if retained.count != retryQueue.count {
            retryQueue = retained
            try await persistRetryQueue()
        }
        // Flush anything that failed to persist before this session started,
        // before we (re)attach the stream consumer.
        let drainedDays = try await drainRetryQueue(expectedDataGenerationID: dataGenerationID)
        let confirmedGenerationID = try await store
            .readSnapshot { try await (store.dataGeneration()).id }
        guard confirmedGenerationID == dataGenerationID else {
            throw RecordingPersistenceError.dataGenerationChanged
        }
        guard !isRetired else { throw CancellationError() }
        recordingAuthority = .open(dataGenerationID: dataGenerationID, effectiveAt: effectiveAt)
        await welcome?.arrivals.activate(generation: dataGenerationID)
        await Self.logger.measure(.postPersist, budget: .seconds(2)) {
            await onPersisted(IngestOutcome(
                changedDays: drainedDays,
                liveSample: nil,
                needsFullWidgetRebuild: !drainedDays.isEmpty,
            ))
        }
    }

    /// Load the durable retry sidecar without opening sample authority or draining it. Recording
    /// reconciliation calls this before persisting an acknowledgement, so an unreadable raw-
    /// location file leaves the device honestly pending and Off instead of claiming Recording.
    func prepareRetryBacklog() async throws {
        guard !didLoadDurableBacklog else { return }
        let restored = try await outbox.load()
        if !restored.isEmpty {
            Self.logger.restoredBacklog(count: .shared(.count, restored.count))
        }
        retryQueue = restored + retryQueue
        didLoadDurableBacklog = true
    }

    private func installIngestTaskIfNeeded() {
        guard !isRetired, ingestTask == nil else { return }
        let stream = locationSource.sampleStream
        ingestTask = Task { [weak self] in
            for await observation in stream {
                if Task.isCancelled {
                    break
                }
                guard let self else { break }
                await ingest(observation)
                #if DEBUG
                    await recordTestingConsumption(of: observation.sample.id)
                #endif
            }
        }
    }

    /// Revoke policy authority before acknowledging Off/unavailable. Late stream events and
    /// one-shot fixes are rejected, fix acquisition is cancelled, and any persist that already
    /// crossed the gate is awaited. The retry backlog is retained for a later re-enable;
    /// transactional destructive flows call ``pause()`` and discard only after commit.
    public func revokeRecordingAuthorization() async {
        // Consume the source even for an installation whose first policy is Off. Otherwise the
        // source's buffered callbacks can sit unobserved until a later On and cross the gate then.
        installIngestTaskIfNeeded()
        await closeRecordingAuthority()
        await capturePersistTask?.value
        await inFlightIngest?.value
    }

    /// Close the in-memory authority gate immediately. Unlike
    /// ``revokeRecordingAuthorization()``, this does not await in-flight
    /// persistence tasks and is therefore safe to call from one of those tasks
    /// when its expected generation has just lost.
    private func closeRecordingAuthority() async {
        await closeRecordingAuthorityUnconditionally()
    }

    private func closeRecordingAuthority(
        ifAuthorizedFor dataGenerationID: WhereDataGenerationID,
    ) async {
        guard case let .open(currentDataGenerationID, _) = recordingAuthority,
              currentDataGenerationID == dataGenerationID
        else { return }
        await closeRecordingAuthorityUnconditionally()
    }

    private func closeRecordingAuthorityUnconditionally() async {
        recordingAuthority = .closed
        let confirmation = visitFix
        visitFix = nil
        confirmation?.cancel()
        await welcome?.arrivals.suspend()
        await confirmation?.value
        if isMonitoring {
            isMonitoring = false
            await locationSource.stop()
            Self.logger.monitoringStopped()
        }
        captureTask?.cancel()
    }

    /// Reversibly pause ingestion while another operation temporarily owns the
    /// store. This closes the recording-authority gate, stops monitoring,
    /// cancels one-shot acquisition, and waits for persistence work that already
    /// crossed the gate. Both the in-memory retry queue and its durable outbox
    /// remain intact so a merge or rolled-back import can resume without losing
    /// samples captured during an earlier persistence outage.
    public func pause() async {
        await revokeRecordingAuthorization()
    }

    /// Permanently closes this scope before its controller joins work already in flight.
    func retire() async {
        isRetired = true
        await pause()
    }

    /// Scope retirement retains the durable outbox but joins every owned stream/capture task.
    public func shutdown() async {
        await retire()
        let ingestion = ingestTask
        let capture = captureTask
        ingestion?.cancel()
        capture?.cancel()
        await ingestion?.value
        await capture?.value
        ingestTask = nil
        captureTask = nil
    }

    /// Pause GPS ingestion by stopping the underlying location monitoring.
    /// Idempotent and safe to call from teardown paths that may run before any
    /// `start()`. The ingestion task is intentionally left running (see
    /// `start()`); it idles until monitoring resumes, and is torn down on
    /// `deinit`.
    public func stop() async {
        guard isMonitoring else { return }
        isMonitoring = false
        await locationSource.stop()
        Self.logger.monitoringStopped()
    }

    /// Permanently discard samples awaiting persistence. The durable outbox is
    /// cleared before the in-memory queue: if durable deletion fails, the live
    /// process retains responsibility for retrying every sample.
    ///
    /// Call ``pause()`` first when the discard is part of a teardown, so no new
    /// sample can enter the queue while the durable clear is suspended.
    public func discardRetryBacklog() async throws {
        try await outbox.clear()
        needsOutboxRewrite = false
        retryQueue.removeAll()
    }

    /// Stop ingestion and guarantee nothing else writes until the next
    /// `start()`, then destructively discard both copies of the retry backlog.
    /// This primitive is for callers whose destructive operation cannot roll back. Reset and
    /// backup replacement instead compose ``pause()`` with a post-commit discard.
    ///
    /// Unlike ``pause()`` (a reversible pause that keeps the backlog),
    /// `quiesce()` clears it — the store is about to be erased, so those samples
    /// must not come back.
    public func quiesce() async throws {
        await pause()
        try await discardRetryBacklog()
        Self.logger.quiesced()
    }

    /// Whether GPS monitoring is currently active. Exposed so the view-model can
    /// reconcile its tracking flag with reality after launch.
    public var isActive: Bool {
        isMonitoring
    }

    /// An advisory check-in can keep the exact same recording session. A newly launched
    /// background recorder also leaves its buffered system wake for the first authorized start.
    func canKeepRecordingSession(
        generation: WhereDataGenerationID,
        effectiveAt: Date,
        monitorsInBackground: Bool,
        isInitialRegistration: Bool,
    ) -> Bool {
        guard !isRetired else { return false }
        switch recordingAuthority {
            case let .open(currentGeneration, currentCutoff):
                return currentGeneration == generation && currentCutoff == effectiveAt
                    && isMonitoring == monitorsInBackground
            case .closed:
                return isInitialRegistration && monitorsInBackground && !isMonitoring &&
                    ingestTask ==
                    nil
        }
    }

    /// Whether the current device policy authorizes automatic location samples.
    public var isRecordingAuthorized: Bool {
        if case .open = recordingAuthority {
            true
        } else {
            false
        }
    }

    /// Number of samples currently waiting to be re-persisted. Exposed for
    /// tests; production callers should treat this as opaque.
    public var retryQueueDepth: Int {
        retryQueue.count
    }

    public func requestPermission() async throws {
        try await locationSource.requestPermission()
    }

    /// Bounded one-shot GPS fix for "where is the device right now". Routed
    /// through the ingestor so presentation never touches `LocationSource`.
    public func currentLocation() async -> CurrentLocationResult {
        await locationSource.requestCurrentLocation()
    }

    /// Fill in *today* with a best-effort one-shot GPS fix when the day has no
    /// GPS sample yet, so opening the app on a fresh day doesn't leave the
    /// calendar blank until passive monitoring (Visits / significant-change)
    /// next fires. Non-blocking: the fix (which can take up to ~10s) runs on an
    /// internal task so launch / foreground callers aren't held up — the
    /// persisted sample refreshes readers via the store's change signal.
    ///
    /// Single-flight: a call while a capture is already in flight is a no-op.
    /// Only a GPS sample from this installation suppresses the fix. The recording-authority gate
    /// is checked before acquisition and again before persistence, so a synced Off
    /// policy can revoke a fix already in flight.
    public func captureTodayIfNeeded(now: Date) {
        guard case .open = recordingAuthority, captureTask == nil else { return }
        captureTask = Task { [weak self] in
            await self?.performTodayCapture(now: now)
            await self?.clearCaptureTask()
        }
    }

    private func clearCaptureTask() {
        captureTask = nil
    }

    /// The body of `captureTodayIfNeeded(now:)`, run on `captureTask`.
    private func performTodayCapture(now: Date) async {
        let startOfDay = calendar.startOfDay(for: now)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            Self.logger.todayIntervalUnavailable()
            return
        }
        let interval = DateInterval(start: startOfDay, end: endOfDay)
        do {
            let existing = try await LocationHistoryReader(store: store).samples(in: interval)
            if existing.contains(where: {
                $0.source.isGPS && $0.recordingDeviceID == recordingDeviceID
            }) {
                return
            }
        } catch {
            // Fail closed: if today's samples can't be read we skip rather than
            // risk logging a duplicate fix. Surfaced, not silently swallowed.
            Self.logger.foregroundCaptureReadFailed(
                error: .restricted(.errorDetails, error),
            )
            return
        }
        let fix = await Self.logger.measure(.acquireFix, budget: .seconds(10)) {
            await locationSource.requestCurrentLocation()
        }
        guard case let .success(sample) = fix else { return }
        // The ~10s fix may have straddled a `pause()`; re-check the gate before
        // persisting, mirroring `ingest(_:)`. The guard and the `capturePersistTask`
        // assignment to the capture task is synchronous (no `await` between), so a concurrent
        // `pause()` either sees `acceptsSamples == false` here (we skip) or sees
        // the handle already set (it awaits us) — never neither.
        guard !Task.isCancelled, accepts(sample) else { return }
        Self.logger.capturedForegroundFix()
        // Persist via `processIngestedSample` on the capture's own handle rather
        // than `ingest(_:)`, so it never shares the stream loop's single
        // `inFlightIngest` slot. `pause()` awaits this handle independently.
        let work = Task { [weak self] in
            guard let self else { return }
            await processIngestedSample(sample)
        }
        capturePersistTask = work
        await work.value
        capturePersistTask = nil
    }

    struct WelcomeLookup: Sendable {
        let resolution: CurrentRegionResolution
        let sample: LocationSample?
    }

    /// Verifies a pending card against a fresh foreground fix. The passive callback may
    /// carry the same observation; RegionArrivals deduplicates it by observation identity.
    func resolveWelcome(now: Date) async -> WelcomeLookup {
        guard case let .open(generation, _) = recordingAuthority, let welcome,
              await welcome.arrivals.isEnabled
        else { return WelcomeLookup(resolution: .unavailable(.recordingInactive), sample: nil) }
        let revision = await welcome.arrivals.revision
        let result = await currentLocation()
        guard !Task.isCancelled else {
            return WelcomeLookup(resolution: .unavailable(.location(.cancellation)), sample: nil)
        }
        switch result {
            case let .unavailable(reason):
                return WelcomeLookup(resolution: .unavailable(.location(reason)), sample: nil)
            case let .success(sample):
                guard sample.source.isGPS,
                      let captured = try? sample.recorded(by: recordingDeviceID)
                else { return WelcomeLookup(resolution: .unavailable(.invalidFix), sample: sample) }
                let resolution = await observeWelcome(
                    captured,
                    now: now,
                    generation: generation,
                    revision: revision,
                )
                return WelcomeLookup(resolution: resolution, sample: captured)
        }
    }

    private func observeWelcome(
        _ sample: LocationSample,
        visit: RegionVisitPhase? = nil,
        isCommittedObservation: Bool = false,
        now: Date,
        generation: WhereDataGenerationID,
        revision: UInt64,
    ) async -> CurrentRegionResolution {
        guard case let .open(current, cutoff) = recordingAuthority, current == generation,
              sample.timestamp >= cutoff,
              let welcome else { return .unavailable(.recordingInactive) }
        let identification = await CurrentRegionResolver.identify(
            sample,
            now: isCommittedObservation ? sample.timestamp : now,
            tracked: welcome.tracked,
            elsewhere: welcome.elsewhere,
        )
        guard !Task.isCancelled else { return .unavailable(.location(.cancellation)) }
        guard case let .open(active, _) = recordingAuthority, active == generation else {
            return .unavailable(.recordingInactive)
        }
        let region: Region? = switch identification.resolution {
            case let .resolved(region): region
            case .unavailable: nil
        }
        let needsFix = await welcome.arrivals.observe(
            sample: sample,
            region: region,
            isTracked: identification.isTracked,
            visit: visit,
            generation: generation,
            now: now,
            expectedRevision: revision,
            isCommittedObservation: isCommittedObservation,
        )
        guard await welcome.arrivals.revision == revision, !Task.isCancelled,
              case let .open(activeGeneration, effectiveAt) = recordingAuthority,
              activeGeneration == generation, sample.timestamp >= effectiveAt
        else { return .unavailable(.location(.cancellation)) }
        if needsFix {
            // Core Location puts requestLocation's reply in the same live stream. Only the
            // committed reply may confirm a background stop. Keep a joinable acquisition
            // chain so a superseded visit cannot outlive authority retirement.
            let previous = visitFix
            previous?.cancel()
            visitFix = Task { [weak self] in
                await previous?.value
                guard let self, !Task.isCancelled else { return }
                _ = await currentLocation()
            }
        }
        return identification.resolution
    }

    /// The current location authorization status.
    public func authorizationStatus() async -> LocationAuthorizationStatus {
        await locationSource.currentAuthorization()
    }

    /// Live stream of authorization-status changes (system prompt results and
    /// Settings-app changes). Subscribe once and iterate.
    public func authorizationUpdates() -> AsyncStream<LocationAuthorizationStatus> {
        locationSource.authorizationUpdates
    }

    /// Gate and track a single streamed sample. A sample that arrives after a
    /// `pause()` (and before the next `start()`) is dropped rather than
    /// persisted, so a teardown that wipes the store can't be clobbered by a
    /// late GPS write. The persist is tracked in `inFlightIngest` so `pause()`
    /// can await it.
    private func ingest(_ observation: LiveLocationObservation) async {
        let sample = observation.sample
        guard accepts(sample) else { return }
        let work = Task { [weak self] in
            guard let self else { return }
            await processIngestedSample(sample, visit: observation.visit)
        }
        inFlightIngest = work
        await work.value
        inFlightIngest = nil
    }

    private func accepts(_ sample: LocationSample) -> Bool {
        guard case let .open(_, effectiveAt) = recordingAuthority else { return false }
        return sample.horizontalAccuracy >= 0 && sample.timestamp >= effectiveAt
    }

    /// Persist one GPS-sourced sample, falling back to the retry queue on
    /// failure. Drains any backlog first so a single transient outage doesn't
    /// permanently reorder samples on disk.
    private func processIngestedSample(
        _ sample: LocationSample,
        visit: RegionVisitPhase? = nil,
    ) async {
        guard case let .open(dataGenerationID, _) = recordingAuthority else { return }
        let captured: LocationSample
        do {
            captured = try sample.recorded(by: recordingDeviceID)
        } catch {
            Self.logger.persistFailed(
                sampleID: .restricted(.identifier, String(describing: sample.id)),
                error: .restricted(.errorDetails, error),
            )
            return
        }
        var drainedDays: Set<Date> = []
        var liveSample: LocationSample?
        do {
            drainedDays = try await drainRetryQueue(expectedDataGenerationID: dataGenerationID)
            try await store.perform(expectedDataGenerationID: dataGenerationID) {
                try await store.add(sample: captured)
            }
            liveSample = captured
        } catch let error as LocationSampleOriginError {
            Self.logger.persistFailed(
                sampleID: .restricted(.identifier, String(describing: sample.id)),
                error: .restricted(.errorDetails, error),
            )
        } catch RecordingPersistenceError.dataGenerationChanged {
            // A reset/Replace revoked the authority this sample was admitted
            // under. Stop immediately and never put the known-stale sample into
            // the durable retry sidecar; reconciliation will reopen recording
            // only after resolving policy in the winning generation.
            await closeRecordingAuthority(ifAuthorizedFor: dataGenerationID)
            return
        } catch {
            // Persistence failures (SwiftData save, CloudKit, etc.) are surfaced
            // via typed `WhereLog` events rather than silently dropped. The stream keeps
            // running so a transient error doesn't stop tracking, and the sample
            // is queued for retry on the next save attempt.
            Self.logger.persistFailed(
                sampleID: .restricted(.identifier, String(describing: sample.id)),
                error: .restricted(.errorDetails, error),
            )
            enqueueForRetry(LocationOutboxEntry(
                sample: captured,
                dataGenerationID: dataGenerationID,
            ))
            do {
                try await persistRetryQueue()
            } catch {
                Self.logger.retryBacklogPersistenceFailed(
                    error: .restricted(.errorDetails, error),
                )
                // Continuing to accept locations would make the in-memory queue the only copy;
                // fail closed until reconciliation can reopen recording with durable storage.
                await closeRecordingAuthority(ifAuthorizedFor: dataGenerationID)
            }
        }

        guard liveSample != nil || !drainedDays.isEmpty else { return }
        var changedDays = drainedDays
        if let liveSample {
            changedDays.insert(calendar.startOfDay(for: liveSample.timestamp))
            if let welcome, await welcome.arrivals.isEnabled, accepts(liveSample) {
                let revision = await welcome.arrivals.revision
                _ = await observeWelcome(
                    liveSample,
                    visit: visit,
                    isCommittedObservation: true,
                    now: welcome.now(),
                    generation: dataGenerationID,
                    revision: revision,
                )
            }
        }
        let outcome = IngestOutcome(
            changedDays: changedDays,
            liveSample: liveSample,
            needsFullWidgetRebuild: !drainedDays.isEmpty,
        )
        await Self.logger.measure(.postPersist, budget: .seconds(2)) {
            await onPersisted(outcome)
        }
    }

    private func persistRetryQueue() async throws {
        do {
            try await outbox.save(retryQueue)
            needsOutboxRewrite = false
        } catch {
            needsOutboxRewrite = true
            throw error
        }
    }

    private func enqueueForRetry(_ entry: LocationOutboxEntry) {
        if retryQueue.count >= retryQueueCapacity {
            Self.logger.retryQueueAtCapacity(capacity: .shared(.count, retryQueueCapacity))
            retryQueue.removeFirst()
        }
        retryQueue.append(entry)
    }

    /// Try to flush every queued sample exactly once. Anything that still fails
    /// is re-queued at the tail; the next call gets the chance to retry it. The
    /// durable backlog is rewritten to match the post-drain queue.
    private func drainRetryQueue(
        expectedDataGenerationID: WhereDataGenerationID,
    ) async throws -> Set<Date> {
        // Spanned below the guard, so the common case — nothing queued, which is
        // every drain on a healthy device — records nothing at all.
        guard !retryQueue.isEmpty else {
            if needsOutboxRewrite {
                try await persistRetryQueue()
            }
            return []
        }
        let pending = retryQueue
        retryQueue.removeAll(keepingCapacity: true)
        var persistedDays: Set<Date> = []
        var persistedSampleCount = 0
        var generationChanged = false
        await Self.logger.measure(.drainBacklog, budget: .seconds(5)) {
            for (index, entry) in pending.enumerated() {
                guard entry.dataGenerationID == expectedDataGenerationID else { continue }
                let sample = entry.sample
                do {
                    try await store.perform(expectedDataGenerationID: entry.dataGenerationID) {
                        try await store.add(sample: sample)
                    }
                    persistedSampleCount += 1
                    persistedDays.insert(calendar.startOfDay(for: sample.timestamp))
                } catch RecordingPersistenceError.dataGenerationChanged {
                    enqueueForRetry(entry)
                    for remaining in pending.dropFirst(index + 1)
                        where remaining.dataGenerationID == expectedDataGenerationID
                    {
                        enqueueForRetry(remaining)
                    }
                    generationChanged = true
                    break
                } catch let error as LocationSampleOriginError {
                    Self.logger.persistFailed(
                        sampleID: .restricted(.identifier, String(describing: sample.id)),
                        error: .restricted(.errorDetails, error),
                    )
                } catch {
                    Self.logger.retryStillFailing(
                        sampleID: .restricted(.identifier, String(describing: sample.id)),
                        error: .restricted(.errorDetails, error),
                    )
                    enqueueForRetry(entry)
                }
            }
        }
        if !persistedDays.isEmpty {
            Self.logger.drainedBacklog(
                sampleCount: .shared(.count, persistedSampleCount),
                dayCount: .shared(.count, persistedDays.count),
            )
        }
        try await persistRetryQueue()
        if generationChanged {
            throw RecordingPersistenceError.dataGenerationChanged
        }
        return persistedDays
    }
}

#if DEBUG
    extension LocationIngestor {
        /// Test convenience for fixtures whose samples predate no meaningful policy cutoff.
        @_spi(Testing) public func start() async throws {
            let dataGenerationID = try await (store.dataGeneration()).id
            try await start(effectiveAt: .distantPast, dataGenerationID: dataGenerationID)
        }

        /// Test convenience matching ``start()`` without activating background monitoring.
        @_spi(Testing) public func authorizeRecording() async throws {
            let dataGenerationID = try await (store.dataGeneration()).id
            try await authorizeRecording(
                effectiveAt: .distantPast,
                dataGenerationID: dataGenerationID,
            )
        }

        /// Enqueue a sample for retry without persisting. Tests use this to assert
        /// FIFO eviction at `retryQueueCapacity` without simulating hundreds of
        /// persistence failures.
        @_spi(Testing) public func testingEnqueueForRetry(
            _ sample: LocationSample,
            dataGenerationID: WhereDataGenerationID,
        ) {
            enqueueForRetry(LocationOutboxEntry(sample: sample, dataGenerationID: dataGenerationID))
        }

        /// Sample IDs currently in the retry queue, in FIFO order.
        @_spi(Testing) public func testingRetryQueueSampleIDs() -> [UUID] {
            retryQueue.map(\.sample.id)
        }

        /// Whether the automatic-sample authority gate is currently open.
        @_spi(Testing) public var testingIsAcceptingSamples: Bool {
            if case .open = recordingAuthority {
                true
            } else {
                false
            }
        }

        @_spi(Testing) public func testingHasConsumedSample(id: UUID) -> Bool {
            testingConsumedSampleIDs.contains(id)
        }

        private func recordTestingConsumption(of id: UUID) {
            testingConsumedSampleIDs.insert(id)
        }
    }
#endif
