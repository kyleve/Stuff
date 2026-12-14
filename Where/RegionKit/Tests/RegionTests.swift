import RegionKit
import Testing

struct RegionTests {
    // MARK: - localizedName

    @Test func localizedName_resolvesLocalizedRegions() {
        #expect(Region.california.localizedName == "California")
        #expect(Region.newYork.localizedName == "New York")
        #expect(Region.ontario.localizedName == "Ontario")
        #expect(Region.france.localizedName == "France")
        #expect(Region.other.localizedName == "Other")
    }

    @Test func localizedName_fallsBackToManifestNameForUnlocalizedRegions() throws {
        // Texas has no string-catalog entry, so its name comes from the manifest.
        let texas = try #require(Region(rawValue: "us-TX"))
        #expect(texas.localizedName == "Texas")
    }

    // MARK: - Stable ids

    @Test func conveniences_useStableIDs() {
        #expect(Region.california.rawValue == "us-CA")
        #expect(Region.newYork.rawValue == "us-NY")
        #expect(Region.ontario.rawValue == "ca-ON")
        #expect(Region.france.rawValue == "fr")
        #expect(Region.other.rawValue == "other")
    }

    // MARK: - Failable init

    @Test func initRawValue_acceptsCatalogRegionsAndOther() {
        #expect(Region(rawValue: "us-CA") == .california)
        #expect(Region(rawValue: "us-TX")?.rawValue == "us-TX")
        #expect(Region(rawValue: "other") == .other)
    }

    @Test func initRawValue_rejectsUnknownIDs() {
        #expect(Region(rawValue: "not-a-region") == nil)
        #expect(Region(rawValue: "canada") == nil)
        #expect(Region(rawValue: "united-states") == nil)
        // The former enum's raw values are no longer valid ids.
        #expect(Region(rawValue: "california") == nil)
    }

    // MARK: - Catalog membership

    @Test func catalogContainsLoggableRegions() {
        // 52 US jurisdictions, 13 Canadian subdivisions and 12 European countries.
        #expect(RegionCatalog.shared.all.count == 77)
        #expect(RegionCatalog.shared.all.contains(.california))
        #expect(RegionCatalog.shared.all.contains(.newYork))
        #expect(RegionCatalog.shared.all.contains(.ontario))
        #expect(RegionCatalog.shared.all.contains(.france))
    }

    @Test func allCases_isCatalogOrderThenOther() {
        #expect(Region.allCases == RegionCatalog.shared.all + [.other])
        #expect(Region.allCases.last == .other)
        // `.other` is a sentinel, never a catalog entry.
        #expect(!RegionCatalog.shared.all.contains(.other))
    }
}
