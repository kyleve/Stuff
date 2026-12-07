import Foundation
import RegionKit
import Testing
import WhereCore

/// A complete recorded cruise window in a minimal backup. Device metadata and
/// geography are invented; callback timing, accuracy, and coordinates come from
/// the transformed recording. No external archive or configuration is required.
enum RecordedFlightArchiveFixture {
    static let day = CalendarDay(year: 2020, month: 5, day: 1)

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    /// Five independently witnessed cruise fixes cross the middle band. Ground
    /// observations stay in the departure and arrival regions. These bands do
    /// not represent the real countries or states on the original route.
    struct Regions: RegionAttributing {
        let loadedRegions: [Region] = [.california, .newYork, .ontario]

        func region(at coordinate: Coordinate) -> Region {
            if coordinate.longitude > -40 {
                return .california
            }
            if (-64 ... -61).contains(coordinate.longitude) {
                return .ontario
            }
            return .newYork
        }

        func distanceToBoundary(of _: Region, from _: Coordinate) -> Double? {
            nil
        }
    }

    static func makeArchiveFile(
        fixture: RecordedFlightFixture,
        revisions: [SampleAttributionRevision],
    ) throws -> URL {
        let samples = fixture.samples
        let first = try #require(samples.min { $0.timestamp < $1.timestamp })
        let deviceID = try #require(first.recordingDeviceID)
        let regions = Regions().loadedRegions
        let profile = RecordingDeviceProfile(
            id: deviceID,
            systemName: "Recorded fixture phone",
            kind: .phone,
            registeredAt: first.timestamp,
            registrationGenerationID: .initial,
            hardwareModelIdentifier: "Fixture1,1",
        )
        return try BackupService().makeArchiveFile(
            samples: samples,
            evidence: [],
            manualDays: [],
            dismissedIssues: [],
            trackedRegions: regions,
            primaryRegions: regions.enumerated().map {
                PrimaryRegion(
                    region: $0.element,
                    appearance: nil,
                    order: $0.offset,
                    changedByDeviceID: deviceID,
                )
            },
            recordingDeviceProfiles: [profile],
            recordingDeviceRemovals: [],
            plannedStayRecords: [],
            homeRegionRecords: [],
            sampleAttributionRevisions: revisions,
            blobs: [:],
            exportedAt: fixture.now,
            archiveName: "recorded-flight.zip",
        )
    }
}
