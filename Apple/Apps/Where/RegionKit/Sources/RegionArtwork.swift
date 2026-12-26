import Foundation

/// Ordered, implicitly closed display rings. Their winding preserves holes.
/// The projection always covers the original frame, even at the coarsest size.
public struct RegionArtwork: Equatable, Sendable {
    public let projection: RegionArtworkProjection
    public let rings: [[Coordinate]]

    public enum Resolution: String, Sendable {
        case full
        case medium
        case small
        case micro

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

    enum Frame: Sendable {
        case complete
        case nearIberia
        case mainHawaiianIslands

        static func preferred(for region: Region) -> Self {
            ["pt", "es"].contains(region.rawValue) ? .nearIberia : .complete
        }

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
            frame = .preferred(for: region)
        }

        /// The usual size names use the preferred frame. Only Hawaii's picker
        /// and wider Iberian watermarks need additional files.
        var filename: String {
            switch (frame, resolution) {
                case (.mainHawaiianIslands, .small): "small-main-islands"
                case (.complete, .medium)
                where Frame.preferred(for: region) != .complete:
                    "medium-wide"
                default: resolution.rawValue
            }
        }

        static func bundled(for region: Region) -> [Self] {
            let stamp = Self(region: region, resolution: .small)
            let picker = Self.picker(region)
            var watermark = Self(region: region, resolution: .medium)
            var keys = [Self(region: region, resolution: .micro), stamp, watermark]
            if picker != stamp {
                keys.append(picker)
            }
            if watermark.frame != .complete {
                watermark.frame = .complete
                keys.append(watermark)
            }
            return keys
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

    /// Preserve polygon membership for standard TWKB, including holes. Renderers
    /// consume the rings in the same order as the original display polygons.
    static func shapes(for key: Key, source: [RegionOutline]) throws
        -> (projection: RegionArtworkProjection, polygons: [[[Coordinate]]])?
    {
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
        let polygons = drawable.map { outline in
            [outline.coordinates] + outline.holes.filter {
                projection.reachesExtent(extent, ring: $0)
            }
        }
        return (projection, polygons)
    }
}
