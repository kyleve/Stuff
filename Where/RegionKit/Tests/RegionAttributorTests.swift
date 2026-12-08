import Foundation
@testable import RegionKit
import Testing

struct RegionAttributorTests {
    let attributor = RegionAttributor.shared

    // MARK: - California

    @Test func sanFrancisco_isCalifornia() {
        let sf = Coordinate(latitude: 37.7749, longitude: -122.4194)
        #expect(attributor.region(at: sf) == .california)
    }

    @Test func losAngeles_isCalifornia() {
        let la = Coordinate(latitude: 34.0522, longitude: -118.2437)
        #expect(attributor.region(at: la) == .california)
    }

    @Test func renoIsOutsideCalifornia() {
        let reno = Coordinate(latitude: 39.5296, longitude: -119.8138)
        #expect(attributor.region(at: reno) != .california)
    }

    @Test func tijuanaIsOutsideCalifornia() {
        let tijuana = Coordinate(latitude: 32.5149, longitude: -117.0382)
        #expect(attributor.region(at: tijuana) != .california)
    }

    // MARK: - New York

    @Test func newYorkCity_isNewYork() {
        let nyc = Coordinate(latitude: 40.7128, longitude: -74.0060)
        #expect(attributor.region(at: nyc) == .newYork)
    }

    @Test func buffalo_isNewYork() {
        let buffalo = Coordinate(latitude: 42.8864, longitude: -78.8784)
        #expect(attributor.region(at: buffalo) == .newYork)
    }

    @Test func newark_isOutsideNewYork() {
        let newark = Coordinate(latitude: 40.7357, longitude: -74.1724)
        #expect(attributor.region(at: newark) != .newYork)
    }

    // MARK: - Canada

    @Test func torontoAndMontrealRequireTheirProvincesToBeTracked() throws {
        let toronto = Coordinate(latitude: 43.6532, longitude: -79.3832)
        let montreal = Coordinate(latitude: 45.5017, longitude: -73.5673)
        let quebec = try #require(Region(rawValue: "ca-QC"))
        let tracked = RegionAttributor(for: [.ontario, quebec])
        #expect(attributor.region(at: toronto) == .other)
        #expect(attributor.region(at: montreal) == .other)
        #expect(tracked.region(at: toronto) == .ontario)
        #expect(tracked.region(at: montreal) == quebec)
    }

    @Test func countriesRequireSelectionAndUseTerritorialWaterOnlyForTracking() async throws {
        let paris = Coordinate(latitude: 48.8566, longitude: 2.3522)
        #expect(attributor.region(at: paris) == .other)
        let all = RegionAttributor.all
        #expect(all.region(at: paris) == .france)
        let sea = Coordinate(latitude: 43.66, longitude: 7.27)
        #expect(all.region(at: sea) == .france)
        let display = try await RegionGeometryCatalog.displayGeometry(for: [.france])
        #expect(display.region(containing: paris) == .france)
        #expect(display.region(containing: sea) == nil)
    }

    @Test func bundledCountryInteriorsIslandsAndExclusions() async throws {
        let probes: [(String?, Double, Double)] = [
            ("at", 48.21, 16.37),
            ("be", 50.85, 4.35),
            ("ch", 46.95, 7.45),
            ("de", 52.52, 13.405),
            ("es", 40.42, -3.70),
            ("fr", 41.92, 8.74),
            ("gb", 51.51, -0.13),
            ("gb", 54.60, -5.93),
            ("ie", 53.35, -6.26),
            ("it", 38.12, 13.36),
            ("lu", 49.61, 6.13),
            ("nl", 52.37, 4.90),
            ("pt", 38.72, -9.14),
            ("pt", 37.74, -25.67),
            ("pt", 32.65, -16.91),
            ("es", 28.12, -15.43),
            ("es", 39.57, 2.65),
            ("es", 35.889, -5.316),
            ("es", 35.292, -2.938),
            (nil, 41.9033, 12.4534),
            (nil, 43.936, 12.447),
            (nil, 49.21, -2.13),
            (nil, 4.94, -52.33),
            (nil, 36.14, -5.35),
        ]
        let source = try #require(RegionDataSource.europeanBoundaries)
        let display = try await RegionGeometryCatalog.displayGeometry(for: source.regions)
        for (id, latitude, longitude) in probes {
            let point = Coordinate(latitude: latitude, longitude: longitude)
            #expect(RegionAttributor.all.region(at: point).rawValue == (id ?? "other"))
            #expect(display.region(containing: point)?.rawValue == id)
        }
    }

