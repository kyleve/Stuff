import Foundation
import SwiftData

/// The complete schema at aff98d4b1, before per-record minimums. Keep this frozen so the
/// migration test opens a real older file instead of inserting nil into the current schema.
enum PreVersionedStore {
    static func seed(at url: URL, regionID: String, author: UUID) throws {
        let schema = Schema([
            SDBackupImportReceipt.self,
            SDWhereDataGeneration.self,
            SDLocationSample.self,
            SDSampleAttributionRevision.self,
            SDEvidence.self,
            SDManualDay.self,
            SDDismissedIssue.self,
            SDTrackedRegion.self,
            SDPlannedStay.self,
            SDHomeRegion.self,
            SDRecordingDeviceProfile.self,
            SDRecordingDeviceCheckIn.self,
            SDRecordingDeviceRemoval.self,
        ])
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        let row = SDTrackedRegion()
        row.regionID = regionID
        row.changedByDeviceID = author
        context.insert(row)
        try context.save()
    }

    @Model
    final class SDBackupImportReceipt {
        var id: UUID?
        var installationID: UUID?
        var generationID: UUID?

        init() {}
    }

    @Model
    final class SDWhereDataGeneration {
        var id: UUID?
        var parentID: UUID?
        var parentIDs: [UUID]?
        var revision: Int64?
        var changedAt: Date?
        var changedByDeviceID: UUID?
        var reasonRaw: String?

        init() {}
    }

    @Model
    final class SDLocationSample {
        var generationID: UUID?
        var id: UUID?
        var timestamp: Date?
        var latitude: Double?
        var longitude: Double?
        var horizontalAccuracy: Double?
        var sourceRaw: String?
        var evidenceId: UUID?
        var evidenceKindRaw: String?
        var recordingDeviceID: UUID?
        var assertedByDeviceID: UUID?
        var motionPresent: Bool?
        var speedMetersPerSecond: Double?
        var speedAccuracyMetersPerSecond: Double?
        var altitudeMeters: Double?
        var altitudeAccuracyMeters: Double?

        init() {}
    }

    @Model
    final class SDSampleAttributionRevision {
        var generationID: UUID?
        var id: UUID?
        var sampleID: UUID?
        var updatedAt: Date?
        var changedByDeviceID: UUID?
        var replacementRegionIDs: [String]?

        init() {}
    }

    @Model
    final class SDEvidence {
        var generationID: UUID?
        var id: UUID?
        var kindRaw: String?
        var otherLabel: String?
        var capturedAt: Date?
        var addedByDeviceID: UUID?
        var note: String?
        var regionRaw: String?
        var contentTypeDiscriminator: String?
        var contentTypeOtherLabel: String?
        @Attribute(.externalStorage) var blob: Data?

        init() {}
    }

    @Model
    final class SDManualDay {
        var generationID: UUID?
        var dayKey: String?
        var changedByDeviceID: UUID?
        var isAuthoritative: Bool = false
        var regionRaws: [String] = []
        var note: String?
        var auditRecordedAt: Date?
        var auditLatitude: Double?
        var auditLongitude: Double?
        var auditAccuracy: Double?
        var auditLocationTimestamp: Date?

        init() {}
    }

    @Model
    final class SDDismissedIssue {
        var generationID: UUID?
        var key: String?
        var dismissedAt: Date?
        var dismissedByDeviceID: UUID?

        init() {}
    }

    @Model
    final class SDTrackedRegion {
        var changedByDeviceID: UUID?
        var generationID: UUID?
        var regionID: String?
        var colorRaw: String?
        var emoji: String?
        var symbolName: String?
        var orderIndex: Int?

        init() {}
    }

    @Model
    final class SDPlannedStay {
        var generationID: UUID?
        var id: UUID?
        var stayID: UUID?
        var regionID: String?
        var arrivalEarliestDayKey: String?
        var arrivalLatestDayKey: String?
        var departureEarliestDayKey: String?
        var departureLatestDayKey: String?
        var updatedAt: Date?
        var changedByDeviceID: UUID?

        init() {}
    }

    @Model
    final class SDHomeRegion {
        var generationID: UUID?
        var id: UUID?
        var regionID: String?
        var updatedAt: Date?
        var changedByDeviceID: UUID?

        init() {}
    }

    @Model
    final class SDRecordingDeviceProfile {
        var id: UUID?
        var systemName: String?
        var nickname: String?
        var hardwareModelIdentifier: String?
        var kindRaw: String?
        var kindDetail: String?
        var registeredAt: Date?
        var registrationGenerationID: UUID?

        init() {}
    }

    @Model
    final class SDRecordingDeviceCheckIn {
        var generationID: UUID?
        var deviceID: UUID?
        var revision: Int64?
        var lastSeenAt: Date?
        var statusRaw: String?

        init() {}
    }

    @Model
    final class SDRecordingDeviceRemoval {
        var generationID: UUID?
        var id: UUID?
        var deviceID: UUID?
        var removedAt: Date?
        var removedByDeviceID: UUID?

        init() {}
    }
}
