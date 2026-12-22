import Foundation
import RegionKit
import SwiftData
import Testing
@testable import WhereCore

/// Covers export/import round-trips and the post-commit lifecycle hook the
/// coordinator invokes once new data lands.
struct BackupCoordinatorTests {
    @Test(arguments: [BackupCoordinator.ImportStrategy.merge, .replace])
    func newerTargetSurvivesExportAndImport(_ strategy: BackupCoordinator
        .ImportStrategy) async throws
    {
        let source = try Self.makeHarness()
        let day = DayPresence(
            day: CalendarDay(year: 2026, month: 12, day: 1),
            regions: [.france],
            changedByDeviceID: WhereCoreTestSupport.authorID,
        )
        try await source.store.perform { try await source.store.setManualDay(day) }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let container = destination.store.modelContainer
        let sibling = ModelContext(container)
        let row = SDManualDay(value: day, generationID: .initial)
        row.minimumDataVersion = 7
        row.note = "new format"
        sibling.insert(row)
        try sibling.save()

        let future = StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))
        await #expect(throws: future) { try await destination.coordinator.exportBackup() }
        await #expect(throws: future) {
            try await destination.coordinator.importAndAcknowledgeBackup(
                from: url,
                strategy: strategy,
            )
        }
        #expect(await destination.didCommit.count == 0)
        let check = ModelContext(container)
        let days = try check.fetch(FetchDescriptor<SDManualDay>())
        #expect(days.map(\.minimumDataVersion) == [7])
        #expect(days.first?.note == "new format")
        #expect(try check.fetch(FetchDescriptor<SDWhereDataGeneration>()).isEmpty)
        #expect(try check.fetch(FetchDescriptor<SDBackupImportReceipt>()).isEmpty)
    }

    @Test(arguments: [BackupCoordinator.ImportStrategy.merge, .replace])
    func manualCountriesAndSubdivisionsSurvivePortableBackup(_ strategy: BackupCoordinator
        .ImportStrategy) async throws
    {
        let source = try Self.makeHarness()
        let ontario = try #require(Region(rawValue: "ca-ON"))
        let day = DayPresence(
            day: CalendarDay(year: 2026, month: 11, day: 1),
            regions: [ontario, .france],
            isAuthoritative: true,
            changedByDeviceID: WhereCoreTestSupport.authorID,
        )
        try await source.store.perform { try await source.store.setManualDay(day) }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let exported = try BackupService().readArchive(at: url).archive
        #expect(exported.formatVersion == 12)
        #expect(exported.manualDays == [day])
        #expect(exported.samples.isEmpty)
        #expect(!exported.trackedRegions.contains(ontario))

        let destination = try Self.makeHarness()
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: strategy,
        )
        #expect(try await destination.store.allManualDays() == [day])
    }

    @Test(arguments: [BackupCoordinator.ImportStrategy.merge, .replace])
    func importingPreservesMotionAndCorrectionHistoryWithStrategyAppropriateResetAuthority(
        _ strategy: BackupCoordinator.ImportStrategy,
    ) async throws {
        let source = try Self.makeHarness()
        let sample = LocationSample(
            timestamp: Date(timeIntervalSince1970: 1000),
            coordinate: Coordinate(latitude: 40, longitude: -100),
            horizontalAccuracy: 10,
            source: .gpsSignificantChange,
            recordingDeviceID: RecordingDeviceID(rawValue: UUID()),
            motion: LocationMotion(
                speed: .init(metersPerSecond: 240, accuracyMetersPerSecond: 2),
                altitude: .init(meters: 11000, accuracyMeters: 12),
            ),
        )
        let replacements: [Set<Region>?] = [[], nil, [.france]]
        let revisions = replacements.enumerated().map { offset, regions in
            SampleAttributionRevision(
                id: .init(rawValue: UUID()),
                sampleID: sample.id,
                updatedAt: Date(timeIntervalSince1970: 1000 + Double(offset)),
                changedByDeviceID: SampleCorrectionTestSupport.editingDevice.id,
                replacementRegions: regions,
            )
        }
        let stay = try Self.plannedStay()
        let home = try HomeRegionRecord(
            id: UUID(),
            region: .france,
            updatedAt: Date(timeIntervalSince1970: 1000),
            changedByDeviceID: WhereCoreTestSupport.authorID,
        )
        try await source.store.perform {
            try await source.store.add(sample: sample)
            try await source.store.restorePlannedStayRecord(stay)
            try await source.store.restoreHomeRegionRecord(home)
            for revision in revisions {
                try await source.store.addSampleAttributionRevision(revision)
            }
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let exported = try BackupService().readArchive(at: url).archive
        #expect(exported.samples == [sample])
        #expect(exported.sampleAttributionRevisions == revisions)
        #expect(exported.plannedStayRecords == [stay])
        #expect(exported.homeRegionRecords == [home])

        let destination = try Self.makeHarness()
        let reset = SampleAttributionRevision(
            id: .init(rawValue: UUID()),
            sampleID: sample.id,
            updatedAt: Date(timeIntervalSince1970: 2000),
            changedByDeviceID: Self.recordingDeviceID,
            replacementRegions: nil,
        )
        try await destination.store.perform {
            try await destination.store.addSampleAttributionRevision(reset)
        }
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: strategy,
        )
        #expect(try await destination.store.allSamples() == [sample])
        #expect(try await destination.store.plannedStayRecords() == [stay])
        #expect(try await destination.store.homeRegionRecords() == [home])
        let restored = try await destination.store.allSampleAttributionRevisions()
        let reexportURL = try await destination.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: reexportURL.deletingLastPathComponent()) }
        let reexport = try BackupService().readArchive(at: reexportURL).archive
        #expect(reexport.samples == [sample])
        #expect(reexport.sampleAttributionRevisions == restored)
        switch strategy {
            case .merge:
                #expect(restored == revisions + [reset])
            case .replace:
                #expect(restored == revisions)
        }
    }

    @Test(arguments: [BackupCoordinator.ImportStrategy.merge, .replace])
    func restoredRecorderAndEditorResolveTheirOwnModels(_ strategy: BackupCoordinator
        .ImportStrategy) async throws
    {
        let source = try Self.makeHarness()
        let destination = try Self.makeHarness()
        let registered = Date(timeIntervalSinceReferenceDate: TimeInterval(800_000_000).nextUp)
        let existingPhone = RecordingDeviceProfile(
            id: .init(rawValue: UUID()),
            systemName: "iPhone",
            kind: .phone,
            registeredAt: registered,
            registrationGenerationID: .initial,
        )
        let phone = RecordingDeviceProfile(
            id: existingPhone.id,
            systemName: existingPhone.systemName,
            kind: existingPhone.kind,
            registeredAt: registered,
            registrationGenerationID: .initial,
            hardwareModelIdentifier: "iPhone16,1",
        )
        let tablet = RecordingDeviceProfile(
            id: .init(rawValue: UUID()),
            systemName: "iPad",
            kind: .tablet,
            registeredAt: registered,
            registrationGenerationID: .initial,
            hardwareModelIdentifier: "FutureTablet99,1",
            nickname: "Travel iPad",
        )
        let sample = LocationSample(
            timestamp: registered,
            coordinate: Coordinate(latitude: 10, longitude: 20),
            horizontalAccuracy: 10,
            source: .gpsVisit,
            recordingDeviceID: phone.id,
        )
        let revision = SampleAttributionRevision(
            id: .init(rawValue: UUID()),
            sampleID: sample.id,
            updatedAt: registered,
            changedByDeviceID: tablet.id,
            replacementRegions: [],
        )
        try await source.store.perform {
            try await source.store.addRecordingDeviceProfile(phone)
            try await source.store.addRecordingDeviceProfile(tablet)
            try await source.store.add(sample: sample)
            try await source.store.addSampleAttributionRevision(revision)
        }
        try await destination.store.perform {
            try await destination.store.addRecordingDeviceProfile(existingPhone)
            try await destination.store.addSampleAttributionRevision(revision)
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: strategy,
        )
        if strategy == .merge {
            _ = try await destination.coordinator.importAndAcknowledgeBackup(
                from: url,
                strategy: .merge,
            )
        }
        let names = try await Dictionary(uniqueKeysWithValues: destination.store.recordingDevices()
            .map { (
                $0.id,
                $0.displayName,
            ) })
        let reexport = try await destination.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: reexport.deletingLastPathComponent()) }
        let restored = try BackupService().readArchive(at: reexport).archive
        let capture = try #require(restored.samples.first?.recordingDeviceID)
        let author = try #require(restored.sampleAttributionRevisions.first?.changedByDeviceID)
        #expect(names[capture] == "iPhone 15 Pro")
        #expect(names[author] == "Travel iPad")
        let exported = try BackupService().readArchive(at: url).archive
        #expect(Set(restored.recordingDeviceProfiles) == Set(exported.recordingDeviceProfiles))
        #expect(restored.sampleAttributionRevisions == exported.sampleAttributionRevisions)
    }

    private struct Harness {
        let coordinator: BackupCoordinator
        let store: SwiftDataStore
        let didCommit: HookSpy
    }

    /// Records how many times the coordinator invoked its commit hook, so a
    /// test can assert an import triggers the (composition-root-supplied)
    /// badge / notification / widget reconcile exactly once.
    private actor HookSpy {
        private(set) var count = 0
        func run() {
            count += 1
        }
    }

    private struct CleanupFailure: Error {}

    private actor CleanupSpy {
        private var shouldFail = true
        private(set) var count = 0

        func run() throws {
            count += 1
            if shouldFail {
                throw CleanupFailure()
            }
        }

        func allowSuccess() {
            shouldFail = false
        }
    }

    private actor RecoveryPersistenceSpy: BackupImportRecoveryPersisting {
        private(set) var recovery: BackupCoordinator.DurableImportRecovery?

        init(_ recovery: BackupCoordinator.DurableImportRecovery? = nil) {
            self.recovery = recovery
        }

        func loadBackupImportRecovery() -> BackupCoordinator.DurableImportRecovery? {
            recovery
        }

        func saveBackupImportRecovery(
            _ recovery: BackupCoordinator.DurableImportRecovery?,
        ) {
            self.recovery = recovery
        }

        func recordOnboardingImportCompletion(
            _: BackupCoordinator.OnboardingImportCompletion,
        ) {}
    }

    private static func makeHarness() throws -> Harness {
        let store = try SwiftDataStore.inMemory()
        let hook = HookSpy()
        let coordinator = BackupCoordinator(
            store: store,
            currentDeviceID: recordingDeviceID,
            now: { Date(timeIntervalSinceReferenceDate: 1000) },
            importLifecycle: .init(
                prepare: { _ in },
                didCommit: { _ in await hook.run() },
                didRollBack: { _ in },
            ),
            importRecoveryPersistence: NoopBackupImportRecoveryPersistence(),
        )
        return Harness(coordinator: coordinator, store: store, didCommit: hook)
    }

    private static let evidence = Evidence(
        id: UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")!,
        kind: .boardingPass,
        capturedAt: Date(timeIntervalSince1970: 1_700_050_000),
        region: .california,
        note: "SFO → JFK",
        contentType: .pdf,
        addedByDeviceID: WhereCoreTestSupport.authorID,
    )
    private static let blob = Data("boarding-pass-pdf".utf8)

    private static let dismissal = DismissedIssue(
        id: .borderDrift(day: CalendarDay(year: 2026, month: 4, day: 1)),
        dismissedAt: Date(timeIntervalSince1970: 1_700_000_000),
        dismissedByDeviceID: WhereCoreTestSupport.authorID,
    )
    private static let recordingDeviceID = RecordingDeviceID(
        rawValue: UUID(uuidString: "EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE")!,
    )
    private static func plannedStay() throws -> PlannedStayRecord {
        let stayID = try PlannedStay.ID(rawValue: #require(UUID(
            uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB",
        )))
        return try PlannedStayTestSupport.record(
            stay: PlannedStayTestSupport.stay(id: stayID, region: .france),
            revisionID: #require(UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")),
        )
    }

    /// Seed every persisted domain directly into a store so backup tests don't
    /// depend on the journal or recording controller.
    private static func seed(_ store: SwiftDataStore) async throws {
        try await store.perform {
            try await store.add(sample: sample(at: "2026-03-15T12:00:00-07:00"))
            try await store.write(evidence: evidence, blob: blob)
            try await store.setManualDay(DayPresence(
                date: WhereCoreTestSupport.iso("2026-07-04T00:00:00-07:00"),
                in: WhereCoreTestSupport.calendar(),
                regions: [.newYork],
                changedByDeviceID: WhereCoreTestSupport.authorID,
            ))
            try await store.restoreDismissedIssue(dismissal)
            try await store.restorePlannedStayRecord(plannedStay())
            let profile = RecordingDeviceProfile(
                id: recordingDeviceID,
                systemName: "iPad",
                kind: .tablet,
                registeredAt: dismissal.dismissedAt,
                registrationGenerationID: .initial,
                hardwareModelIdentifier: "iPad13,18",
                nickname: "Travel iPad",
            )
            try await store.addRecordingDeviceProfile(profile)
            try await store.setRecordingDeviceCheckIn(RecordingDeviceCheckIn(
                deviceID: recordingDeviceID,
                revision: 0,
                lastSeenAt: dismissal.dismissedAt,
                status: .recording,
            ))
            try await store.addRecordingDeviceRemoval(RecordingDeviceRemoval(
                id: .init(
                    rawValue: UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!,
                ),
                deviceID: recordingDeviceID,
                removedAt: dismissal.dismissedAt,
                removedByDeviceID: recordingDeviceID,
            ))
        }
    }

    @Test(arguments: [BackupCoordinator.ImportStrategy.merge, .replace])
    func restoredActionsKeepTheirOriginalAuthorsWhenExportedOnAnotherDevice(
        _ strategy: BackupCoordinator.ImportStrategy,
    ) async throws {
        let source = try Self.makeHarness()
        try await Self.seed(source.store)
        let second = RecordingDeviceID(rawValue: UUID())
        let home = try HomeRegionRecord(
            id: UUID(),
            region: nil,
            updatedAt: Date(timeIntervalSince1970: 50),
            changedByDeviceID: second,
        )
        try await source.store.perform {
            try await source.store.restoreHomeRegionRecord(home)
            try await source.store.setPrimaryRegions(
                [PrimaryRegion(region: .ontario, appearance: nil, order: 0)],
                changedBy: second,
            )
        }
        let exported = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: exported.deletingLastPathComponent()) }
        let destination = try Self.makeHarness()
        #expect(try await destination.store.persistedPrimaryRegions().isEmpty)
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: exported,
            strategy: strategy,
        )
        let restored = try await destination.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: restored.deletingLastPathComponent()) }
        let result = try BackupService().readArchive(at: restored)
        let first = WhereCoreTestSupport.authorID
        #expect(result.archive.samples.map(\.assertedByDeviceID) == [first])
        #expect(result.archive.evidence.map(\.addedByDeviceID) == [first])
        #expect(result.archive.manualDays.map(\.changedByDeviceID) == [first])
        #expect(result.archive.dismissedIssues.map(\.dismissedByDeviceID) == [first])
        #expect(result.archive.plannedStayRecords.map(\.changedByDeviceID) == [first])
        #expect(result.archive.homeRegionRecords == [home])
        let imported = result.archive.primaryRegions.filter { $0.region == .ontario }
        #expect(imported.map(\.changedByDeviceID) == [second])
        let newlySavedDefaults = result.archive.primaryRegions.filter { $0.region != .ontario }
        let expectedDefaults: Set<Region> = strategy == .merge ? SwiftDataStore
            .defaultTrackedRegions : []
        #expect(Set(newlySavedDefaults.map(\.region)) == expectedDefaults.subtracting([.ontario]))
        #expect(newlySavedDefaults.allSatisfy { $0.changedByDeviceID == Self.recordingDeviceID })
        #expect(result.blobs[Self.evidence.id] == Self.blob)
    }

    @Test func exportOfUntouchedPickerHasNoAuthoredChoices() async throws {
        let harness = try Self.makeHarness()
        #expect(try await !harness.store.primaryRegions().isEmpty)
        let url = try await harness.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let archive = try BackupService().readArchive(at: url).archive
        #expect(archive.primaryRegions.isEmpty)
        #expect(archive.trackedRegions.isEmpty)
    }

    @Test func exportThenMergeImportReproducesRestorableTables() async throws {
        let source = try Self.makeHarness()
        try await Self.seed(source.store)

        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let summary = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .merge,
        )

        #expect(summary.sampleCount == 1)
        #expect(summary.evidenceCount == 1)
        #expect(summary.manualDayCount == 1)
        #expect(summary.dismissedIssueCount == 1)
        #expect(summary.recordingDeviceCount == 1)
        #expect(summary.recordingDeviceRemovalCount == 1)

        #expect(try await destination.store.allSamples() == source.store.allSamples())
        #expect(try await destination.store.allEvidence() == source.store.allEvidence())
        #expect(try await destination.store.allManualDays() == source.store.allManualDays())
        // Dismissals come back verbatim (id + original timestamp).
        #expect(try await destination.store.allDismissedIssues() == source.store
            .allDismissedIssues())
        #expect(try await destination.store.allDismissedIssues() == [Self.dismissal])
        #expect(try await destination.store.plannedStayRecords() == [Self.plannedStay()])
        #expect(try await destination.store.recordingDeviceProfiles() == source.store
            .recordingDeviceProfiles())
        // Check-ins are live advisory status from a particular installation. A backup cannot
        // safely reproduce that status on another installation.
        #expect(try await destination.store.recordingDeviceCheckIns().isEmpty)
        #expect(try await destination.store.recordingDeviceRemovals() == source.store
            .recordingDeviceRemovals())
        #expect(try await destination.store.evidenceBlob(for: Self.evidence.id) == Self.blob)
        // An import that lands new data runs the post-commit hook once.
        #expect(await destination.didCommit.count == 1)
    }

    @Test func mergeImportKeepsPreexistingRows() async throws {
        let source = try Self.makeHarness()
        try await Self.seed(source.store)
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let preexisting = Self.sample(at: "2026-01-01T09:00:00-08:00")
        try await destination.store.perform { try await destination.store.add(sample: preexisting) }

        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .merge,
        )

        let ids = try await destination.store.allSamples().map(\.id)
        #expect(ids.contains(preexisting.id))
        #expect(ids.count == 2)
    }

    @Test(arguments: [BackupCoordinator.ImportStrategy.merge, .replace])
    func planningBackupPreservesIndependentRevisionsAndHomeTombstones(
        strategy: BackupCoordinator.ImportStrategy,
    ) async throws {
        let source = try Self.makeHarness()
        let active = try PlannedStayTestSupport.record(stay: PlannedStayTestSupport.stay())
        let deleted = try PlannedStayTestSupport.record(stay: PlannedStayTestSupport.stay())
        let deletion = try PlannedStayRecord(
            id: UUID(),
            stayID: deleted.stayID,
            value: nil,
            updatedAt: deleted.updatedAt.addingTimeInterval(1),
            changedByDeviceID: WhereCoreTestSupport.authorID,
        )
        let home = try HomeRegionRecord(
            id: UUID(),
            region: .california,
            updatedAt: deleted.updatedAt,
            changedByDeviceID: WhereCoreTestSupport.authorID,
        )
        let historical = try HomeRegionRecord(
            id: UUID(),
            region: nil,
            updatedAt: home.updatedAt.addingTimeInterval(1),
            changedByDeviceID: WhereCoreTestSupport.authorID,
        )
        try await source.store.perform {
            for record in [active, deleted, deletion] {
                try await source.store.restorePlannedStayRecord(record)
            }
            try await source.store.restoreHomeRegionRecord(home)
            try await source.store.restoreHomeRegionRecord(historical)
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let unrelated = try PlannedStayTestSupport.record(
            stay: PlannedStayTestSupport.stay(region: .ontario),
        )
        try await destination.store.perform {
            try await destination.store.restorePlannedStayRecord(unrelated)
            try await destination.store.restoreHomeRegionRecord(home)
        }
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: strategy,
        )

        let expectedRecords = switch strategy {
            case .merge: [active, deleted, deletion, unrelated]
            case .replace: [active, deleted, deletion]
        }
        #expect(try await Set(destination.store.plannedStayRecords()) == Set(expectedRecords))
        #expect(try await Set(destination.store.homeRegionRecords()) == Set([home, historical]))
        let planning = PlannedStayCoordinator(
            store: destination.store,
            currentDeviceID: WhereCoreTestSupport.authorID,
            now: { Date() },
        )
        let snapshot = try await planning.snapshot()
        #expect(snapshot.homeRegion == nil)
        #expect(snapshot.stays.contains { $0.id == deleted.stayID } == false)
        #expect(snapshot.stays.contains { $0.id == active.stayID })
        #expect(snapshot.stays.contains { $0.id == unrelated.stayID } == (strategy == .merge))
    }

    @Test func replaceImportWipesPreexistingRows() async throws {
        let source = try Self.makeHarness()
        try await Self.seed(source.store)
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let previouslyRemovedDeviceID = RecordingDeviceID(rawValue: UUID())
        try await destination.store.perform {
            try await destination.store.add(sample: Self.sample(at: "2026-01-01T09:00:00-08:00"))
            try await destination.store.setManualDay(DayPresence(
                date: WhereCoreTestSupport.iso("2026-02-02T00:00:00-08:00"),
                in: WhereCoreTestSupport.calendar(),
                regions: [.ontario],
                changedByDeviceID: WhereCoreTestSupport.authorID,
            ))
            // A preexisting dismissal that the file doesn't contain must be wiped
            // by `.replace` so synced user data mirrors the file.
            try await destination.store.restoreDismissedIssue(DismissedIssue(
                id: .missingDays(start: CalendarDay(year: 2026, month: 1, day: 2)),
                dismissedAt: Date(timeIntervalSince1970: 1),
                dismissedByDeviceID: WhereCoreTestSupport.authorID,
            ))
            try await destination.store.addRecordingDeviceRemoval(RecordingDeviceRemoval(
                id: .init(rawValue: UUID()),
                deviceID: previouslyRemovedDeviceID,
                removedAt: Date(timeIntervalSinceReferenceDate: 500),
                removedByDeviceID: Self.recordingDeviceID,
            ))
        }

        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .replace,
        )

        #expect(try await destination.store.allSamples() == source.store.allSamples())
        #expect(try await destination.store.allManualDays() == source.store.allManualDays())
        #expect(try await destination.store.allDismissedIssues() == source.store
            .allDismissedIssues())
        #expect(try await destination.store.allDismissedIssues() == [Self.dismissal])
        #expect(try await Set(destination.store.recordingDeviceRemovals().map(\.deviceID)) == [
            Self.recordingDeviceID,
            previouslyRemovedDeviceID,
        ])
    }

    @Test func replaceImportRestoresTheArchivesTrackedRegions() async throws {
        let source = try Self.makeHarness()
        let texas = try #require(Region(rawValue: "us-TX"))
        try await source.store.perform {
            try await source.store.setTrackedRegion(
                true,
                region: .california,
                changedBy: WhereCoreTestSupport.authorID,
            )
            try await source.store.setTrackedRegion(
                true,
                region: texas,
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let summary = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .replace,
        )

        #expect(summary.trackedRegionCount == 2)
        #expect(try await destination.store.trackedRegions() == [.california, texas])
    }

    @Test func importRestoresPickedRegionAppearance() async throws {
        let source = try Self.makeHarness()
        let caLook = RegionAppearance(color: .orange, emoji: "🌴", symbolName: .sunMaxFill)
        try await source.store.perform {
            try await source.store.setPrimaryRegions([
                PrimaryRegion(
                    region: .california,
                    appearance: caLook,
                    order: 0,
                ),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .replace,
        )

        let restored = try await destination.store.primaryRegions()
        #expect(restored.map(\.region) == [.california])
        #expect(restored.first?.appearance == caLook)
    }

    @Test func mergeImportKeepsCustomizedLookWhenArchiveAppearanceIsNil() async throws {
        // The device customized California; the archive tracks it with no picked
        // look. A merge must not clobber the device's look with the archive's nil.
        let caLook = RegionAppearance(color: .orange, emoji: "🌴", symbolName: .sunMaxFill)
        let source = try Self.makeHarness()
        try await source.store.perform {
            try await source.store.setPrimaryRegions([
                PrimaryRegion(
                    region: .california,
                    appearance: nil,
                    order: 0,
                ),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        try await destination.store.perform {
            try await destination.store.setPrimaryRegions([
                PrimaryRegion(
                    region: .california,
                    appearance: caLook,
                    order: 0,
                ),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .merge,
        )

        let restored = try await destination.store.primaryRegions()
        #expect(restored.map(\.region) == [.california])
        #expect(restored.first?.appearance == caLook)
    }

    @Test func mergeImportOverwritesLookWhenArchiveHasAppearanceAndAppendsNewRegions() async throws {
        let texas = try #require(Region(rawValue: "us-TX"))
        let archiveCALook = RegionAppearance(
            color: .indigo,
            emoji: "🌉",
            symbolName: .building2Fill,
        )
        let txLook = RegionAppearance(color: .red, emoji: "🤠", symbolName: .starFill)
        let source = try Self.makeHarness()
        try await source.store.perform {
            try await source.store.setPrimaryRegions([
                PrimaryRegion(
                    region: .california,
                    appearance: archiveCALook,
                    order: 0,
                ),
                PrimaryRegion(
                    region: texas,
                    appearance: txLook,
                    order: 1,
                ),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let deviceCALook = RegionAppearance(color: .orange, emoji: "🌴", symbolName: .sunMaxFill)
        try await destination.store.perform {
            try await destination.store.setPrimaryRegions([
                PrimaryRegion(
                    region: .california,
                    appearance: deviceCALook,
                    order: 0,
                ),
            ], changedBy: WhereCoreTestSupport.authorID)
        }
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .merge,
        )

        let restored = try await destination.store.primaryRegions()
        // Existing region stays first; archive's look wins on overlap; the
        // archive-only region is appended with its look.
        #expect(restored.map(\.region) == [.california, texas])
        #expect(restored.first?.appearance == archiveCALook)
        #expect(restored.last?.appearance == txLook)
    }

    @Test func mergeImportUnionsTrackedRegionsWithTheExisting() async throws {
        let source = try Self.makeHarness()
        let texas = try #require(Region(rawValue: "us-TX"))
        try await source.store.perform {
            try await source.store.setTrackedRegion(
                true,
                region: texas,
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        try await destination.store.perform {
            try await destination.store.setTrackedRegion(
                true,
                region: .california,
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .merge,
        )

        // Merge unions the archive's set into the device's existing selection.
        #expect(try await destination.store.trackedRegions() == [.california, texas])
    }

    /// Regression guard: an import rewrites day data, so the coordinator must
    /// invoke its commit hook once new data lands — the composition root
    /// wires that hook to the badge / notification / widget reconcile, so
    /// skipping it leaves the home-screen badge and issues alert stuck at their
    /// pre-import values (the "badge stuck at 157 after replace import" bug).
    /// The end-to-end badge recount is asserted in `WhereServicesTests`.
    @Test func replaceImportInvokesTheCommitHook() async throws {
        let source = try Self.makeHarness()
        try await Self.seed(source.store)
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        #expect(await destination.didCommit.count == 0)

        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .replace,
        )

        #expect(await destination.didCommit.count == 1)
    }

    @Test func committedCleanupFailureBlocksReimportUntilCleanupRetrySucceeds() async throws {
        let source = try Self.makeHarness()
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = try SwiftDataStore.inMemory()
        let cleanup = CleanupSpy()
        let coordinator = BackupCoordinator(
            store: store,
            currentDeviceID: Self.recordingDeviceID,
            now: { Date(timeIntervalSinceReferenceDate: 1000) },
            importLifecycle: .init(
                prepare: { _ in },
                didCommit: { _ in try await cleanup.run() },
                didRollBack: { _ in },
            ),
            importRecoveryPersistence: NoopBackupImportRecoveryPersistence(),
        )

        let committedError = await #expect(
            throws: BackupCoordinator.CommittedImportCleanupError.self,
        ) {
            try await coordinator.importAndAcknowledgeBackup(from: url, strategy: .merge)
        }
        let summary = try #require(committedError?.summary)
        #expect(try await coordinator.importRecoveryState() == .cleanupRequired(summary))

        let recoveryError = await #expect(
            throws: BackupCoordinator.ImportRecoveryRequiredError.self,
        ) {
            try await coordinator.importAndAcknowledgeBackup(from: url, strategy: .merge)
        }
        #expect(recoveryError?.summary == summary)
        #expect(await cleanup.count == 1)

        await #expect(throws: BackupCoordinator.CommittedImportCleanupError.self) {
            try await coordinator.retryImportCleanup()
        }
        #expect(try await coordinator.importRecoveryState() == .cleanupRequired(summary))
        #expect(await cleanup.count == 2)

        await cleanup.allowSuccess()
        try await coordinator.retryImportCleanup()

        #expect(
            try await coordinator.importRecoveryState()
                == .onboardingAcknowledgementRequired(summary),
        )
        try await coordinator.acknowledgeOnboardingImport()
        #expect(try await coordinator.importRecoveryState() == .ready)
        #expect(await cleanup.count == 3)
    }

    @Test func recreatedCoordinatorHydratesAndGatesCommittedCleanup() async throws {
        let source = try Self.makeHarness()
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = try SwiftDataStore.inMemory()
        let cleanup = CleanupSpy()
        let persistence = RecoveryPersistenceSpy()
        func makeCoordinator() -> BackupCoordinator {
            BackupCoordinator(
                store: store,
                currentDeviceID: Self.recordingDeviceID,
                now: { Date(timeIntervalSinceReferenceDate: 1000) },
                importLifecycle: .init(
                    prepare: { _ in },
                    didCommit: { _ in try await cleanup.run() },
                    didRollBack: { _ in },
                ),
                importRecoveryPersistence: persistence,
            )
        }

        let first = makeCoordinator()
        let committedError = await #expect(
            throws: BackupCoordinator.CommittedImportCleanupError.self,
        ) {
            try await first.importAndAcknowledgeBackup(from: url, strategy: .merge)
        }
        let summary = try #require(committedError?.summary)

        let recreated = makeCoordinator()
        #expect(try await recreated.importRecoveryState() == .cleanupRequired(summary))
        await #expect(throws: BackupCoordinator.ImportRecoveryRequiredError.self) {
            try await recreated.importAndAcknowledgeBackup(from: url, strategy: .replace)
        }

        await cleanup.allowSuccess()
        try await recreated.retryImportCleanup()

        #expect(
            try await recreated.importRecoveryState()
                == .onboardingAcknowledgementRequired(summary),
        )
        try await recreated.acknowledgeOnboardingImport()
        #expect(try await recreated.importRecoveryState() == .ready)
        #expect(await persistence.recovery == nil)
    }

    @Test func concurrentImportCannotPassReadyWhileTheFirstImportFinishesCleanup() async throws {
        let source = try Self.makeHarness()
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let secondSample = Self.sample(at: "2026-08-03T10:00:00-07:00")
        let secondURL = try BackupService().makeArchiveFile(
            samples: [secondSample],
            evidence: [],
            manualDays: [],
            recordingDeviceProfiles: [],
            recordingDeviceRemovals: [],
            plannedStayRecords: [],
            homeRegionRecords: [],
            sampleAttributionRevisions: [],
            blobs: [:],
        )
        defer { try? FileManager.default.removeItem(at: secondURL.deletingLastPathComponent()) }

        let prepare = HookSpy()
        let (didCommitStarted, didCommitStartedContinuation) = AsyncStream.makeStream(of: Void.self)
        let (releaseDidCommit, releaseDidCommitContinuation) = AsyncStream.makeStream(of: Void.self)
        let destinationStore = try SwiftDataStore.inMemory()
        let coordinator = BackupCoordinator(
            store: destinationStore,
            currentDeviceID: Self.recordingDeviceID,
            now: { Date(timeIntervalSinceReferenceDate: 1000) },
            importLifecycle: .init(
                prepare: { _ in await prepare.run() },
                didCommit: { _ in
                    didCommitStartedContinuation.yield()
                    for await _ in releaseDidCommit {
                        break
                    }
                    throw CleanupFailure()
                },
                didRollBack: { _ in },
            ),
            importRecoveryPersistence: NoopBackupImportRecoveryPersistence(),
        )
        let firstImport = Task {
            do {
                _ = try await coordinator.importAndAcknowledgeBackup(from: url, strategy: .merge)
                return false
            } catch is BackupCoordinator.CommittedImportCleanupError {
                return true
            } catch {
                return false
            }
        }
        var didCommitStartedIterator = didCommitStarted.makeAsyncIterator()
        _ = await didCommitStartedIterator.next()

        let secondError = await #expect(
            throws: BackupCoordinator.ImportRecoveryRequiredError.self,
        ) {
            try await coordinator.importAndAcknowledgeBackup(from: secondURL, strategy: .merge)
        }
        #expect(secondError?.summary.sampleCount == 0)
        #expect(await prepare.count == 1)
        #expect(try await destinationStore.allSamples().isEmpty)

        releaseDidCommitContinuation.yield()
        releaseDidCommitContinuation.finish()
        #expect(await firstImport.value)
        switch try await coordinator.importRecoveryState() {
            case .cleanupRequired:
                break
            case .ready, .onboardingAcknowledgementRequired:
                Issue.record("The first committed import must retain its cleanup recovery gate.")
        }
    }

    /// The coordinator owns the export staging directory's lifecycle: starting a
    /// new export purges the previous one, so at most one archive sits on disk.
    @Test func exportPurgesThePreviousExportDirectory() async throws {
        let harness = try Self.makeHarness()
        try await Self.seed(harness.store)

        let first = try await harness.coordinator.exportBackup()
        let firstDirectory = first.deletingLastPathComponent()
        #expect(FileManager.default.fileExists(atPath: first.path))

        let second = try await harness.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: second.deletingLastPathComponent()) }

        #expect(!FileManager.default.fileExists(atPath: firstDirectory.path))
        #expect(FileManager.default.fileExists(atPath: second.path))
    }

    @Test func discardExportDeletesTheExportDirectory() async throws {
        let harness = try Self.makeHarness()
        try await Self.seed(harness.store)

        let url = try await harness.coordinator.exportBackup()
        let directory = url.deletingLastPathComponent()
        #expect(FileManager.default.fileExists(atPath: url.path))

        await harness.coordinator.discardExport()
        #expect(!FileManager.default.fileExists(atPath: directory.path))

        // Idempotent: a second discard (nothing left to reclaim) is a no-op.
        await harness.coordinator.discardExport()
    }

    @Test func exportReportsProgressUpToCompletion() async throws {
        let source = try Self.makeHarness()
        try await Self.seed(source.store)

        let recorder = ProgressRecorder()
        let url = try await source.coordinator.exportBackup { fraction in
            recorder.record(fraction)
        }
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let fractions = recorder.fractions
        #expect(!fractions.isEmpty)
        #expect(fractions.allSatisfy { $0 > 0 && $0 <= 1 })
        #expect(fractions.last == 1)
    }

    @Test func importProgressCountsArchiveRowsIncludingThePrimaryRegionBatch() async throws {
        let source = try Self.makeHarness()
        try await Self.seed(source.store)
        try await source.store.perform {
            try await source.store.setPrimaryRegions([
                PrimaryRegion(region: .california, appearance: nil, order: 0),
                PrimaryRegion(region: .newYork, appearance: nil, order: 1),
            ], changedBy: Self.recordingDeviceID)
        }
        let url = try await source.coordinator.exportBackup()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let destination = try Self.makeHarness()
        let recorder = ProgressRecorder()
        _ = try await destination.coordinator
            .importAndAcknowledgeBackup(from: url, strategy: .replace) { fraction in
                recorder.record(fraction)
            }

        // Seven individual rows and two primary regions written as one batch.
        let expected = (1 ... 7).map { Double($0) / 9 } + [1]
        #expect(recorder.fractions == expected)
    }

    @Test func emptyImportReportsRecordCompletion() async throws {
        let url = try BackupService().makeArchiveFile(
            samples: [],
            evidence: [],
            manualDays: [],
            recordingDeviceProfiles: [],
            recordingDeviceRemovals: [],
            plannedStayRecords: [],
            homeRegionRecords: [],
            sampleAttributionRevisions: [],
            blobs: [:],
        )
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let destination = try Self.makeHarness()
        let recorder = ProgressRecorder()

        _ = try await destination.coordinator.importAndAcknowledgeBackup(
            from: url,
            strategy: .merge,
        ) { recorder.record($0) }

        #expect(recorder.fractions == [1])
    }

    private final class ProgressRecorder: @unchecked Sendable {
        private let lock = NSLock()
        private var values: [Double] = []
        func record(_ value: Double) {
            lock.withLock { values.append(value) }
        }

        var fractions: [Double] {
            lock.withLock { values }
        }
    }

    private static func sample(at isoString: String) -> LocationSample {
        LocationSample(
            id: UUID(),
            timestamp: WhereCoreTestSupport.iso(isoString),
            coordinate: Coordinate(latitude: 37.7749, longitude: -122.4194),
            horizontalAccuracy: 5,
            source: .manual,
            assertedByDeviceID: WhereCoreTestSupport.authorID,
        )
    }
}
