import Foundation
import PeriscopeCore

extension RegionArtwork {
    /// A failed decoration is omitted. Only an explicit full-detail request
    /// loads the original display polygons.
    public nonisolated(nonsending) static func load(for key: Key) async throws(CancellationError)
        -> Self?
    {
        guard key.region != .other else { return nil }
        guard !Task.isCancelled else { throw CancellationError() }
        let artwork: Self?
        switch key.source {
            case .original:
                artwork = await fullDetail(for: key.region)
            case let .drawing(drawing):
                do {
                    artwork = try bundled(drawing, for: key.region) { try Data(contentsOf: $0) }
                } catch {
                    guard !Task.isCancelled else { throw CancellationError() }
                    RegionLog.geometryCatalog.regionLoadFailed(
                        region: .restricted(.location, key.region),
                        error: .restricted(.errorDetails, error),
                    )
                    assertionFailure(
                        "Failed to load \(key.region.rawValue)/display/\(drawing.rawValue).twkb: \(error.localizedDescription)",
                    )
                    return nil
                }
        }
        guard !Task.isCancelled else { throw CancellationError() }
        return artwork
    }

    static func bundled(
        _ drawing: Drawing,
        for region: Region,
        read: (URL) throws -> Data,
    ) throws -> Self {
        let name = drawing.rawValue
        guard let node = RegionCatalog.shared.node(for: region),
              let projection = node.artwork?.projections[name]
        else {
            throw RegionGeometryError
                .missingResource("regions.json artwork frame for \(region.rawValue)/\(name)")
        }
        guard let resources = Bundle.module.resourceURL else {
            throw RegionGeometryError.missingResource("\(region.rawValue)/display/\(name).twkb")
        }
        let url = resources.appendingPathComponent(
            "Regions/\(node.id.rawValue)/display/\(name).twkb",
            isDirectory: false,
        )
        return try Self(projection: projection, rings: TinyWKB.artworkRings(in: read(url)))
    }

    @concurrent private static func fullDetail(for region: Region) async -> Self? {
        var outlines = await RegionGeometryCatalog.displayOutlines(for: region)
        if prefersMainland(region) {
            // Keep whole polygons, including holes, at the preferred extent.
            outlines.removeAll { !$0.coordinates.contains(where: isNearIberia) }
        }
        guard let projection = RegionArtworkProjection(outlines: outlines) else { return nil }
        return Self(projection: projection, rings: outlines.flatMap { [$0.coordinates] + $0.holes })
    }
}
