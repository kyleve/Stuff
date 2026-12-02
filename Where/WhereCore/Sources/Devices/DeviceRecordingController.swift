import Foundation

/// Owns this installation's local automatic-recording choice, synced device presence, and
/// physical GPS reconciliation.
///
/// Recording consent never enters CloudKit: the controller receives it from the backup-excluded
/// installation sidecar. Synced check-ins are advisory status, while an append-only removal
/// tombstone permanently retires an identity. Every removal read is generation-pinned and failures
/// stop recording rather than trusting stale state.
public actor DeviceRecordingController: WhereShutdownable {
    private let store: any WhereStore
    private let ingestor: LocationIngestor
    public nonisolated let currentDevice: CurrentRecordingDevice
    private let registeredAt: Date
    private let initialNickname: String?
    private let updateShareAuthor: @Sendable (WhereDataGenerationID?) async throws -> Void
    private let now: @Sendable () -> Date
    private let onPolicyChanged: @Sendable () async -> Void
    private let configurationBroadcaster = RecordingConfigurationBroadcaster()
    private let policyResolver: RecordingDevicePolicyResolver

    private enum AutomaticRecordingChoice: Equatable {
        case off
        case on(enabledAt: Date)

        var isEnabled: Bool {
            if case .on = self {
                true
            } else {
                false
            }
        }
    }

    private var automaticRecordingChoice: AutomaticRecordingChoice
    private var preparedGenerationID: WhereDataGenerationID?

    /// Actor reentrancy permits another command to enter at an `await`; this gate serializes the
    /// full store/physical transition rather than only its synchronous fragments.
    private var isExclusive = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var acceptsOperations = true
    private var isRetired = false
    private var recordingLifecycleStarted = false
    private var shouldResumeAfterPause = false
    private var isRewritePaused = false
    private var observationTask: Task<Void, Never>?
    private var needsReconciliation = false
    private var pendingOffCleanup = false
    private var nextRuntimeSequence: UInt64 = 0
    private var latestRuntimeUpdate: RecordingDeviceRuntimeUpdate?

    private static let checkInInterval: TimeInterval = 15 * 60
    private static let logger = WhereLog.root(DeviceRecordingControllerLog.self)

    init(
        store: any WhereStore,
        ingestor: LocationIngestor,
        installationContext: InstallationRecordingContext,
        updateShareAuthor: @escaping @Sendable (WhereDataGenerationID?) async throws
            -> Void = { _ in
            },
        now: @escaping @Sendable () -> Date,
        onPolicyChanged: @escaping @Sendable () async -> Void,
    ) {
        guard let automaticRecordingEnabled = installationContext.automaticRecordingEnabled else {
            preconditionFailure("Recording services require a confirmed installation context.")
        }
        self.store = store
        self.ingestor = ingestor
        currentDevice = installationContext.currentDevice
        policyResolver = RecordingDevicePolicyResolver(
            store: store,
            currentDeviceID: installationContext.currentDevice.id,
        )
        registeredAt = installationContext.registeredAt
        initialNickname = installationContext.initialNickname
        self.updateShareAuthor = updateShareAuthor
        if automaticRecordingEnabled {
            guard let enabledAt = installationContext.recordingEnabledAt else {
                preconditionFailure("An enabled installation context must carry its consent date.")
            }
            automaticRecordingChoice = .on(enabledAt: enabledAt)
        } else {
            automaticRecordingChoice = .off
        }
        self.now = now
        self.onPolicyChanged = onPolicyChanged
    }

    deinit {
        observationTask?.cancel()
        configurationBroadcaster.finishAll()
    }

    public nonisolated func runtimeUpdates() -> AsyncStream<RecordingDeviceRuntimeUpdate> {
        configurationBroadcaster.subscribe()
    }

    public func currentRuntimeUpdate() -> RecordingDeviceRuntimeUpdate? {
        latestRuntimeUpdate
    }

    /// Observe local commits and CloudKit imports for removal, status, and heartbeat changes.
    public func startMonitoringChanges() {
        guard !isRetired else { return }
        recordingLifecycleStarted = true
        guard observationTask == nil else { return }
        let updates = store.changes()
        observationTask = Task { [weak self] in
            for await _ in updates {
                guard let self else { break }
                await applyObservedChange()
            }
        }
    }

    @discardableResult
    public func register(
        authorization: LocationAuthorizationStatus,
    ) async throws -> RecordingDeviceConfiguration {
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        recordingLifecycleStarted = true
        return try await registerAndReconcileLocked(authorization: authorization)
    }

    @discardableResult
    public func registerForOnboarding(
        desiredEnabled: Bool?,
        authorization: LocationAuthorizationStatus,
    ) async throws -> RecordingDeviceConfiguration {
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        recordingLifecycleStarted = true
        if let desiredEnabled, desiredEnabled != automaticRecordingChoice.isEnabled {
            automaticRecordingChoice = desiredEnabled ? .on(enabledAt: now()) : .off
        }
        return try await registerAndReconcileLocked(authorization: authorization)
    }

    @discardableResult
    public func reconcile(
        authorization: LocationAuthorizationStatus,
    ) async throws -> RecordingDeviceConfiguration {
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        recordingLifecycleStarted = true
        return try await reconcileOrFailClosed(authorization: authorization)
    }

    /// Apply a choice already persisted by the installation sidecar.
    @discardableResult
    public func setAutomaticRecordingEnabled(
        _ enabled: Bool,
        authorization: LocationAuthorizationStatus,
    ) async throws -> RecordingDeviceConfiguration {
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        if automaticRecordingChoice.isEnabled != enabled {
            automaticRecordingChoice = enabled ? .on(enabledAt: now()) : .off
        }
        if !enabled || pendingOffCleanup {
            try await discardRetryBacklogForOffChoice()
        }
        return try await reconcileOrFailClosed(authorization: authorization)
    }

    public func devices() async throws -> [RecordingDeviceConfiguration] {
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        return try await configurationsLocked(includeRemoved: false)
    }

    /// Latest saved names for historical presentation, including removed devices.
    public func displayNames() async throws -> [RecordingDeviceID: String] {
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        let profiles = try await store.recordingDeviceProfiles()
        return Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0.displayName) })
    }

    /// Update the profile nickname. An empty name restores the model fallback.
    public func rename(
        _ deviceID: RecordingDeviceID,
        to nickname: String,
    ) async throws -> [RecordingDeviceConfiguration] {
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        let snapshot = try await storeSnapshot()
        guard let profile = snapshot.profiles.first(where: { $0.id == deviceID }) else {
            throw RecordingPersistenceError.deviceNotFound(deviceID)
        }
        let resolvedNickname = RecordingDeviceName.normalizedNickname(
            nickname,
            fallback: profile.modelName,
        )
        if profile.nickname != resolvedNickname {
            try await store.perform(expectedDataGenerationID: snapshot.generation.id) {
                try await self.store.setRecordingDeviceNickname(resolvedNickname, for: deviceID)
            }
        }
        return try await configurationsLocked(includeRemoved: false)
    }

    /// Permanently retire a remote installation identity. The target stops when it receives the
    /// tombstone; retained samples before the cutoff remain part of history.
    public func remove(
        _ deviceID: RecordingDeviceID,
    ) async throws -> [RecordingDeviceConfiguration] {
        precondition(deviceID != currentDevice.id, "The current device cannot remove itself.")
        await beginExclusive()
        defer { endExclusive() }
        try requireActive()
        let snapshot = try await storeSnapshot()
        guard snapshot.profiles.contains(where: { $0.id == deviceID }) else {
            throw RecordingPersistenceError.deviceNotFound(deviceID)
        }
        guard snapshot.removals.contains(where: { $0.deviceID == deviceID }) == false else {
            return try await configurationsLocked(includeRemoved: false)
        }
        let removal = RecordingDeviceRemoval(
            id: .init(rawValue: UUID()),
            deviceID: deviceID,
            removedAt: now(),
            removedByDeviceID: currentDevice.id,
        )
        try await store.perform(expectedDataGenerationID: snapshot.generation.id) {
            try await self.store.addRecordingDeviceRemoval(removal)
        }
        await onPolicyChanged()
        return try await configurationsLocked(includeRemoved: false)
    }

    func pause() async throws {
        await beginExclusive()
        defer { endExclusive() }
        guard !isRewritePaused else {
            throw RecordingPersistenceError.recordingRewriteInProgress
        }
        try await updateShareAuthor(nil)
        isRewritePaused = true
        shouldResumeAfterPause = shouldResumeAfterPause || recordingLifecycleStarted
        recordingLifecycleStarted = false
        acceptsOperations = false
        observationTask?.cancel()
        observationTask = nil
        await ingestor.pause()
    }

    func resumeAfterFailedReset() async {
        await beginExclusive()
        defer { endExclusive() }
        await resumeLocked()
    }

    func resumeAfterImportRollback() async {
        await beginExclusive()
        defer { endExclusive() }
        await resumeLocked()
    }

    func resumeAfterImport(discardPendingSamples: Bool) async throws {
        await beginExclusive()
        guard !isRetired else {
            endExclusive()
            throw CancellationError()
        }
        acceptsOperations = true
        let shouldResume = shouldResumeAfterPause
        if discardPendingSamples {
            do {
                try await ingestor.discardRetryBacklog()
            } catch {
                isRewritePaused = false
                acceptsOperations = false
                needsReconciliation = true
                publishRuntimeState(.unavailable)
                endExclusive()
                throw error
            }
        }
        shouldResumeAfterPause = false
        isRewritePaused = false
        guard shouldResume else {
            endExclusive()
            return
        }
        startMonitoringChanges()
        do {
            let authorization = await ingestor.authorizationStatus()
            _ = try await registerAndReconcileLocked(authorization: authorization)
        } catch RecordingPersistenceError.currentDeviceRemoved {
            endExclusive()
            return
        } catch {
            needsReconciliation = true
            await ingestor.revokeRecordingAuthorization()
            publishRuntimeState(.unavailable)
            Self.logger.importRecoveryFailed(
                error: .restricted(.errorDetails, error),
            )
        }
        endExclusive()
    }

    func finishReset() async throws {
        await beginExclusive()
        do {
            try await ingestor.discardRetryBacklog()
        } catch {
            isRewritePaused = false
            needsReconciliation = true
            publishRuntimeState(.unavailable)
            endExclusive()
            throw error
        }
        shouldResumeAfterPause = false
        isRewritePaused = false
        endExclusive()
    }

    /// Permanently close the removed scope before the app rotates its local identity.
    public func retireForRejoin() async throws {
        await beginExclusive()
        acceptsOperations = false
        recordingLifecycleStarted = false
        observationTask?.cancel()
        observationTask = nil
        await ingestor.pause()
        do {
            try await updateShareAuthor(nil)
            try await ingestor.discardRetryBacklog()
            publishRuntimeState(.removed)
            endExclusive()
        } catch {
            publishRuntimeState(.unavailable)
            endExclusive()
            throw error
        }
    }

    /// Permanently stop this scope, retaining consent and accepted outbox entries for recovery.
    public func shutdown() async {
        isRetired = true
        acceptsOperations = false
        await ingestor.retire()
        await beginExclusive()
        recordingLifecycleStarted = false
        let observation = observationTask
        observation?.cancel()
        observationTask = nil
        await ingestor.shutdown()
        endExclusive()
        await observation?.value
    }

    private func resumeLocked() async {
        guard !isRetired else { return }
        acceptsOperations = true
        isRewritePaused = false
        let shouldResume = shouldResumeAfterPause
        shouldResumeAfterPause = false
        guard shouldResume else { return }
        startMonitoringChanges()
        do {
            let authorization = await ingestor.authorizationStatus()
            _ = try await registerAndReconcileLocked(authorization: authorization)
        } catch RecordingPersistenceError.currentDeviceRemoved {
            return
        } catch {
            needsReconciliation = true
            await ingestor.revokeRecordingAuthorization()
            publishRuntimeState(.unavailable)
            Self.logger.rollbackRecoveryFailed(
                error: .restricted(.errorDetails, error),
            )
        }
    }

    private func registerAndReconcileLocked(
        authorization: LocationAuthorizationStatus,
    ) async throws -> RecordingDeviceConfiguration {
        do {
            let device = currentDevice
            let observed = try await storeSnapshot()
            let existing = observed.profiles.first { $0.id == device.id }
            let expected = registrationProfile(
                existing: existing,
                generationID: observed.generation.id,
            )
            if !observed.removals.contains(where: { $0.deviceID == device.id }),
               observed.currentDeviceResetBarrier != nil || existing != expected
            {
                try await store.perform(expectedDataGenerationID: observed.generation.id) {
                    let snapshot = try await self.policyResolver.snapshot()
                    guard !snapshot.removals.contains(where: { $0.deviceID == device.id })
                    else { return }
                    let existing = snapshot.profiles.first { $0.id == device.id }
                    if let existing, let resetAt = snapshot.currentDeviceResetBarrier {
                        try await self.store.addRecordingDeviceRemoval(.init(
                            id: .init(rawValue: UUID()),
                            deviceID: existing.id,
                            removedAt: resetAt,
                            removedByDeviceID: device.id,
                        ))
                    } else {
                        try await self.store.addRecordingDeviceProfile(self.registrationProfile(
                            existing: existing,
                            generationID: snapshot.generation.id,
                        ))
                    }
                    try Task.checkCancellation()
                }
            }
            return try await reconcileLocked(authorization: authorization)
        } catch RecordingPersistenceError.currentDeviceRemoved {
            throw RecordingPersistenceError.currentDeviceRemoved(currentDevice.id)
        } catch {
            needsReconciliation = true
            await ingestor.revokeRecordingAuthorization()
            publishRuntimeState(.unavailable)
            throw error
        }
    }

    private func reconcileOrFailClosed(
        authorization: LocationAuthorizationStatus,
    ) async throws -> RecordingDeviceConfiguration {
        do {
            return try await reconcileLocked(authorization: authorization)
        } catch RecordingPersistenceError.currentDeviceRemoved {
            throw RecordingPersistenceError.currentDeviceRemoved(currentDevice.id)
        } catch {
            needsReconciliation = true
            await ingestor.revokeRecordingAuthorization()
            publishRuntimeState(.unavailable)
            throw error
        }
    }

    private func discardRetryBacklogForOffChoice() async throws {
        await ingestor.revokeRecordingAuthorization()
        do {
            try await ingestor.discardRetryBacklog()
            pendingOffCleanup = false
        } catch {
            pendingOffCleanup = true
            needsReconciliation = true
            publishRuntimeState(.unavailable)
            throw error
        }
    }

    private func reconcileLocked(
        authorization: LocationAuthorizationStatus,
    ) async throws -> RecordingDeviceConfiguration {
        if pendingOffCleanup {
            try await discardRetryBacklogForOffChoice()
        }
        let snapshot = try await storeSnapshot()
        let removed = snapshot.removals.contains { $0.deviceID == currentDevice.id }
        if removed || snapshot.currentDeviceResetBarrier != nil {
            await ingestor.revokeRecordingAuthorization()
            try await updateShareAuthor(nil)
            try await ingestor.discardRetryBacklog()
            needsReconciliation = false
            publishRuntimeState(.removed)
            throw RecordingPersistenceError.currentDeviceRemoved(currentDevice.id)
        }
        guard let profile = snapshot.profiles.first(where: { $0.id == currentDevice.id }) else {
            throw RecordingPersistenceError.currentDeviceNotRegistered(currentDevice.id)
        }

        let generation = snapshot.generation
        let effectiveAt: Date? = if case let .on(enabledAt) = automaticRecordingChoice {
            max(enabledAt, generation.changedAt)
        } else {
            nil
        }
        let keepSession = if let effectiveAt, authorization.allowsForegroundFix {
            await ingestor.canKeepRecordingSession(
                generation: generation.id,
                effectiveAt: effectiveAt,
                monitorsInBackground: authorization.allowsBackgroundTracking,
                isInitialRegistration: preparedGenerationID == nil,
            )
        } else {
            false
        }
        if !keepSession {
            await ingestor.revokeRecordingAuthorization()
        }
        if preparedGenerationID != generation.id {
            try await ingestor.discardRetryBacklog()
            preparedGenerationID = generation.id
        }

        let status: RecordingDeviceStatus = if automaticRecordingChoice.isEnabled {
            authorization.allowsBackgroundTracking ? .recording : .permissionRequired
        } else {
            .off
        }
        if let effectiveAt {
            try await ingestor.prepareRetryBacklog()
            if authorization.allowsBackgroundTracking {
                try await ingestor.start(effectiveAt: effectiveAt, dataGenerationID: generation.id)
            } else {
                try await ingestor.authorizeRecording(
                    effectiveAt: effectiveAt,
                    dataGenerationID: generation.id,
                )
                await ingestor.stop()
            }
        } else {
            try await ingestor.discardRetryBacklog()
        }

        // Publish advisory status only after the physical transition succeeds. If the write
        // fails, the caller revokes recording again rather than advertising an uncommitted state.
        let existing = snapshot.checkIns.first { $0.deviceID == currentDevice.id }
        let checkInDate = now()
        let checkInDue = existing.map {
            checkInDate.timeIntervalSince($0.lastSeenAt) >= Self.checkInInterval
        } ?? true
        let checkIn: RecordingDeviceCheckIn
        if existing?.status != status || checkInDue {
            checkIn = try RecordingDeviceCheckIn(
                deviceID: currentDevice.id,
                revision: RecordingDevicePolicyResolver.nextRevision(
                    after: existing?.revision,
                    for: currentDevice.id,
                ),
                lastSeenAt: checkInDate,
                status: status,
            )
            try await store.perform(expectedDataGenerationID: generation.id) {
                try await self.store.setRecordingDeviceCheckIn(checkIn)
            }
        } else if let existing {
            checkIn = existing
        } else {
            preconditionFailure("A required recording check-in was not created.")
        }

        let configuration = currentConfiguration(
            profile: profile,
            checkIn: checkIn,
        )
        try await updateShareAuthor(generation.id)
        needsReconciliation = false
        publishRuntimeState(.applied(configuration))
        return configuration
    }

    private func currentConfiguration(
        profile: RecordingDeviceProfile,
        checkIn: RecordingDeviceCheckIn,
    ) -> RecordingDeviceConfiguration {
        RecordingDeviceConfiguration(
            device: RecordingDevice(
                profile: profile,
                checkIn: checkIn,
                removal: nil,
            ),
            isCurrentDevice: true,
            localAutomaticRecordingEnabled: automaticRecordingChoice.isEnabled,
        )
    }

    private func configurationsLocked(
        includeRemoved: Bool,
    ) async throws -> [RecordingDeviceConfiguration] {
        try await policyResolver.configurations(
            localAutomaticRecordingEnabled: automaticRecordingChoice.isEnabled,
            includeRemoved: includeRemoved,
        )
    }

    private func applyObservedChange() async {
        await beginExclusive()
        guard acceptsOperations else {
            endExclusive()
            return
        }
        do {
            let snapshot = try await storeSnapshot()
            let currentCheckIn = snapshot.checkIns.first { $0.deviceID == currentDevice.id }
            let removalExists = snapshot.removals.contains { $0.deviceID == currentDevice.id }
            let heartbeatDue = currentCheckIn.map {
                now().timeIntervalSince($0.lastSeenAt) >= Self.checkInInterval
            } ?? true
            let expectedStatus: RecordingDeviceStatus = if automaticRecordingChoice.isEnabled {
                await ingestor.authorizationStatus().allowsBackgroundTracking
                    ? .recording
                    : .permissionRequired
            } else {
                .off
            }
            let profile = snapshot.profiles.first { $0.id == currentDevice.id }
            let expected = registrationProfile(
                existing: profile,
                generationID: snapshot.generation.id,
            )
            if needsReconciliation || removalExists || snapshot.currentDeviceResetBarrier != nil
                || heartbeatDue || currentCheckIn?.status != expectedStatus || profile != expected
            {
                let authorization = await ingestor.authorizationStatus()
                _ = try await registerAndReconcileLocked(authorization: authorization)
            } else if let profile, let currentCheckIn,
                      case let .applied(previous) = latestRuntimeUpdate?.state
            {
                let configuration = currentConfiguration(
                    profile: profile,
                    checkIn: currentCheckIn,
                )
                if configuration != previous {
                    publishRuntimeState(.applied(configuration))
                }
            }
        } catch RecordingPersistenceError.currentDeviceRemoved {
            // `reconcileLocked` already stopped ingestion and published the terminal state.
        } catch {
            needsReconciliation = true
            await ingestor.revokeRecordingAuthorization()
            publishRuntimeState(.unavailable)
            Self.logger.policyObservationFailed(
                error: .restricted(.errorDetails, error),
            )
        }
        endExclusive()
    }

    private func storeSnapshot() async throws -> RecordingDevicePolicySnapshot {
        try await policyResolver.snapshot()
    }

    private nonisolated func registrationProfile(
        existing: RecordingDeviceProfile?,
        generationID: WhereDataGenerationID,
    ) -> RecordingDeviceProfile {
        RecordingDeviceProfile(
            id: currentDevice.id,
            systemName: currentDevice.systemName,
            kind: currentDevice.kind,
            registeredAt: registeredAt,
            registrationGenerationID: existing?.registrationGenerationID ?? generationID,
            hardwareModelIdentifier: currentDevice.hardwareModelIdentifier ?? existing?
                .hardwareModelIdentifier,
            nickname: existing == nil ? initialNickname : existing?.nickname,
        )
    }

    private func publishRuntimeState(_ state: RecordingDeviceRuntimeState) {
        let update = RecordingDeviceRuntimeUpdate(sequence: nextRuntimeSequence, state: state)
        let (next, overflow) = nextRuntimeSequence.addingReportingOverflow(1)
        precondition(overflow == false, "Recording runtime sequence exhausted UInt64.")
        nextRuntimeSequence = next
        latestRuntimeUpdate = update
        configurationBroadcaster.send(update)
    }

    private func requireActive() throws {
        guard acceptsOperations, !isRetired else { throw CancellationError() }
    }

    private func beginExclusive() async {
        if isExclusive {
            await withCheckedContinuation { continuation in waiters.append(continuation) }
        } else {
            isExclusive = true
        }
    }

    private func endExclusive() {
        if waiters.isEmpty {
            isExclusive = false
        } else {
            waiters.removeFirst().resume()
        }
    }
}
