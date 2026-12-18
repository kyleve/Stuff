import CloudKit
import Foundation
import RegionKit
import SwiftData
import Testing
@_spi(Testing) @testable import WhereCore

/// Characterizes the existing gate and the consequences of carrying its sidecars between
/// isolated stores. All transfers are injected. No mirror or CloudKit account participates.
@MainActor
struct OfflineHandoffTests {
    private let device = RecordingDeviceID(rawValue: UUID())
    private let otherAccount = DataCompatibilityDomain.cloud(.init(
        containerIdentifier: "iCloud.test",
        userRecordName: "account-b",
    ))
    private let unavailable = DataCompatibilityTransportError
        .unavailable(URLError(.notConnectedToInternet))

    @Test(arguments: [true, false])
    func identityFailureDiffersFromVersionFailure(failIdentity: Bool) async {
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let receipts = await InMemoryDataCompatibilityReceipt(receipt: .init(
            domain: transport.currentDomain,
            version: .init(rawValue: 6),
            access: .verified,
            removedDeviceID: nil,
        ))
        if failIdentity {
            await transport.setDomainError(unavailable)
        } else {
            await transport.setReadError(unavailable)
        }
        let gate = DataCompatibilityCoordinator(
            transport: transport,
            receipts: receipts,
            version: .init(rawValue: 6),
        )
        await gate.refresh { .disabled }
        #expect(await transport.readCount == (failIdentity ? 0 : 1))
        #expect(receipts.receipt?.access == (failIdentity ? .blocked : .verified))
        #expect(gate.state.allowsStore == !failIdentity)
        #expect(await transport.saveCount == 0)
    }

    @Test func staleIdentityCannotReopenRetiredAdmission() async throws {
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let receipts = InMemoryDataCompatibilityReceipt()
        let gate = DataCompatibilityCoordinator(
            transport: transport,
            receipts: receipts,
            version: .init(rawValue: 6),
        )
        await gate.refresh { .disabled }
        let original = try gate.requireAccess()
        let lookup = RecordingRetirementSuspension()
        await transport.holdNextLookup(lookup)
        let refresh = Task { await gate.refresh { .disabled } }
        try await waitForCompatibility { await lookup.isHeld }
        await transport.setDomain(otherAccount, notify: true)
        try await waitForCompatibility { receipts.receipt?.access == .blocked }
        await gate.refresh { .disabled }
        let replacement = try gate.requireAccess()
        #expect(replacement.domain == otherAccount)
        await lookup.release()
        await refresh.value
        #expect(try gate.requireAccess() == replacement)
        #expect(receipts.receipt?.domain == otherAccount)
        #expect(await transport.readCount == 2)

        await transport.setDomain(original.domain, notify: true)
        try await waitForCompatibility { receipts.receipt?.access == .blocked }
        await gate.refresh { .disabled }
        #expect(try gate.requireAccess().domain == original.domain)
        #expect(throws: DataCompatibilityFailure.self) { try gate.requireAccess(original) }
    }

    enum Withdrawal: CaseIterable {
        case switched
        case restricted
        case newerVersion
    }

