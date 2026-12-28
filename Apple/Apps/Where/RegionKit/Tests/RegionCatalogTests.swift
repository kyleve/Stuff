import Foundation
@testable import RegionKit
import Testing

enum RegionHierarchyFixture {
    /// Canonical order of the original US tracking choices, alphabetical by name.
    static let usIDs = """
    AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA PR RI SC SD TN TX UT VT VA WA WV WI WY
    """.split(separator: " ").map { "us-" + $0 }

    static func catalog() throws -> RegionCatalog {
        let states = usIDs.map { id in
            let kind = ["us-DC": "federalDistrict", "us-PR": "territory"][id] ?? "state"
            return row(id, kind, parent: "united-states")
        }
        return try decode(states + [
            row("ca-ON", "province", parent: "canada"),
            row("united-states", "country", loggable: false),
            row("canada", "country", loggable: false),
            row("fr", "country"),
        ])
    }

    static func row(
        _ id: String,
        _ kind: String,
        loggable: Bool = true,
        parent: String? = nil,
    ) -> [String: Any] {
        var row: [String: Any] = [
            "id": id,
            "name": id,
            "kind": kind,
            "isLoggable": loggable,
        ]
        if loggable {
            let descriptor: [String: Any] = [
                "file": "\(id)/display/full.twkb",
                "product": "overture",
                "year": 2026,
            ]
            var tracking = descriptor
            tracking["file"] = "\(id)/tracking.twkb"
            row["geometry"] = ["display": descriptor, "tracking": tracking]
        }
        row["parentID"] = parent
        return row
    }

    static func decode(_ rows: [[String: Any]]) throws -> RegionCatalog {
        try RegionCatalog(manifest: JSONSerialization.data(withJSONObject: rows))
    }
}

struct RegionCatalogTests {
    @Test(arguments: ["en_US", "fr_FR", "fr", "en_CA@rg=uszzzz"])
    func defaultLocaleSubdivisionsAreTheFiftyStates(identifier: String) {
        let states = RegionHierarchyFixture.usIDs.filter { $0 != "us-DC" && $0 != "us-PR" }
        let regions = RegionCatalog.shared.subdivisions(for: Locale(identifier: identifier))
        #expect(regions.map(\.rawValue) == states)
    }

    @Test(arguments: ["fr_CA", "en_CA", "en_US@rg=cazzzz"])
    func canadianLocaleSubdivisionsIncludeProvincesAndTerritories(identifier: String) {
        let regions = RegionCatalog.shared.subdivisions(for: Locale(identifier: identifier))
        let codes = ["AB", "BC", "MB", "NB", "NL", "NT", "NS", "NU", "ON", "PE", "QC", "SK", "YT"]
        #expect(regions.map(\.rawValue) == codes.map { "ca-" + $0 })
    }

    @Test func hierarchyFollowsExplicitRelationshipsInManifestOrder() throws {
        let catalog = try RegionHierarchyFixture.catalog()
        let california = try #require(catalog.node(for: .california))
        let us = try #require(catalog.parent(of: california))
        #expect(us.id == .unitedStates)
        #expect(us.kind == .country)
        #expect(us.region == nil)
        #expect(catalog.parent(of: us) == nil)
        #expect(catalog.children(of: us).map(\.id.rawValue) == RegionHierarchyFixture.usIDs)
        #expect(catalog.children(of: california).isEmpty)
        let canada = try #require(catalog.node(id: .canada))
        let ontario = try #require(catalog.node(id: .init(rawValue: "ca-ON")))
        #expect(catalog.children(of: canada) == [ontario])
        #expect(catalog.parent(of: ontario) == canada)
        #expect(ontario.kind == .province)
    }

    @Test(arguments: ["united-states", "canada"])
    func loggingEligibilityFiltersEveryRegionLookup(countryID: String) throws {
        let catalog = try RegionHierarchyFixture.catalog()
        let node = try #require(catalog.node(id: .init(rawValue: countryID)))
        let region = Region(unchecked: countryID)
        #expect(node.region == nil)
        #expect(node.geometry == nil)
        #expect(!catalog.contains(id: countryID))
        #expect(catalog.node(for: region) == nil)
        #expect(catalog.entry(for: region) == nil)
        #expect(!catalog.all.contains(region))
        #expect(!catalog.entries.contains { $0.region == region })
        #expect(catalog.node(for: .other) == nil)
        #expect(catalog.node(id: .init(rawValue: "unknown")) == nil)
    }

