import Foundation
import PeriscopeCore

/// Ordered, implicitly closed display rings. Their winding preserves holes.
/// The projection always covers the original frame, even at the coarsest size.
public struct RegionArtwork: Equatable, Sendable {
    public let projection: RegionArtworkProjection
    public let rings: [[Coordinate]]

    /// Raw values are part of the versioned artwork resource.
    public enum Resolution: UInt8, Sendable {
        case full = 0
        case medium = 1
        case small = 2
        case micro = 3

        /// Maximum deviation relative to the longest side. Small preserves
        /// Long Island in stamps. Micro stays subpixel in repeated borders.
        var tolerance: Double? {
            switch self {
                case .full: nil
                case .medium: 1 / 600
                case .small: 1 / 240
                case .micro: 1 / 60
            }
        }
    }

    enum Frame: UInt8, Sendable {
        case complete = 0
        case nearIberia = 1
        case mainHawaiianIslands = 2

        /// Each cutoff runs through open water. Select whole land components
        /// so their coastlines and holes stay intact.
        func includes(_ coordinate: Coordinate) -> Bool {
            switch self {
                case .complete: true
                case .nearIberia: coordinate.longitude >= -11
                case .mainHawaiianIslands: coordinate.longitude >= -161
            }
        }
    }

    public struct Key: Hashable, Sendable {
        let region: Region
        let resolution: Resolution
        var frame: Frame

        public init(region: Region, resolution: Resolution) {
            self.region = region
            self.resolution = resolution
            frame = ["pt", "es"].contains(region.rawValue) ? .nearIberia : .complete
        }

        public static func picker(_ region: Region) -> Self {
            var key = Self(region: region, resolution: .small)
            if region.rawValue == "us-HI" {
                key.frame = .mainHawaiianIslands
            }
            return key
        }

        public static func watermark(
            _ region: Region,
            including points: some Sequence<Coordinate>,
        ) -> Self {
            var key = Self(region: region, resolution: .medium)
            if key.frame != .complete, !points.allSatisfy(key.frame.includes) {
                key.frame = .complete
            }
            return key
        }
    }

    /// Full detail always comes from the original geometry. Smaller sizes
    /// decode one record on the caller’s rendering actor, falling back to the
    /// same simplification used by the generator if the resource is unavailable.
    public nonisolated(nonsending) static func load(for key: Key) async throws -> Self? {
        guard key.region != .other else { return nil }
        return try await load(for: key, archive: key.resolution == .full ? nil : archive)
    }

    nonisolated(nonsending) static func load(
        for key: Key,
        archive: RegionArtworkArchive?,
    ) async throws -> Self? {
        try Task.checkCancellation()
        if let archive {
            do {
                return try archive.artwork(for: key)
            } catch {
                RegionLog.geometryCatalog.artworkUnavailable(error: .restricted(
                    .errorDetails,
                    error,
                ))
            }
        }
        return try await fromSource(for: key)
    }

    private static let archive: RegionArtworkArchive? = {
        do {
            return try RegionArtworkArchive(data: RegionArtworkArchive.bundledData())
        } catch {
            RegionLog.geometryCatalog.artworkUnavailable(error: .restricted(.errorDetails, error))
            return nil
        }
    }()

    /// Full detail, recovery and the offline generator share one source implementation.
    @concurrent static func fromSource(for key: Key) async throws -> Self? {
        let source = await RegionGeometryCatalog.displayOutlines(for: key.region)
        try Task.checkCancellation()
        let outlines = key.frame == .complete ? source : source.filter {
            $0.coordinates.contains(where: key.frame.includes)
        }
        guard let projection = RegionArtworkProjection(outlines: outlines) else { return nil }
        let longestSide = max(
            projection.maximum.x - projection.minimum.x,
            projection.maximum.y - projection.minimum.y,
        )
        let extent = longestSide * (key.resolution.tolerance ?? 0)
        let drawable: [RegionOutline]
        if let tolerance = key.resolution.tolerance {
            let visible = try outlines.filter {
                try Task.checkCancellation()
                return projection.reachesExtent(extent, ring: $0.coordinates)
            }
            drawable = try RegionGeometrySimplifier.simplify(visible, tolerance: tolerance)
        } else {
            drawable = outlines
        }
        let rings = drawable.flatMap { outline in
            [outline.coordinates] + outline.holes.filter {
                projection.reachesExtent(extent, ring: $0)
            }
        }
        return Self(projection: projection, rings: rings)
    }
}
