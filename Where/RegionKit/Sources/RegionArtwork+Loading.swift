import Foundation
import PeriscopeCore

extension RegionArtwork {
    /// Read only the requested size. Full detail uses the original display
    /// geometry, which also lets a damaged or missing derivative recover.
    public nonisolated(nonsending) static func load(for key: Key) async throws -> Self? {
        try await load(for: key, read: { try Data(contentsOf: $0) })
    }

    nonisolated(nonsending) static func load(
        for key: Key,
        read: @Sendable (URL) throws -> Data,
    ) async throws -> Self? {
        guard key.region != .other else { return nil }
        try Task.checkCancellation()
        if key.resolution != .full {
            do {
                return try bundled(for: key, read: read)
            } catch {
                RegionLog.geometryCatalog.artworkUnavailable(error: .restricted(
                    .errorDetails,
                    error,
                ))
            }
        }
        return try await fromSource(for: key)
    }

    static func bundled(for key: Key, read: (URL) throws -> Data) throws -> Self {
        let name = key.filename
        guard let node = RegionCatalog.shared.node(for: key.region),
              let projection = node.artwork?.projection(for: name),
              let resources = Bundle.module.resourceURL
        else {
            throw RegionGeometryError.missingResource("\(key.region.rawValue)/display/\(name).twkb")
        }
        let url = resources.appendingPathComponent(
            "Regions/\(node.id.rawValue)/display/\(name).twkb",
            isDirectory: false,
        )
        return try Self(projection: projection, rings: TinyWKB.artworkRings(in: read(url)))
    }

    @concurrent static func fromSource(for key: Key) async throws -> Self? {
        let source = await RegionGeometryCatalog.displayOutlines(for: key.region)
        guard let result = try shapes(for: key, source: source) else { return nil }
        return Self(projection: result.projection, rings: result.polygons.flatMap(\.self))
    }
}