    /// The write fault leaves the last verified bytes readable by a different process.
    /// These are counterexamples to durable revocation, not desired extension behavior.
    @Test(arguments: Withdrawal.allCases, [true, false])
    func failedRevocationLeavesShareAndRelaunchAccess(
        withdrawal: Withdrawal,
        writeFails: Bool,
    ) async throws {
        let version = DataModelVersion.current
        let transport = ScriptedDataCompatibilityTransport(version: version.rawValue)
        let receipts = InMemoryDataCompatibilityReceipt()
        let gate = DataCompatibilityCoordinator(
            transport: transport,
            receipts: receipts,
            version: version,
        )
        await gate.refresh { .disabled }
        let admission = try gate.requireAccess()
        try gate.updateShareAuthor(deviceID: device, generationID: .initial, admission: admission)
        let profile = RecordingDeviceProfile(
            id: device,
            systemName: "Phone",
            kind: .phone,
            registeredAt: .now,
            registrationGenerationID: .initial,
        )
        let store = try SwiftDataStore.inMemory()
        try await store.perform { try await store.addRecordingDeviceProfile(profile) }
        if writeFails {
            receipts.writeFailure = CocoaError(.fileWriteOutOfSpace)
        }
        switch withdrawal {
            case .switched: await transport.setDomain(otherAccount, notify: false)
            case .restricted: await transport.setDomainError(CKError(.managedAccountRestricted))
            case .newerVersion: await transport.setVersion(version.rawValue + 1)
        }
        await gate.refresh { .disabled }
        #expect(throws: DataCompatibilityFailure.self) { try gate.requireAccess(admission) }
        let retained = try #require(try receipts.load())
        #expect(retained.access == (writeFails ? .verified : .blocked))
        let writer = SharedEvidenceWriter(access: FixedDataCompatibilityAccess(receipt: retained))
        let item = Evidence(kind: .document, capturedAt: .now, contentType: .plainText)
        if writeFails {
            try await writer.save([.init(evidence: item, blob: nil)]) { store }
            #expect(try await store.allEvidence().map(\.id) == [item.id])
        } else {
            await #expect(throws: SharedEvidenceWriter.AccessUnavailable.self) {
                try await writer.save([.init(evidence: item, blob: nil)]) { store }
            }
            #expect(try await store.allEvidence().isEmpty)
        }

