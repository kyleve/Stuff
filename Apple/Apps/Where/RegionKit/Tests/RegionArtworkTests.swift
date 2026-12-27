import Foundation
@testable import RegionKit
import Testing

struct RegionArtworkTests {
    @Test func everyRequestedDrawingUsesItsOriginalGeographicFrame() async throws {
        let lisbon = Coordinate(latitude: 38.72, longitude: -9.14)
        let azores = Coordinate(latitude: 37.78, longitude: -25.5)
        for region in RegionCatalog.shared.all {
            let picker = RegionArtwork.Key.picker(region)
            let local = RegionArtwork.Key.watermark(region, including: [lisbon])
            let distant = RegionArtwork.Key.watermark(region, including: [lisbon, azores])
            let iberia = ["es", "pt"].contains(region.rawValue)
            #expect(picker.source == .drawing(region.rawValue == "us-HI" ? .mainIslands : .small))
            #expect(local.source == .drawing(.medium))
            #expect(distant.source == .drawing(iberia ? .wide : .medium))

            let keys: Set<RegionArtwork.Key> = [
                .init(region: region, resolution: .micro),
                .init(region: region, resolution: .small),
                .init(region: region, resolution: .medium),
                picker,
                local,
                distant,
            ]
            let outlines = await RegionGeometryCatalog.displayOutlines(for: region)
            var requested: Set<String> = []
            for key in keys {
                guard case let .drawing(drawing) = key.source else {
                    Issue.record("Expected a fixed drawing for \(key)")
                    continue
                }
                requested.insert(drawing.rawValue)
                let original: [RegionOutline] = if drawing == .mainIslands {
                    outlines.filter { $0.coordinates.contains { $0.longitude >= -161 } }
                } else if iberia, drawing != .wide {
                    outlines.filter { $0.coordinates.contains { $0.longitude >= -11 } }
                } else {
                    outlines
                }
                let artwork = try #require(try await RegionArtwork.load(for: key))
                #expect(!artwork.rings.isEmpty)
                #expect(artwork.projection == RegionArtworkProjection(outlines: original), "\(key)")
            }
            let index = try #require(RegionCatalog.shared.node(for: region)?.artwork)
            #expect(requested == Set(index.projections.keys), "\(region.rawValue)")
        }
    }

    @Test func aBrokenDrawingFailsAtTheRequestedFile() {
        #expect(throws: CocoaError.self) {
            try RegionArtwork.bundled(.small, for: .california) { url in
                #expect(url.path.hasSuffix("/Regions/us-CA/display/small.twkb"))
                throw CocoaError(.fileNoSuchFile)
            }
        }
        #expect(throws: CocoaError.self) {
            try RegionArtwork.bundled(.small, for: .california) { _ in Data([0xE6, 0, 1]) }
        }
    }

    @Test(arguments: ["us-CA", "pt", "es"])
    func fullDetailRetainsOriginalRingsInThePreferredFrame(id: String) async throws {
        let region = try #require(Region(rawValue: id))
        let full = try #require(try await RegionArtwork.load(for: .init(
            region: region,
            resolution: .full,
        )))
        var outlines = await RegionGeometryCatalog.displayOutlines(for: region)
        if id != "us-CA" {
            outlines.removeAll { !$0.coordinates.contains { $0.longitude >= -11 } }
        }
        #expect(full.projection == RegionArtworkProjection(outlines: outlines))
        #expect(full.rings == outlines.flatMap { [$0.coordinates] + $0.holes })
    }

    @Test func otherAndCancellationAreOrdinaryCases() async throws {
        #expect(try await RegionArtwork.load(for: .picker(.other)) == nil)
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await RegionArtwork.load(for: .picker(.newYork))
        }
        await #expect(throws: CancellationError.self) { try await cancelled.value }
    }
}
