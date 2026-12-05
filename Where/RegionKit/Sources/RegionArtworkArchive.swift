import Foundation

/// Version 1 stores a sequence of length-prefixed records. Indexing skips
/// coordinate bytes. Only the selected record allocates rings. The writer
/// lives in RegionKitTests so normal verification also catches stale output.
struct RegionArtworkArchive: Sendable {
    static let header = Data("WhereArtwork\u{1}".utf8)

    private let data: Data
    private let records: [RegionArtwork.Key: Range<Int>]

    static func bundledData() throws -> Data {
        guard let url = Bundle.module.url(forResource: "region-artwork", withExtension: "bin")
        else {
            throw RegionGeometryError.missingResource("region-artwork.bin")
        }
        return try Data(contentsOf: url, options: .mappedIfSafe)
    }

    init(data: Data) throws {
        self.data = data
        records = try data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var reader = Reader(bytes: bytes)
            guard try reader.take(Self.header.count).elementsEqual(Self.header) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            var index: [RegionArtwork.Key: Range<Int>] = [:]
            while !reader.remaining.isEmpty {
                let length = try Int(reader.byte())
                guard let id = try String(bytes: reader.take(length), encoding: .utf8),
                      let region = Region(rawValue: id), region != .other,
                      let frame = try RegionArtwork.Frame(rawValue: reader.byte()),
                      let resolution = try RegionArtwork.Resolution(rawValue: reader.byte()),
                      resolution != .full else { throw CocoaError(.fileReadCorruptFile) }
                var key = RegionArtwork.Key(region: region, resolution: resolution)
                key.frame = frame
                let count = try Int(reader.integer(UInt32.self))
                let record = try reader.take(count)
                guard index.updateValue(record.startIndex ..< record.endIndex, forKey: key) == nil
                else {
                    throw CocoaError(.fileReadCorruptFile)
                }
            }
            guard !index.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            return index
        }
    }

    func artwork(for key: RegionArtwork.Key) throws -> RegionArtwork {
        guard let range = records[key] else {
            throw RegionGeometryError
                .missingResource(
                    "artwork for \(key.region.rawValue) \(key.resolution) \(key.frame)",
                )
        }
        return try data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var reader = Reader(bytes: UnsafeRawBufferPointer(rebasing: bytes[range]))
            let longitude = try reader.double()
            let latitude = try reader.double()
            let width = try reader.double()
            let height = try reader.double()
            guard (-180 ... 180).contains(longitude), (-90 ... 90).contains(latitude),
                  width > 0, width <= 360, height > 0, height <= 180
            else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let projection = RegionArtworkProjection(
                centerLongitude: longitude,
                midLatitude: latitude,
                width: width,
                height: height,
            )
            let rings = try TinyWKB
                .artworkRings(in: UnsafeRawBufferPointer(rebasing: reader.remaining))
            return RegionArtwork(projection: projection, rings: rings)
        }
    }

    private struct Reader {
        var remaining: Slice<UnsafeRawBufferPointer>

        init(bytes: UnsafeRawBufferPointer) {
            remaining = bytes[...]
        }

        mutating func take(_ count: Int) throws -> Slice<UnsafeRawBufferPointer> {
            guard count <= remaining.count else { throw CocoaError(.fileReadCorruptFile) }
            defer { remaining = remaining.dropFirst(count) }
            return remaining.prefix(count)
        }

        mutating func byte() throws -> UInt8 {
            try integer(UInt8.self)
        }

        mutating func integer<T: FixedWidthInteger>(_: T.Type) throws -> T {
            let bytes = try take(MemoryLayout<T>.size)
            return T(littleEndian: UnsafeRawBufferPointer(rebasing: bytes)
                .loadUnaligned(as: T.self))
        }

        mutating func double() throws -> Double {
            try Double(bitPattern: integer(UInt64.self))
        }
    }
}