        // Restart loses the in-memory withdrawal. A is identified again, but its version
        // cannot be fetched. Today's fallback requires a successful identity lookup.
        let reconnect = ScriptedDataCompatibilityTransport(version: nil)
        await reconnect.setReadError(unavailable)
        let relaunched = DataCompatibilityCoordinator(
            transport: reconnect,
            receipts: InMemoryDataCompatibilityReceipt(receipt: retained),
            version: version,
        )
        await relaunched.refresh { .disabled }
        #expect(relaunched.state.allowsStore == writeFails)
    }

    /// A checked account can change before a queued request commits. Model the destination
    /// check as part of the service commit, then compare a request resolved against the
    /// current account. No client check here can give a real service that atomicity.
    @Test(arguments: [true, false])
    func queuedTransferNeedsAccountBindingAtCommit(switchBeforeLookupReturns: Bool) async throws {
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let account = await transport.currentDomain
        let local = try SwiftDataStore.inMemory()
        let day = DayPresence(
            day: .init(year: 2026, month: 3, day: 15),
            regions: [.newYork],
            changedByDeviceID: device,
        )
        let hold = RecordingRetirementSuspension()
        await transport.holdNextLookup(hold)
        let lookup = Task { try await transport.domain() }
        try await waitForCompatibility { await hold.isHeld }
        // This candidate assumes an already verified, physically separate local store.
        try await local.perform { try await local.setManualDay(day) }
        #expect(try await local.allManualDays() == [day])
        _ = try await restart(
            store: local,
            outbox: ScriptedLocationOutbox(),
            sidecar: ImportSidecar(),
        )
        #expect(await hold.isHeld)
        #expect(await transport.readCount == 0)
        if switchBeforeLookupReturns {
            await transport.setDomain(otherAccount, notify: false)
        }
        await hold.release()
        let decision = try await lookup.value
        #expect(decision == account)
        if !switchBeforeLookupReturns {
            await transport.setDomain(otherAccount, notify: false)
        }

        let unbound = try SwiftDataStore.inMemory()
        let isolated = try SwiftDataStore.inMemory()
        let peer = try SwiftDataStore.inMemory()
        let editID = UUID()
        let author = device
        // Each simulated request resolves the destination once. Assume the service keeps
        // the chosen store fixed across its asynchronous commit.
        func transfer(
            boundTo expected: DataCompatibilityDomain?,
            otherStore: SwiftDataStore,
            rememberEdit: Bool = false,
        ) async throws {
            let destination = await transport.currentDomain
            if let expected, expected != destination {
                return
            }
            let store = destination == account ? peer : otherStore
            for edit in try await local.allManualDays() {
                try await store.perform {
                    // Use the temporary store's existing receipt table only as a stand-in
                    // for a service storing an edit ID atomically with its first effect.
                    if rememberEdit {
                        guard try await store.backupImportReceipt(
                            id: editID,
                            installationID: author,
                        ) == nil else { return }
                        try await store.addBackupImportReceipt(id: editID, installationID: author)
                    }
                    try await store.setManualDay(edit)
                }
            }
        }
        try await transfer(boundTo: nil, otherStore: unbound)
        try await transfer(boundTo: decision, otherStore: isolated)
        #expect(try await unbound.allManualDays() == [day])
        #expect(try await isolated.allManualDays().isEmpty)
        #expect(try await peer.allManualDays().isEmpty)
        // Purging the mirrored store erases its only copy. The separate local edit survives.
        try await unbound.perform { try await unbound.clearManualDay(day.day) }
        #expect(try await unbound.allManualDays().isEmpty)
        #expect(try await local.allManualDays() == [day])

        await transport.setDomain(account, notify: false)
        let fresh = try await transport.domain()
        try #require(fresh == account)
        try await transfer(boundTo: fresh, otherStore: isolated, rememberEdit: true)
        #expect(try await peer.allManualDays() == [day])
        // A simple upsert can appear idempotent until the recipient makes another edit.
        let corrected = DayPresence(day: day.day, regions: [.france], changedByDeviceID: author)
        try await peer.perform { try await peer.setManualDay(corrected) }
        try await transfer(boundTo: fresh, otherStore: isolated, rememberEdit: true)
        #expect(try await peer.allManualDays() == [corrected])
        try await transfer(boundTo: fresh, otherStore: isolated)
        #expect(try await peer.allManualDays() == [day])
    }

    /// Candidate physical binding. Two installers both observed an empty account before
    /// either enrolled. A conditional create and readback elect one opaque marker.
    @Test(arguments: [false, true])
    func aMarkerCanDetectMixedStoresButCannotIdentifyTheUser(otherFirst: Bool) throws {
        struct Marker: Hashable { let value = UUID() }
        struct PhysicalStore: Hashable { let identifier: String }
        func identity(of store: SwiftDataStore) throws -> PhysicalStore {
            let container = store.modelContainer
            let configuration = try #require(container.configurations.first)
            let id = try #require(container
                .storeIdentifier(forConfigurationNamed: configuration.name))
            return PhysicalStore(identifier: id)
        }

        let first = Marker()
        let second = Marker()
        let proposals = otherFirst ? [second, first] : [first, second]
        let naive = Set(proposals)
        #expect(naive.count == 2)
        var shared: Marker?
        let enrolled = proposals.map { proposal in
            if shared == nil {
                shared = proposal
            }
            return shared
        }
        let marker = try #require(shared)
        #expect(enrolled == [marker, marker])

        let account = DataCompatibilityDomain.cloud(.init(
            containerIdentifier: "iCloud.test",
            userRecordName: "account-a",
        ))
        let local = try identity(of: SwiftDataStore.inMemory())
        let restored = try identity(of: SwiftDataStore.inMemory())
        let foreign = Marker()
        func mayTransfer(
            current: DataCompatibilityDomain?,
            store: PhysicalStore,
            mirrored: [Marker]?,
        ) -> Bool {
            guard current == account, store == local else { return false }
            // nil selects the receipt-only proposal. An empty array is a missing marker.
            guard let mirrored else { return true }
            return mirrored == [marker]
        }

        let unresolved: [DataCompatibilityDomain?] = [nil, .local, otherAccount]
        for current in unresolved {
            #expect(mayTransfer(current: current, store: local, mirrored: [marker]) == false)
            #expect(mayTransfer(current: current, store: local, mirrored: nil) == false)
        }
        #expect(mayTransfer(current: account, store: restored, mirrored: [marker]) == false)
        #expect(mayTransfer(current: account, store: local, mirrored: nil))
        #expect(mayTransfer(current: account, store: local, mirrored: [marker]))
        for observed in [[], [foreign], [marker, marker], [marker, foreign]] {
            #expect(mayTransfer(current: account, store: local, mirrored: observed) == false)
        }
    }

    /// Keep the two accounts' sidecars separate for the candidate. The negative control
    /// gives B the same installation-wide queues that A left behind. Both stores start at .initial.
    @Test(arguments: [false, true])
    func generationAloneCannotOwnPendingWork(isolated: Bool) async throws {
        let first = try SwiftDataStore.inMemory()
        let second = try SwiftDataStore.inMemory()
        let sample = try LocationSample(
            timestamp: WhereCoreTestSupport.iso("2026-03-15T12:00:00-07:00"),
            coordinate: .init(latitude: 37.7749, longitude: -122.4194),
            horizontalAccuracy: 5,
            source: .gpsSignificantChange,
        ).recorded(by: device)
        let outbox = ScriptedLocationOutbox([sample])
        let pending = BackupCoordinator.ImportRecoveryDetails(
            transactionID: UUID(),
            strategy: .merge,
            summary: .init(
                sampleCount: 0,
                evidenceCount: 0,
                manualDayCount: 0,
                dismissedIssueCount: 0,
                trackedRegionCount: 0,
                recordingDeviceCount: 0,
                recordingDeviceRemovalCount: 0,
            ),
        )
        let sidecar = ImportSidecar()
        await sidecar.saveBackupImportRecovery(.prepared(pending))
        let installation = device
        try await first.perform {
            try await first.addBackupImportReceipt(
                id: pending.transactionID,
                installationID: installation,
            )
        }

        // Recreate both consumers after the store commit and before sidecar promotion.
        let onB = try await restart(
            store: second,
            outbox: isolated ? ScriptedLocationOutbox() : outbox,
            sidecar: isolated ? ImportSidecar() : sidecar,
        )
        #expect(onB == .ready)
        #expect(try await second.allSamples() == (isolated ? [] : [sample]))
        #expect(await outbox.persistedSamples == (isolated ? [sample] : []))
        #expect(await sidecar.pending == (isolated ? .prepared(pending) : nil))

        let onA = try await restart(store: first, outbox: outbox, sidecar: sidecar)
        #expect(onA == (isolated ? .cleanupRequired(pending.summary) : .ready))
        #expect(await sidecar.completion?.transactionID == (isolated ? pending.transactionID : nil))
        #expect(try await first.allSamples() == (isolated ? [sample] : []))
        #expect(await outbox.persistedSamples.isEmpty)
    }

    private func restart(
        store: SwiftDataStore,
        outbox: ScriptedLocationOutbox,
        sidecar: ImportSidecar,
    ) async throws -> BackupCoordinator.ImportRecoveryState {
        let backup = BackupCoordinator(
            store: store,
            currentDeviceID: device,
            now: { .now },
            importLifecycle: .init(prepare: { _ in }, didCommit: { _ in }, didRollBack: { _ in }),
            importRecoveryPersistence: sidecar,
        )
        let state = try await backup.importRecoveryState()
        if case .cleanupRequired = state {
            try await backup.retryImportCleanup()
            try await backup.acknowledgeOnboardingImport()
        }
        try #require(try await backup.importRecoveryState() == .ready)
        let ingestor = LocationIngestor(
            store: store,
            locationSource: ScriptedLocationSource(authorizationStatus: .always),
            recordingDeviceID: device,
            calendar: WhereCoreTestSupport.calendar(),
            outbox: outbox,
            welcome: nil,
            onPersisted: { _ in },
        )
        try await ingestor.start(effectiveAt: .distantPast, dataGenerationID: .initial)
        #expect(await ingestor.isActive)
        await ingestor.shutdown()
        return state
    }
}

