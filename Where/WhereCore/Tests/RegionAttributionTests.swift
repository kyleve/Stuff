import Foundation
@testable import RegionKit
import Testing
@testable import WhereCore

/// The live attributor rebuilds when the store's tracked regions change, so a
/// synced edit (local or a remote CloudKit import, both arriving on
/// `store.changes()`) takes effect without a relaunch.
struct RegionAttributionTests {
    private let sanFrancisco = Coordinate(latitude: 37.7749, longitude: -122.4194)
    private let chicago = Coordinate(latitude: 41.8781, longitude: -87.6298)

    @Test func rebuildsWhenTrackedRegionsChange() async throws {
        let store = try SwiftDataStore.inMemory()
        let illinois = try #require(Region(rawValue: "us-IL"))
        let attribution = RegionAttribution(
            store: store,
            changes: store.changes(),
            initial: RegionAttributor(for: [.california]),
            trackedIDs: [Region.california.rawValue],
        )

        #expect(attribution.region(at: sanFrancisco) == .california)
        #expect(attribution.region(at: chicago) == .other)

        // Switch the tracked set to Illinois. The commit pings `changes()` (the
        // observer reconciles); reconcile again for a deterministic assertion.
        try await store.perform {
            try await store.setTrackedRegion(
                true,
                region: illinois,
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        await attribution.reconcile()

        #expect(attribution.region(at: chicago) == illinois)
        // California is no longer tracked, so SF falls through to `.other`.
        #expect(attribution.region(at: sanFrancisco) == .other)
        #expect(Set(attribution.loadedRegions) == [illinois])
    }

    @Test func changingCountryPicksReclassifiesStoredCoordinates() async throws {
        let store = try SwiftDataStore.inMemory()
        let belgium = try #require(Region(rawValue: "be"))
        let sample = LocationSample(
            timestamp: Date(timeIntervalSince1970: 1000),
            coordinate: Coordinate(latitude: 50.85, longitude: 4.35),
            horizontalAccuracy: 5,
            source: .gpsSignificantChange,
            recordingDeviceID: WhereCoreTestSupport.authorID,
        )
        let attribution = RegionAttribution(
            store: store,
            changes: store.changes(),
            initial: .shared,
            trackedIDs: Set(SwiftDataStore.defaultTrackedRegions.map(\.rawValue)),
        )
        try await store.perform {
            try await store.add(sample: sample)
            try await store.setTrackedRegion(
                true,
                region: .france,
                changedBy: WhereCoreTestSupport.authorID,
            )
        }
        for selected in [true, false, true] {
            try await store.perform {
                try await store.setTrackedRegion(
                    selected,
                    region: belgium,
                    changedBy: WhereCoreTestSupport.authorID,
                )
            }
            await attribution.reconcile()
            #expect(try await store.allSamples() == [sample])
            #expect(attribution.region(at: sample.coordinate) == (selected ? belgium : .other))
        }
    }

    @Test func reconcileIsANoOpWhenTheSetIsUnchanged() async throws {
        let store = try SwiftDataStore.inMemory()
        let attribution = RegionAttribution(
            store: store,
            changes: store.changes(),
            initial: RegionAttributor(for: Array(SwiftDataStore.defaultTrackedRegions)),
            trackedIDs: Set(SwiftDataStore.defaultTrackedRegions.map(\.rawValue)),
        )
        // No rows persisted → `trackedRegions()` still returns the defaults,
        // matching the initial set, so nothing rebuilds and attribution holds.
        await attribution.reconcile()
        #expect(attribution.region(at: sanFrancisco) == .california)
    }
}

/// The released Ontario–Quebec boundary crosses 49.5° N at about 79.51705° W.
enum CanadianAttributionFixture {
    static let quebec = Region(unchecked: "ca-QC")
    static let toronto = Coordinate(latitude: 43.6532, longitude: -79.3832)
    static let ontarioSide = Coordinate(latitude: 49.5, longitude: -79.518)
    static let quebecSide = Coordinate(latitude: 49.5, longitude: -79.5165)

    static let ontarioOnly = RegionAttributor(for: [.ontario])
    static let bothProvinces = RegionAttributor(for: [.ontario, quebec])
}
