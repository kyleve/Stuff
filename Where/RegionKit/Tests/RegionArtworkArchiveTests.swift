import Foundation
@testable import RegionKit
import Testing

struct RegionArtworkArchiveTests {
    /// Run with TEST_RUNNER_WRITE_REGION_ARTWORK=1 to replace the checked-in file.
    /// Normal runs read the built bundle, including on CI workers without a checkout.
    @Test func bundledArtworkMatchesDisplayGeometry() async throws {
        var data = RegionArtworkArchive.header
        var originals: [RegionArtwork.Key: RegionArtwork] = [:]
        for region in RegionCatalog.shared.all {
            for key in keys(for: region) {
                let result = try await RegionArtwork.fromSource(for: key)
                let artwork = try #require(result)
                try data.appendRecord(key, artwork: artwork)
                originals[key] = artwork
            }
        }

        // Check the candidate before replacing anything. This also catches lossy
        // coordinate conversion, reordered holes and changes to visit projections.
        let archive = try RegionArtworkArchive(data: data)
        for (key, original) in originals {
            let decoded = try archive.artwork(for: key)
            try #require(decoded == original, "Artwork changed during encoding for \(key)")
        }

        if ProcessInfo.processInfo.environment["WRITE_REGION_ARTWORK"] == "1" {
            let destination = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Sources/Resources/region-artwork.bin")
            try data.write(to: destination, options: .atomic)
        } else {
            let bundled = try RegionArtworkArchive.bundledData()
            #expect(bundled == data, "Regenerate region artwork using the RegionKit README.")
        }
    }

    private func keys(for region: Region) -> [RegionArtwork.Key] {
        let stamp = RegionArtwork.Key(region: region, resolution: .small)
        let picker = RegionArtwork.Key.picker(region)
        let watermark = RegionArtwork.Key(region: region, resolution: .medium)
        var keys = [stamp, .init(region: region, resolution: .micro), watermark]
        if picker != stamp {
            keys.append(picker)
        }
        if watermark.frame != .complete {
            var wide = watermark
            wide.frame = .complete
            keys.append(wide)
        }
        return keys
    }

    @Test func fullDetailAndOtherBypassTheArchive() async throws {
        let full = try await RegionArtwork.load(for: .init(region: .california, resolution: .full))
        let outlines = await RegionGeometryCatalog.displayOutlines(for: .california)
        #expect(full?.rings == outlines.flatMap { [$0.coordinates] + $0.holes })
        let other = try await RegionArtwork.load(for: .picker(.other))
        #expect(other == nil)
    }

    @Test func rejectsInvalidIndexAndRecoversOnlyTheRequestedRecord() async throws {
        let key = RegionArtwork.Key.picker(.california)
        let other = RegionArtwork.Key.picker(.newYork)
        let loaded = try await RegionArtwork.load(for: key)
        let original = try #require(loaded)
        var data = RegionArtworkArchive.header
        try data.appendRecord(key, artwork: original)
        let one = try RegionArtworkArchive(data: data)
        #expect(throws: RegionGeometryError.self) { try one.artwork(for: other) }
        let duplicate = data + data.dropFirst(RegionArtworkArchive.header.count)
        #expect(throws: CocoaError.self) { try RegionArtworkArchive(data: duplicate) }
        #expect(throws: CocoaError.self) { try RegionArtworkArchive(data: data.dropLast()) }
        var wrongVersion = data
        wrongVersion[RegionArtworkArchive.header.count - 1] = 0
        #expect(throws: CocoaError.self) { try RegionArtworkArchive(data: wrongVersion) }

        // Deliberately put California under New York. An unconditional rebuild
        // would return New York and hide the loss of the fast path in parity tests.
        try data.appendRecord(other, artwork: original)
        let intact = try RegionArtworkArchive(data: data)
        let hit = try await RegionArtwork.load(for: other, archive: intact)
        #expect(hit == original)

        data[data.count - 1] = 0x80 // Truncate the last coordinate delta.
        let damaged = try RegionArtworkArchive(data: data)
        #expect(try damaged.artwork(for: key) == original)
        #expect(throws: CocoaError.self) { try damaged.artwork(for: other) }
        let source = try await RegionArtwork.fromSource(for: other)
        let recovered = try await RegionArtwork.load(for: other, archive: damaged)
        #expect(recovered == source)
        let missing = try await RegionArtwork.load(for: other, archive: one)
        #expect(missing == source)
    }
}

extension Data {
    fileprivate mutating func appendRecord(
        _ key: RegionArtwork.Key,
        artwork: RegionArtwork,
    ) throws {
        let id = key.region.rawValue.utf8
        try append(#require(UInt8(exactly: id.count)))
        append(contentsOf: id)
        append(key.frame.rawValue)
        append(key.resolution.rawValue)

        var record = Data()
        let projection = artwork.projection
        for value in [
            projection.centerLongitude,
            projection.midLatitude,
            projection.width,
            projection.height,
        ] {
            record.appendInteger(value.bitPattern)
        }
        // Match TinyWKB's seven-decimal deltas across ring boundaries. A new
        // record starts at zero so the reader can skip every preceding region.
        var longitude = 0, latitude = 0
        for ring in artwork.rings {
            record.appendUnsigned(ring.count)
            for coordinate in ring {
                let x = Int((coordinate.longitude * 10_000_000).rounded())
                let y = Int((coordinate.latitude * 10_000_000).rounded())
                record.appendDelta(x - longitude)
                record.appendDelta(y - latitude)
                longitude = x
                latitude = y
            }
        }
        try appendInteger(#require(UInt32(exactly: record.count)))
        append(record)
    }

    private mutating func appendInteger(_ value: some FixedWidthInteger) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }

    private mutating func appendDelta(_ value: Int) {
        appendUnsigned((value << 1) ^ (value >> (Int.bitWidth - 1)))
    }

    private mutating func appendUnsigned(_ value: Int) {
        var rest = value
        while rest >= 128 {
            append(UInt8(rest & 127) | 128)
            rest >>= 7
        }
        append(UInt8(rest))
    }
}
