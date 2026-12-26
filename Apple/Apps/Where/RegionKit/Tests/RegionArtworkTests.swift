import Foundation
@testable import RegionKit
import Testing

struct RegionArtworkTests {
    @Test func bundledSizesAndFramesMatchDisplayGeometry() async throws {
        var count = 0
        for region in RegionCatalog.shared.all {
            let keys = RegionArtwork.Key.bundled(for: region)
            let node = try #require(RegionCatalog.shared.node(for: region))
            let artwork = try #require(node.artwork)
            #expect(artwork.frames.flatMap(\.sizes).sorted() == keys.map(\.filename).sorted())
            for key in keys {
                let source = try await RegionArtwork.fromSource(for: key)
                let bundled = try RegionArtwork.bundled(for: key) { try Data(contentsOf: $0) }
                try #require(bundled == source, "Wrong rings or projection for \(key)")
                count += 1
            }
        }
        #expect(count == 234)
    }

    @Test func usesTheRequestedFileAndRecoversFromMissingOrDamagedArtwork() async throws {
        let key = RegionArtwork.Key.picker(.california)
        let source = try await RegionArtwork.fromSource(for: key)
        // A different valid polygon proves that a successful read wins over recovery.
        let other = RegionArtwork.Key.picker(.newYork)
        let replacement = try RegionArtwork.bundled(for: other) { try Data(contentsOf: $0) }
        let loaded = try await RegionArtwork.load(for: key) { url in
            #expect(url.path.hasSuffix("/Regions/us-CA/display/small.twkb"))
            let root = url.deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent()
            return try Data(contentsOf: root.appendingPathComponent("us-NY/display/small.twkb"))
        }
        #expect(loaded?.rings == replacement.rings)
        #expect(loaded?.projection == source?.projection)
        let missing = try await RegionArtwork
            .load(for: key) { _ in throw CocoaError(.fileNoSuchFile) }
        let damaged = try await RegionArtwork.load(for: key) { _ in Data([0xE6, 0, 1]) }
        #expect(missing == source)
        #expect(damaged == source)
    }

    @Test func fullDetailAndOtherBypassReducedFiles() async throws {
        @Sendable func unexpectedRead(_ url: URL) throws -> Data {
            Issue.record("Unexpected artwork read at \(url)")
            throw CocoaError(.fileReadUnknown)
        }
        let full = try await RegionArtwork.load(
            for: .init(region: .california, resolution: .full),
            read: unexpectedRead,
        )
        let outlines = await RegionGeometryCatalog.displayOutlines(for: .california)
        #expect(full?.rings == outlines.flatMap { [$0.coordinates] + $0.holes })
        let other = try await RegionArtwork.load(for: .picker(.other), read: unexpectedRead)
        #expect(other == nil)
    }
}
