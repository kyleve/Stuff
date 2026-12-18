import Foundation
import RegionKit
import SwiftData
import Testing
@_spi(Testing) @testable import WhereCore

extension SwiftDataStoreTests {
    private var compatibilityRecords: [any StoreRecord] {
        [
            SDBackupImportReceipt(),
            SDWhereDataGeneration(),
            SDLocationSample(),
            SDSampleAttributionRevision(),
            SDEvidence(),
            SDManualDay(),
            SDDismissedIssue(),
            SDTrackedRegion(),
            SDPlannedStay(),
            SDHomeRegion(),
            SDRecordingDeviceProfile(),
            SDRecordingDeviceCheckIn(),
            SDRecordingDeviceRemoval(),
        ]
    }

    @Test func everyRegisteredRecordChecksItsMinimum() throws {
        let records = compatibilityRecords
        let registered = SwiftDataStore.inspectorModelTypes.map(ObjectIdentifier.init)
        #expect(Set(registered) == Set(records.map { ObjectIdentifier(type(of: $0)) }))

        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        func checkPredicate<Record: StoreRecord>(_ record: Record) throws {
            let context = ModelContext(container)
            context.insert(record)
            let descriptor = FetchDescriptor<Record>(predicate: Record.unsupportedRows)
            for raw: Int? in [nil, 6, 0, -1, 7, Int.max] {
                record.minimumDataVersion = raw
                try context.save()
                let hits = try ModelContext(container).fetch(descriptor)
                #expect(hits.count == (raw == nil || raw == 6 ? 0 : 1))
            }
        }

        for record in records {
            #expect(record.minimumDataVersion == nil)
            #expect(try record.checkedMinimum().rawValue == 6)
            record.minimumDataVersion = 5
            #expect(try record.checkedMinimum().rawValue == 5)
            record.minimumDataVersion = Int.max
            #expect(throws: StoreRecordCompatibilityError
                .requiresUpdate(.init(rawValue: Int.max)))
            {
                try record.checkedMinimum()
            }
            for invalid in [0, -1] {
                record.minimumDataVersion = invalid
                #expect(throws: StoreRecordCompatibilityError.invalidMinimum) {
                    try record.checkedMinimum()
                }
            }
            try checkPredicate(record)
        }
    }

    @Test func inspectionChecksEveryRegisteredFamilyBeforeDecoding() async throws {
        // Give each family its own store so no earlier rejection can hide a skipped family.
        // These rows lack their ordinary payload, including the date key of a manual day.
        for row in compatibilityRecords {
            let container = try SwiftDataStore.makeContainer(storage: .inMemory)
            let store = SwiftDataStore(modelContainer: container)
            let writer = ModelContext(container)
            writer.insert(row)
            row.minimumDataVersion = 7
            try writer.save()
            await #expect(throws: futureRecord, "\(type(of: row))") {
                try await store.inspectCompatibility()
            }
            row.minimumDataVersion = 0
            try writer.save()
            await #expect(
                throws: StoreRecordCompatibilityError.invalidMinimum,
                "\(type(of: row))",
            ) {
                try await store.inspectCompatibility()
            }
        }
    }

    @Test func inspectionNeedsAnIndependentSnapshot() async throws {
        let store = try SwiftDataStore.inMemory()
        await #expect(throws: StoreRecordCompatibilityError.uncheckedRecord) {
            try await store.readSnapshot { try await store.inspectCompatibility() }
        }
        await #expect(throws: StoreRecordCompatibilityError.uncheckedRecord) {
            try await store.perform {
                try await store.addBackupImportReceipt(
                    id: UUID(),
                    installationID: WhereCoreTestSupport.authorID,
                )
                return try await store.inspectCompatibility()
            }
        }
        let snapshot = try await store.inspectCompatibility()
        #expect(snapshot.openingID == store.openingID)
        #expect(snapshot.generationID == .initial)
    }

    @Test func inspectionResolvesGenerationBeforeClassifyingScopedRows() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let writer = ModelContext(container)
        let legacy = SDManualDay()
        legacy.minimumDataVersion = 7
        writer.insert(legacy)
        let incomplete = SDWhereDataGeneration()
        writer.insert(incomplete)
        try writer.save()
        await #expect(throws: RecordingPersistenceError.incompleteDataGenerationHistory) {
            try await store.inspectCompatibility()
        }
        writer.delete(incomplete)
        let resets = [100, 200].map { time in
            WhereDataGeneration(
                id: .init(rawValue: UUID()),
                parentIDs: [.initial],
                revision: 1,
                changedAt: Date(timeIntervalSinceReferenceDate: TimeInterval(time)),
                changedByDeviceID: WhereCoreTestSupport.authorID,
                reason: .accountReset,
            )
        }
        for reset in resets {
            writer.insert(SDWhereDataGeneration(value: reset))
            let retired = SDManualDay()
            retired.generationID = reset.id.rawValue
            retired.minimumDataVersion = 7
            writer.insert(retired)
        }
        try writer.save()
        let current = try WhereDataGeneration.resolve(in: resets).current.id
        #expect(try await store.inspectCompatibility().generationID == current)

        // Only the synthetic generation is active. A compatible duplicate cannot mask its peer.
        let day = DayPresence(
            day: CalendarDay(year: 2025, month: 1, day: 1),
            regions: [.newYork],
            changedByDeviceID: WhereCoreTestSupport.authorID,
        )
        writer.insert(SDManualDay(value: day, generationID: current))
        let newer = SDManualDay(value: day, generationID: current)
        newer.minimumDataVersion = 7
        writer.insert(newer)
        try writer.save()
        await #expect(throws: futureRecord) { try await store.inspectCompatibility() }
    }

    @Test func opensPreVersionedStoreWithoutBackfill() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            do { try FileManager.default.removeItem(at: directory) }
            catch { Issue.record(error) }
        }
        let url = directory.appending(path: "Where.store")
        let author = WhereCoreTestSupport.authorID
        try PreVersionedStore.seed(
            at: url,
            regionID: Region.newYork.rawValue,
            author: author.rawValue,
        )

        let schema = Schema(SwiftDataStore.inspectorModelTypes)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let store = SwiftDataStore(modelContainer: container)
        #expect(try await store.inspectCompatibility().generationID == .initial)
        #expect(try await store.trackedRegions() == [.newYork])
        let rows = FetchDescriptor<SDTrackedRegion>()
        let original = try #require(ModelContext(container).fetch(rows).first)
        #expect(original.minimumDataVersion == nil)
        #expect(original.changedByDeviceID == author.rawValue)
        try await store.perform {
            try await store.setPrimaryRegions([
                PrimaryRegion(region: .newYork, appearance: nil, order: 1),
            ], changedBy: author)
        }
        let updated = try #require(ModelContext(container).fetch(rows).first)
        #expect(updated.minimumDataVersion == 6)
        #expect(updated.orderIndex == 1)
        #expect(updated.changedByDeviceID == author.rawValue)
    }

    private var futureRecord: StoreRecordCompatibilityError {
        .requiresUpdate(.init(rawValue: 7))
    }

    @Test func staleRegionDraftCannotDeleteAnUnseenNewerRow() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let author = WhereCoreTestSupport.authorID
        let original = RegionAppearance(color: .indigo, emoji: "🚕", symbolName: .starFill)
        let edited = RegionAppearance(color: .orange, emoji: "🚕", symbolName: .starFill)
        try await store.perform {
            try await store.setPrimaryRegions([
                .init(region: .newYork, appearance: original, order: 0),
            ], changedBy: author)
        }
        let draft = try await store.persistedPrimaryRegions()
        let selection = try #require(draft.first)
        let sibling = ModelContext(container)
        let france = SDTrackedRegion(
            regionID: Region.france.rawValue,
            generationID: .initial,
            changedBy: author,
        )
        france.minimumDataVersion = 7
        sibling.insert(france)
        try sibling.save()
        await #expect(throws: futureRecord) { try await store.hasSavedPrimaryRegions() }
        await #expect(throws: futureRecord) { try await store.persistedPrimaryRegions() }
        await #expect(throws: futureRecord) {
            try await store.perform {
                try await store.setPrimaryRegions([
                    .init(region: selection.region, appearance: edited, order: 0),
                ], changedBy: author)
            }
        }
        let rows = try ModelContext(container).fetch(FetchDescriptor<SDTrackedRegion>())
        #expect(rows.count == 2)
        let saved = try #require(rows.first { $0.regionID == Region.newYork.rawValue })
        #expect(saved.minimumDataVersion == 6)
        #expect(saved.appearanceValue == original)
        #expect(rows.first { $0.regionID == Region.france.rawValue }?.minimumDataVersion == 7)
    }

    @Test func filteredReadsAndCaughtNestedFailuresCannotHideNewerData() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let sibling = ModelContext(container)
        let row = SDManualDay()
        // An unrecognized shape may no longer populate the field used by the date predicate.
        row.minimumDataVersion = 7
        sibling.insert(row)
        try sibling.save()
        let date = CalendarDay(year: 2026, month: 12, day: 18)
        await #expect(throws: futureRecord) { try await store.manualDays(in: date ... date) }
        await #expect(throws: futureRecord) {
            try await store.perform {
                try await store.addBackupImportReceipt(
                    id: UUID(),
                    installationID: WhereCoreTestSupport.authorID,
                )
                do {
                    try await store.perform { try await store.clearManualDay(date) }
                    Issue.record("The nested write should have rejected the newer day")
                } catch let error as StoreRecordCompatibilityError {
                    #expect(error == futureRecord)
                }
            }
        }
        let check = ModelContext(container)
        #expect(try check.fetch(FetchDescriptor<SDBackupImportReceipt>()).isEmpty)
        #expect(try check.fetch(FetchDescriptor<SDManualDay>()).first?.minimumDataVersion == 7)
    }

    @Test func supersededRowsStayInertButRemovalsApplyAcrossGenerations() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        _ = try await store.perform {
            try await store.rotateDataGeneration(
                reason: .accountReset,
                changedBy: WhereCoreTestSupport.authorID,
                at: .now,
            )
        }
        let other = ModelContext(container)
        let old = SDManualDay()
        old.minimumDataVersion = 7
        other.insert(old)
        let removal = SDRecordingDeviceRemoval()
        removal.generationID = WhereDataGenerationID.initial.rawValue
        removal.minimumDataVersion = 7
        other.insert(removal)
        try other.save()
        #expect(try await store.allManualDays().isEmpty)
        await #expect(throws: futureRecord) { try await store.recordingDeviceRemovals() }
        await #expect(throws: futureRecord) { try await store.inspectCompatibility() }
    }

    @Test func incompatibleEvidenceCannotBeReadOverwrittenOrDeleted() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let sibling = ModelContext(container)
        let id = UUID()
        let row = SDEvidence()
        row.id = id
        row.blob = Data([1])
        row.minimumDataVersion = 7
        sibling.insert(row)
        try sibling.save()
        await #expect(throws: futureRecord) { try await store.evidenceBlob(for: id) }
        await #expect(throws: futureRecord) {
            try await store.perform { try await store.write(blob: Data([2]), for: id) }
        }
        await #expect(throws: futureRecord) {
            try await store.perform { try await store.delete(for: id) }
        }
        let fresh = ModelContext(container)
        let saved = try #require(fresh.fetch(FetchDescriptor<SDEvidence>()).first)
        #expect(saved.blob == Data([1]))
        #expect(saved.minimumDataVersion == 7)
    }

    @Test func caughtNestedErrorCannotCommitEarlierDeletes() async throws {
        let store = try SwiftDataStore.inMemory()
        let author = WhereCoreTestSupport.authorID
        let saved = PrimaryRegion(region: .newYork, appearance: nil, order: 0)
        try await store.perform { try await store.setPrimaryRegions([saved], changedBy: author) }
        await #expect(throws: ActionAttributionError.missingAuthor) {
            try await store.perform {
                do {
                    try await store.perform {
                        try await store.setPrimaryRegions([], changedBy: author)
                        try await store.setPrimaryRegions([saved])
                    }
                    Issue.record("An unattributed region must be rejected")
                } catch ActionAttributionError.missingAuthor {
                    // The caller handled the failure after a successful deletion.
                }
            }
        }
        #expect(try await store.trackedRegions() == [.newYork])
    }

    @Test func futureCommitBeforeSave() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let author = WhereCoreTestSupport.authorID
        await #expect(throws: WhereStoreReadConflictError.changedDuringTransaction) {
            try await store.perform {
                try await store.addBackupImportReceipt(id: UUID(), installationID: author)
                let other = ModelContext(container)
                let row = SDBackupImportReceipt()
                row.minimumDataVersion = 7
                other.insert(row)
                try other.save()
            }
        }
        let rows = try ModelContext(container).fetch(FetchDescriptor<SDBackupImportReceipt>())
        #expect(rows.map(\.minimumDataVersion) == [7])
        await #expect(throws: futureRecord) {
            try await store.backupImportReceipt(id: UUID(), installationID: author)
        }
    }

    @Test func futureGenerationAndInvalidReceiptFailBeforeDecoding() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let sibling = ModelContext(container)
        let receipt = SDBackupImportReceipt()
        receipt.minimumDataVersion = 0
        sibling.insert(receipt)
        try sibling.save()
        await #expect(throws: StoreRecordCompatibilityError.invalidMinimum) {
            try await store.backupImportReceipt(
                id: UUID(),
                installationID: WhereCoreTestSupport.authorID,
            )
        }
        let future = SDWhereDataGeneration()
        future.minimumDataVersion = 7
        sibling.insert(future)
        try sibling.save()
        await #expect(throws: futureRecord) { try await store.dataGeneration() }
        await #expect(throws: futureRecord) {
            try await store.perform { try await store.allManualDays() }
        }
    }

    @Test func rotationCannotClearFutureNickname() async throws {
        let container = try SwiftDataStore.makeContainer(storage: .inMemory)
        let store = SwiftDataStore(modelContainer: container)
        let sibling = ModelContext(container)
        let profile = SDRecordingDeviceProfile()
        profile.nickname = "Original"
        profile.minimumDataVersion = 7
        sibling.insert(profile)
        sibling.insert(SDTrackedRegion(
            regionID: Region.newYork.rawValue,
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        try sibling.save()
        await #expect(throws: futureRecord) {
            try await store.perform {
                try await store.rotateDataGeneration(
                    reason: .accountReset,
                    changedBy: WhereCoreTestSupport.authorID,
                    at: .now,
                )
            }
        }
        let raw = ModelContext(container)
        #expect(try raw.fetch(FetchDescriptor<SDRecordingDeviceProfile>()).first?
            .nickname == "Original")
        #expect(try raw.fetch(FetchDescriptor<SDTrackedRegion>()).count == 1)
        #expect(try raw.fetch(FetchDescriptor<SDWhereDataGeneration>()).isEmpty)
    }
}
