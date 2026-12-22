import Foundation

/// Read the staged display files directly. The installed app bundle may still
/// describe the previous release, or be absent on a fresh checkout.
@main
struct ExportArtwork {
    struct Drawing: Encodable {
        typealias Ring = [[Double]]
        let projection: RegionArtworkProjection
        let polygons: [[Ring]]
    }

    static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        var output: [String: [String: Drawing]] = [:]
        for id in CommandLine.arguments.dropFirst(2) {
            let region = Region(unchecked: id)
            let file = directory.appendingPathComponent("\(id)/display/full.twkb")
            let polygons = try TinyWKB.polygons(in: Data(contentsOf: file))
            let source = polygons.enumerated().map { index, polygon in
                RegionOutline(
                    id: .init(title: id, index: index),
                    title: id,
                    region: region,
                    coordinates: polygon.vertices,
                    holes: polygon.holes,
                )
            }
            var result: [String: Drawing] = [:]
            for key in RegionArtwork.Key.bundled(for: region) {
                guard let shapes = try RegionArtwork.shapes(for: key, source: source),
                      !shapes.polygons.isEmpty, result[key.filename] == nil
                else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [
                        NSLocalizedDescriptionKey: "Missing or duplicate artwork for \(id)/\(key.filename)",
                    ])
                }
                // The Ruby TWKB writer accepts closed GeoJSON rings in longitude, latitude order.
                let polygons = shapes.polygons.map { polygon in
                    polygon.map { ring in
                        let points = ring.map { [$0.longitude, $0.latitude] }
                        return points + points.prefix(1)
                    }
                }
                result[key.filename] = Drawing(projection: shapes.projection, polygons: polygons)
            }
            output[id] = result
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try FileHandle.standardOutput.write(contentsOf: encoder.encode(output))
    }
}