    @Test func bundledUSOrderKindsAndStoredIDsAreStable() throws {
        let catalog = RegionCatalog.shared
        #expect(catalog.all.map(\.rawValue).filter { $0.hasPrefix("us-") } == RegionHierarchyFixture
            .usIDs)
        #expect(catalog.node(for: .california)?.kind == .state)
        #expect(catalog.node(id: .init(rawValue: "us-DC"))?.kind == .federalDistrict)
        #expect(catalog.node(id: .init(rawValue: "us-PR"))?.kind == .territory)
        let canada = try #require(catalog.node(id: .canada))
        #expect(canada.kind == .country)
        #expect(catalog.parent(of: canada) == nil)
        let france = try #require(catalog.node(for: .france))
        #expect(france.kind == .country)
        #expect(catalog.parent(of: france) == nil)
        #expect(Region(rawValue: "european-union") == nil)
        #expect(Region(rawValue: "united-states") == nil)
        for id in ["us-CA", "ca-ON", "other", "unknown-historical-id"] {
            let bareString = Data("\"\(id)\"".utf8)
            let decoded = try JSONDecoder().decode(Region.self, from: bareString)
            #expect(try JSONEncoder().encode(decoded) == bareString)
        }
    }

    @Test func searchUsesAliasesForCountriesAndSubdivisions() throws {
        let uk = try #require(Region(rawValue: "gb"))
        for query in ["GB", "uk", "U.K.", "great britain", "United Kingdom"] {
            #expect(uk.matchesName(query))
        }

        let canada = RegionHierarchyFixture.row("canada", "country", loggable: false)
        var province = RegionHierarchyFixture.row("ca-ON", "province", parent: "canada")
        province["aliases"] = ["Upper Canada"]
        let catalog = try RegionHierarchyFixture.decode([canada, province])
        let ontario = try #require(catalog.node(for: .ontario))
        #expect(ontario.matchesName("upper"))
        #expect(!ontario.matchesName("Britain"))
    }

    @Test func manifestRejectsBrokenGraphsAndInvalidMetadata() {
        let canada = RegionHierarchyFixture.row("canada", "country", loggable: false)
        let ontario = RegionHierarchyFixture.row("ca-ON", "province", parent: "canada")
        let us = RegionHierarchyFixture.row("united-states", "country", loggable: false)
        let invalid = [
            [us, us],
            [RegionHierarchyFixture.row("other", "state")],
            [ontario],
            [
                ontario,
                RegionHierarchyFixture.row("canada", "country", loggable: false, parent: "ca-ON"),
            ],
            [canada.merging(["isLoggable": true]) { _, new in new }, ontario],
            [canada, ontario.filter { $0.key != "geometry" }],
            [us.filter { $0.key != "isLoggable" }],
            [us.merging(["geometry": "us/united-states.twkb"]) { _, new in new }],
            [canada.merging(["geometry": "ca/canada.twkb"]) { _, new in new }, ontario],
            [RegionHierarchyFixture.row("state", "state", loggable: false)
                .filter { $0.key != "geometry" }],
            [canada, ontario.merging(["geometry": "../ca-ON.twkb"]) { _, new in new }],
            [canada, ontario.merging(["geometry": ""]) { _, new in new }],
        ]
        for rows in invalid {
            #expect(throws: DecodingError.self) { try RegionHierarchyFixture.decode(rows) }
        }
    }

    @Test(arguments: [
        "ca-ON.twkb",
        "/ca/ca-ON.twkb",
        "ca/../ca-ON.twkb",
        "ca//ca-ON.twkb",
        "ca/%2e%2e.twkb",
        "us-NY/display/full.twkb",
        "ca-ON/display/micro.twkb",
        "ca/ca-ON.txt"
    ])
    func manifestRejectsInvalidGeometryPaths(_ path: String) {
        var node = RegionHierarchyFixture.row("ca-ON", "province")
        let good: [String: Any] = [
            "file": "ca-ON/display/full.twkb",
            "product": "overture",
            "year": 2026,
        ]
        let bad: [String: Any] = ["file": path, "product": "overture", "year": 2026]
        for (display, tracking) in [(good, bad), (bad, good)] {
            node["geometry"] = ["display": display, "tracking": tracking]
            #expect(throws: DecodingError.self) { try RegionHierarchyFixture.decode([node]) }
        }
    }

    @Test func manifestRejectsSwappedMissingOrUnknownProductsAndMissingVintage() {
        var node = RegionHierarchyFixture.row("us-NY", "state")
        let tracking: [String: Any] = [
            "file": "us-NY/tracking.twkb",
            "product": "censusTIGER",
            "year": 2026,
        ]
        let display: [String: Any] = [
            "file": "us-NY/display/full.twkb",
            "product": "censusCartographic",
            "year": 2025,
        ]
        for geometry in [
            ["tracking": display, "display": tracking],
            ["tracking": tracking],
            ["tracking": tracking.filter { $0.key != "year" }, "display": display],
            [
                "tracking": tracking,
                "display": display.merging(["product": "unknown"]) { _, new in new },
            ],
        ] {
            node["geometry"] = geometry
            #expect(throws: DecodingError.self) { try RegionHierarchyFixture.decode([node]) }
        }
    }

    @Test func malformedArtworkCannotDisableTracking() throws {
        let malformed: [Any] = [
            "invalid",
            [["sizes": 1]],
            [["sizes": ["small"], "projection": [:]] as [String: Any]],
        ]
        for invalid in malformed {
            var row = RegionHierarchyFixture.row("us-CA", "state")
            row["artwork"] = invalid
            let catalog = try RegionHierarchyFixture.decode([row])
            let node = try #require(catalog.node(for: .california))
            #expect(node.artwork?.projections["small"] == nil)
            let tracker = RegionAttributor(
                for: [.california],
                catalog: catalog,
                geometryURL: RegionCatalog.geometryURL(for:purpose:),
            )
            #expect(tracker.region(at: .init(latitude: 37.77, longitude: -122.42)) == .california)
        }
    }

    @Test func aDamagedOrAmbiguousWideFrameLeavesTheStampAndTrackingUsable() throws {
        let projection = ["centerLongitude": -8.0, "midLatitude": 39.5, "width": 3.4, "height": 5.8]
        let stamp: [String: Any] = ["sizes": ["small"], "projection": projection]
        let wide: [String: Any] = ["sizes": ["medium-wide"], "projection": projection]
        var brokenExtent = projection
        brokenExtent["height"] = -1
        let damaged: [String: Any] = ["sizes": ["medium-wide"], "projection": brokenExtent]
        let duplicate: [String: Any] = [
            "sizes": ["medium-wide", "medium-wide"],
            "projection": projection,
        ]
        let portugal = try #require(Region(rawValue: "pt"))
        for frames in [[damaged], [wide, damaged], [wide, wide], [duplicate]] {
            var row = RegionHierarchyFixture.row("pt", "country")
            row["artwork"] = [stamp] + frames
            let catalog = try RegionHierarchyFixture.decode([row])
            let node = try #require(catalog.node(for: portugal))
            let index = try #require(node.artwork)
            #expect(index.projections["small"]?.width == 3.4)
            #expect(index.projections["medium-wide"] == nil)
            let tracker = RegionAttributor(
                for: [portugal],
                catalog: catalog,
                geometryURL: RegionCatalog.geometryURL(for:purpose:),
            )
            // These waters west of Lisbon are inside the tracking boundary but outside the land
            // drawing.
            #expect(tracker.region(at: .init(latitude: 38.72, longitude: -9.6)) == portugal)
        }
    }

    @Test func bundlePreservesAllGeographicDirectories() throws {
        let catalog = RegionCatalog.shared
        let canada = try #require(catalog.node(id: .canada))
        let regions = RegionHierarchyFixture.usIDs + catalog.children(of: canada).map(\.id.rawValue)
        let europe = ["at", "be", "fr", "de", "ie", "it", "lu", "nl", "pt", "es", "ch", "gb"]
        #expect(catalog.all.suffix(12).map(\.rawValue) == europe)
        let expected = Set((regions + europe).flatMap { id in
            let full = "\(id)/display/full.twkb"
            return ["at", "ch", "lu"].contains(id) ? [full] : [full, "\(id)/tracking.twkb"]
        })
        var paths: [String] = []
        for node in catalog.nodes {
            guard let geometry = node.geometry else { continue }
            for purpose in RegionGeometryPurpose.allCases {
                let path = geometry[purpose].file
                let url = try #require(RegionCatalog.geometryURL(for: node, purpose: purpose))
                #expect(url.path.hasSuffix("/Regions/\(path)"))
                #expect(try url.checkResourceIsReachable())
                paths.append(path)
            }
        }
        #expect(catalog.nodes.count == 79)
        #expect(paths.count == 154)
        #expect(Set(paths) == expected)
        #expect(Set(paths).count == 151)
    }
}