private actor ImportSidecar: BackupImportRecoveryPersisting {
    private(set) var pending: BackupCoordinator.DurableImportRecovery?
    private(set) var completion: BackupCoordinator.OnboardingImportCompletion?

    func loadBackupImportRecovery() -> BackupCoordinator.DurableImportRecovery? {
        pending
    }

    func saveBackupImportRecovery(_ recovery: BackupCoordinator.DurableImportRecovery?) {
        pending = recovery
    }

    func recordOnboardingImportCompletion(_ completion: BackupCoordinator
        .OnboardingImportCompletion)
    {
        self.completion = completion
    }
}

extension OfflineHandoffTests {
    private func makeCoordinator(_ transport: ScriptedDataCompatibilityTransport)
        -> DataCompatibilityCoordinator
    {
        DataCompatibilityCoordinator(
            transport: transport,
            receipts: InMemoryDataCompatibilityReceipt(),
            version: .current,
        )
    }

    @Test func bindingAndMinimumPrecedeInspection() async {
        let expected = LocalStoreBinding(
            domain: otherAccount,
            installation: device,
            store: .init(),
            environment: .development,
        )
        let candidates: [LocalStoreEvidence] = [
            .unverified,
            .withdrawn,
            .verified(.init(
                domain: .local,
                installation: device,
                store: expected.store,
                environment: .development,
            ), .current),
            .verified(.init(
                domain: otherAccount,
                installation: device,
                store: .init(),
                environment: .development,
            ), .current),
            .verified(.init(
                domain: otherAccount,
                installation: device,
                store: expected.store,
                environment: .production,
            ), .current),
            .verified(.init(
                domain: otherAccount,
                installation: .init(rawValue: UUID()),
                store: expected.store,
                environment: .development,
            ), .current),
        ]
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let coordinator = makeCoordinator(transport)
        var opens = 0
        let future = DataModelVersion(rawValue: 7)
        for evidence in candidates + [.verified(expected, future)] {
            coordinator.enableLocalInspection(
                evidence: evidence,
                expected: expected,
                open: {
                    opens += 1
                    return try SwiftDataStore.inMemory()
                },
                afterScan: {},
                allowTemporaryFile: false,
            )
            await coordinator.refresh { .disabled }
            if case let .verified(_, minimum) = evidence, minimum == future {
                guard case .blocked(.updateRequired(future, _)) = coordinator.state
                else {
                    Issue.record("A higher known account minimum must require an update"); return
                }
            } else {
                guard case .blocked(.verificationRequired) = coordinator.state
                else { Issue.record("Missing authority is not an update requirement"); return }
            }
        }
        #expect(opens == 0)
        #expect(await transport.lookupCount == 0)
    }

