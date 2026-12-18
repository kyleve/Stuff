import Foundation
import RegionKit
import SwiftData
import Testing
@_spi(Testing) @testable import WhereCore

extension SwiftDataStoreTests {
    @Test func everyRegisteredRecordChecksItsMinimum() throws {
        let records: [any StoreRecord] = [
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
        let registered = SwiftDataStore.inspectorModelTypes.map(ObjectIdentifier.init)
        #expect(Set(registered) == Set(records.map { ObjectIdentifier(type(of: $0)) }))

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
        }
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
        #expect(updated.orderIndex == 1)
        #expect(updated.changedByDeviceID == author.rawValue)
    }
}
