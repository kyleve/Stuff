import Foundation
import RegionKit
import Testing
import WhereCore
@testable import WhereIntents

/// `RegionEntity` is a lossless, `rawValue`-keyed mirror of `Region`. Its query
/// resolves any *available* region by id, while its suggestions / Spotlight
/// index surface the user's *tracked* set.
struct RegionEntityTests {
    @Test func staleShortcutCannotWriteOther() {
        var entity = RegionEntity(.other)
        entity.id = "european-union"
        #expect(throws: (any Error).self) { try entity.resolvedRegion() }
    }

    @Test func mixedRetiredShortcutFailsAsAWhole() async {
        let query = RegionEntityQuery()
        await #expect(throws: (any Error).self) {
            try await query.entities(for: ["us-CA", "european-union"])
        }
    }

    @Test func roundTripsEveryRegion() {
        for region in Region.allCases {
            let entity = RegionEntity(region)
            #expect(entity.id == region.rawValue)
            #expect(entity.region == region)
        }
    }

    @Test func queryResolvesAnyCatalogRegionAndDropsUnknown() async throws {
        let query = RegionEntityQuery()
        let texas = try #require(Region(rawValue: "us-TX"))
        // Resolves any available region by id — including untracked ones like
        // Texas ("days in Texas" still answers) — and drops unknown ids.
        let ontario = try #require(Region(rawValue: "ca-ON"))
        let resolved = try await query.entities(for: [
            "us-CA",
            "us-TX",
            "bogus",
            "united-states",
            "ca-ON",
            "canada",
        ])
        #expect(resolved.compactMap(\.region) == [.california, texas, ontario])
    }

    @Test func typedNamesFindAvailableRegionsWithoutExposingCountryParents() async throws {
        let query = RegionEntityQuery()
        let ontario = try #require(Region(rawValue: "ca-ON"))
        #expect(try await query.entities(matching: "  onTarIo  ").compactMap(\.region) == [ontario])
        #expect(try await query.entities(matching: Region.france.localizedName)
            .compactMap(\.region) == [.france])
        #expect(try await query.entities(matching: Region.other.localizedName)
            .compactMap(\.region) == [.other])
        #expect(try await query.entities(matching: "United States").isEmpty)
        #expect(try await query.entities(matching: "Canada").isEmpty)
    }

    @Test func trackedEntitiesFollowTheStoresTrackedSet() async throws {
        let deviceID = RecordingDeviceID(rawValue: UUID())
        let store = try SwiftDataStore.inMemory()
        let texas = try #require(Region(rawValue: "us-TX"))
        let ontario = try #require(Region(rawValue: "ca-ON"))
        try await store.perform {
            try await store.setTrackedRegion(true, region: .california, changedBy: deviceID)
            try await store.setTrackedRegion(true, region: texas, changedBy: deviceID)
            try await store.setTrackedRegion(true, region: ontario, changedBy: deviceID)
        }
        let entities = try await RegionEntity
            .tracked(from: IntentTestSupport.services(store: store))
        // Canonical order: California (us-CA) precedes Texas (us-TX).
        #expect(entities.compactMap(\.region) == [.california, texas, ontario])
    }

    @Test func trackedEntitiesUseTheStoreDefaultsWhenUnset() async throws {
        let deviceID = RecordingDeviceID(rawValue: UUID())
        let store = try SwiftDataStore.inMemory()
        let entities = try await RegionEntity
            .tracked(from: IntentTestSupport.services(store: store))
        #expect(Set(entities.compactMap(\.region)) == SwiftDataStore.defaultTrackedRegions)
    }
}