    @Test func viewerUpgradePreservesOrdinaryWriteMinimum() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let coordinator = DataCompatibilityCoordinator(
            transport: transport,
            receipts: InMemoryDataCompatibilityReceipt(),
            version: .init(rawValue: 7),
        )
        await coordinator.enableLocalInspection(
            domain: transport.currentDomain,
            installation: device,
            minimum: .current,
            open: { store },
            afterScan: {},
        )
        await coordinator.refresh { .disabled }
        let day = DayPresence(
            day: CalendarDay(year: 2025, month: 1, day: 2),
            regions: [.france],
            changedByDeviceID: device,
        )
        try await store.perform { try await store.setManualDay(day) }
        let rows = try ModelContext(container).fetch(FetchDescriptor<SDManualDay>())
        #expect(rows.map(\.minimumDataVersion) == [6])
        #expect(await transport.saveCount == 0)
        #expect(await transport.readCount == 0)
    }

    @Test(arguments: [false, true])
    func aCrossedScanRetriesOnlyOnce(crossesAgain: Bool) async {
        let coordinator = makeCoordinator(.init(version: 6))
        var attempts = 0
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { try SwiftDataStore.inMemory() },
            afterScan: {
                attempts += 1
                if attempts == 1 {
                    throw RecordingPersistenceError.dataGenerationChanged
                }
                if crossesAgain {
                    throw WhereStoreReadConflictError.changedDuringTransaction
                }
            },
        )
        await coordinator.refresh { .disabled }
        #expect(attempts == 2)
        #expect(coordinator.isLocalAccessActive == !crossesAgain)
        if crossesAgain {
            guard case .blocked(.verificationRequired) = coordinator.state else {
                Issue.record("Repeated history changes require a fresh verification")
                return
            }
        }
    }

    @Test func accountMinimumSurvivesAStaleReverification() async {
        let coordinator = makeCoordinator(.init(version: 6))
        for minimum in [7, 6] {
            coordinator.enableLocalInspection(
                domain: otherAccount,
                installation: device,
                minimum: .init(rawValue: minimum),
                open: {
                    Issue.record("Must check the known minimum before opening")
                    return try SwiftDataStore.inMemory()
                },
                afterScan: {},
            )
            await coordinator.refresh { .disabled }
            guard case let .blocked(.updateRequired(version, _)) = coordinator.state else {
                Issue.record("A stale verification lowered the known account requirement")
                return
            }
            #expect(version.rawValue == 7)
        }
        coordinator.enableLocalInspection(
            domain: .local,
            installation: device,
            minimum: .current,
            open: { try SwiftDataStore.inMemory() },
            afterScan: {},
        )
        await coordinator.refresh { .disabled }
        #expect(coordinator.isLocalAccessActive)
    }

    @Test(arguments: [false, true])
    func replacementWinsOverRetiredScan(oldIsNewer: Bool) async throws {
        let coordinator = makeCoordinator(.init(version: 6))
        let suspended = RecordingRetirementSuspension()
        let future = StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))
        let first = try SwiftDataStore.inMemory()
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { first },
            afterScan: {
                await suspended.hold()
                if oldIsNewer {
                    throw future
                }
            },
        )
        let pending = Task { await coordinator.refresh { .disabled } }
        try await waitForCompatibility { await suspended.isHeld }
        let replacement = try SwiftDataStore.inMemory()
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { replacement },
            afterScan: {
                if !oldIsNewer {
                    throw future
                }
            },
        )
        await coordinator.refresh { .disabled }
        let decision = coordinator.state.admission
        await suspended.release()
        await pending.value
        #expect(coordinator.state.admission == decision)
        #expect(coordinator.isLocalAccessActive == oldIsNewer)
        await #expect(throws: DataCompatibilityFailure.self) { try await first.trackedRegions() }
        if oldIsNewer {
            #expect(try await replacement.allManualDays().isEmpty)
        } else {
            guard case .blocked(.updateRequired) = coordinator.state
            else { Issue.record("The retired inspection reopened the replacement"); return }
        }
    }

    @Test(arguments: [false, true])
    func importSupersedesHeldScan(firstIsNewer: Bool) async throws {
        let store = try SwiftDataStore.inMemory()
        let coordinator = makeCoordinator(.init(version: 6))
        let suspended = RecordingRetirementSuspension()
        var scans = 0
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { store },
            afterScan: {
                scans += 1
                let first = scans == 1
                if first {
                    await suspended.hold()
                }
                if first ==
                    firstIsNewer
                {
                    throw StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))
                }
            },
        )
        let pending = Task { await coordinator.refresh { .disabled } }
        try await waitForCompatibility { await suspended.isHeld }
        coordinator.suspendLocalAccess()
        try await store.simulateRemoteDayImport(samples: [], manualDays: [.init(
            day: CalendarDay(year: 2025, month: 1, day: 2),
            regions: [.france],
            changedByDeviceID: device,
        )])
        await coordinator.refresh { .disabled }
        await suspended.release()
        await pending.value
        #expect(scans == 2)
        #expect(coordinator.isLocalAccessActive == firstIsNewer)
        if firstIsNewer {
            #expect(try await store.allManualDays().count == 1)
        } else {
            guard case .blocked(.updateRequired) = coordinator.state
            else { Issue.record("The old result must not clear an upgrade"); return }
        }
    }

    @Test(arguments: [false, true])
    func cancelledOrSwitchedInspectionCannotGrantAccess(switched: Bool) async throws {
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let coordinator = makeCoordinator(transport)
        let suspended = RecordingRetirementSuspension()
        await coordinator.enableLocalInspection(
            domain: transport.currentDomain,
            installation: device,
            minimum: .current,
            open: { try SwiftDataStore.inMemory() },
            afterScan: {
                await suspended.hold()
                throw StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))
            },
        )
        let pending = Task { await coordinator.refresh { .disabled } }
        try await waitForCompatibility { await suspended.isHeld }
        if switched {
            await transport.changeAccount()
            try await waitForCompatibility {
                if case .blocked = coordinator.state {
                    return true
                }
                return false
            }
        } else {
            pending.cancel()
        }
        await suspended.release()
        await pending.value
        await coordinator.refresh { .disabled }
        guard case .blocked(.verificationRequired) = coordinator.state else {
            Issue.record("A cancelled scan cannot supply a confirmed upgrade")
            return
        }
        let recovered = try SwiftDataStore.inMemory()
        await coordinator.enableLocalInspection(
            domain: transport.currentDomain,
            installation: device,
            minimum: .current,
            open: { recovered },
            afterScan: {},
        )
        await coordinator.refresh { .disabled }
        #expect(coordinator.isLocalAccessActive)
        #expect(try await recovered.allManualDays().isEmpty)
    }

    @Test func caughtRotationCannotCommitARejectedGeneration() async throws {
        let coordinator = makeCoordinator(.init(version: 6))
        let store = try SwiftDataStore.inMemory()
        let author = device
        let day = DayPresence(
            day: CalendarDay(year: 2025, month: 1, day: 2),
            regions: [.newYork],
            changedByDeviceID: author,
        )
        try await store.perform { try await store.setManualDay(day) }
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { store },
            afterScan: {},
        )
        await coordinator.refresh { .disabled }
        await #expect(throws: RecordingPersistenceError.dataGenerationChanged) {
            try await store.perform {
                do {
                    _ = try await store.rotateDataGeneration(
                        reason: .accountReset,
                        changedBy: author,
                        at: .now,
                    )
                    Issue.record("Rotation unexpectedly succeeded")
                } catch RecordingPersistenceError.dataGenerationChanged {
                    // Swallow the failure to check rollback at the outer commit.
                }
            }
        }
        #expect(try await store.dataGeneration().id == .initial)
        #expect(try await store.allManualDays() == [day])
    }

    @Test func closingGraphFailureRevokesAccess() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let coordinator = makeCoordinator(.init(version: 6))
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { store },
            afterScan: {},
        )
        await coordinator.refresh { .disabled }
        await #expect(throws: StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))) {
            try await store.readSnapshot {
                let writer = ModelContext(container)
                let future = SDWhereDataGeneration()
                future.minimumDataVersion = 7
                writer.insert(future)
                try writer.save()
            }
        }
        #expect(!coordinator.isLocalAccessActive)
    }

    @Test func rescanInvalidatesHeldWrite() async throws {
        let coordinator = makeCoordinator(.init(version: 6))
        let store = try SwiftDataStore.inMemory()
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { store },
            afterScan: {},
        )
        await coordinator.refresh { .disabled }
        let held = RecordingRetirementSuspension()
        let day = DayPresence(
            day: CalendarDay(year: 2025, month: 1, day: 2),
            regions: [.newYork],
            changedByDeviceID: device,
        )
        let write = Task {
            try await store.perform {
                try await store.setManualDay(day)
                await held.hold()
            }
        }
        try await waitForCompatibility { await held.isHeld }
        coordinator.suspendLocalAccess()
        await held.release()
        await #expect(throws: DataCompatibilityFailure.self) { try await write.value }
        await coordinator.refresh { .disabled }
        #expect(try await store.allManualDays().isEmpty)
    }

    /// The retry queue catches the row error. The process must still retire
    /// the active session before any other consumer can make progress.
    @Test func gpsReplayReportsCaughtIncompatibility() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let coordinator = makeCoordinator(.init(version: 6))
        coordinator.enableLocalInspection(
            domain: otherAccount,
            installation: device,
            minimum: .current,
            open: { store },
            afterScan: {},
        )
        await coordinator.refresh { .disabled }
        let sample = try LocationSample(
            timestamp: WhereCoreTestSupport.iso("2025-01-02T12:00:00-08:00"),
            coordinate: .init(latitude: 37, longitude: -122),
            horizontalAccuracy: 5,
            source: .gpsSignificantChange,
        ).recorded(by: device)
        let outbox = ScriptedLocationOutbox([sample])
        let writer = ModelContext(container)
        let future = SDLocationSample()
        future.minimumDataVersion = 7
        writer.insert(future)
        try writer.save()
        let ingestor = LocationIngestor(
            store: store,
            locationSource: ScriptedLocationSource(authorizationStatus: .always),
            recordingDeviceID: device,
            calendar: WhereCoreTestSupport.calendar(),
            outbox: outbox,
            welcome: nil,
            onPersisted: { _ in },
        )
        await #expect(throws: DataCompatibilityFailure.self) {
            try await ingestor.start(effectiveAt: .distantPast, dataGenerationID: .initial)
        }
        await ingestor.shutdown()
        try await waitForCompatibility { !coordinator.state.allowsStore }
        guard case let .blocked(.updateRequired(minimum, _)) = coordinator.state else {
            Issue.record("A caught GPS write must still revoke the session")
            return
        }
        #expect(minimum.rawValue == 7)
        #expect(await outbox.persistedSamples == [sample])
        await coordinator.refresh { .disabled }
        #expect(!coordinator.isLocalAccessActive)
        #expect(try writer.fetchCount(FetchDescriptor<SDLocationSample>()) == 1)
    }
}