    @Test func frenchBelgianBorderHasOneWinnerAndNearbyUncertaintyOnEachSide() throws {
        let belgium = try #require(Region(rawValue: "be"))
        let tracker = RegionAttributor(for: [.france, belgium])
        // At 3.25° E the November territorial line crosses 50.636452° N.
        for (latitude, expected) in [(50.6363, Region.france), (50.6366, belgium)] {
            let point = Coordinate(latitude: latitude, longitude: 3.25)
            let match = try #require(tracker.matchWithBoundaryDistance(at: point))
            #expect(match.region == expected)
            #expect(match.boundaryDistance > 0 && match.boundaryDistance < 25)
        }
    }

    @Test func overlappingClaimsUseTheFirstTrackedCountryAndItsBoundary() throws {
        let italy = try #require(Region(rawValue: "it"))
        let point = Coordinate(latitude: 45.830125, longitude: 6.867341)
        for order in [[Region.france, italy], [italy, .france], [.france], [italy]] {
            let tracker = RegionAttributor(for: order)
            let match = try #require(tracker.matchWithBoundaryDistance(at: point))
            #expect(match.region == order.first)
            #expect(match.boundaryDistance > 200)
            #expect(tracker.region(at: point) == match.region)
        }
    }

    // MARK: - Other

    @Test func chicago_isOther() {
        let chicago = Coordinate(latitude: 41.8781, longitude: -87.6298)
        #expect(attributor.region(at: chicago) == .other)
    }

    @Test func tokyo_isOther() {
        let tokyo = Coordinate(latitude: 35.6762, longitude: 139.6503)
        #expect(attributor.region(at: tokyo) == .other)
    }

    // MARK: - On-demand subset loading

    /// An attributor loads and attributes only the regions it's built for, so a
    /// coordinate inside an untracked region falls through to `.other`.
    @Test func attributorLoadsOnlyItsRegions() {
        let californiaOnly = RegionAttributor(for: [.california])
        let sf = Coordinate(latitude: 37.7749, longitude: -122.4194)
        let nyc = Coordinate(latitude: 40.7128, longitude: -74.0060)
        #expect(californiaOnly.region(at: sf) == .california)
        // New York isn't loaded, so a NYC coordinate falls through to `.other`.
        #expect(californiaOnly.region(at: nyc) == .other)
    }

    /// Each catalog region loads from its own bundled file.
    @Test func attributorCanTrackAnyCatalogState() throws {
        let illinois = try #require(Region(rawValue: "us-IL"))
        let attributor = RegionAttributor(for: [illinois])
        let chicago = Coordinate(latitude: 41.8781, longitude: -87.6298)
        #expect(attributor.region(at: chicago) == illinois)
    }

    @Test func onlyRequestedTrackingChoicesLoadGeometryOnce() throws {
        let catalog = try RegionHierarchyFixture.catalog()
        let node = try #require(RegionCatalog.shared.node(for: .ontario))
        let fixture = try #require(RegionCatalog.geometryURL(for: node, purpose: .tracking))
        var requested: [RegionCatalog.Node.ID] = []
        let attributor = RegionAttributor(
            for: [
                Region(unchecked: "canada"),
                .other,
                .ontario,
                Region(unchecked: "united-states"),
                .ontario,
            ],
            catalog: catalog,
        ) { node, purpose in
            #expect(purpose == .tracking)
            requested.append(node.id)
            return fixture
        }
        #expect(requested.map(\.rawValue) == ["ca-ON"])
        #expect(attributor.loadedRegions == [.ontario])
    }
}
