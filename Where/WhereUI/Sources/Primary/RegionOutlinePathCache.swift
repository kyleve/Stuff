import Foundation
import RegionKit
import SwiftUI
import WhereCore

/// UI-owned cache of projected region paths at the four rendering fidelities
/// Where needs. RegionKit owns/caches source geometry and provides the stateless
/// simplifier; this actor owns display policy and SwiftUI render artifacts.
actor RegionOutlinePathCache {
    enum Resolution: Hashable {
        case full
        case medium
        case small
        case micro

        /// Maximum normalized deviation chosen for each target size. The small
        /// path preserves thin geography such as Long Island inside the stamp;
        /// the coarser micro path remains subpixel at the repeated border's
        /// eight-point glyph size.
        var tolerance: Double? {
            switch self {
                case .full: nil
                case .medium: 1 / 600
                case .small: 1 / 240
                case .micro: 1 / 60
            }
        }
    }

    /// The meridian at 11° W runs through open water between Iberia and
    /// all three distant island groups. Select whole land components so their
    /// coastlines and holes stay intact. The projection fits their actual bounds.
    private enum Frame: Hashable {
        case complete
        case nearIberia

        init(region: Region, points: [RegionDayPoint] = []) {
            switch region.rawValue {
                case "pt", "es":
                    self = points.allSatisfy { Self.nearIberia.includes($0.coordinate) }
                        ? .nearIberia : .complete
                default:
                    self = .complete
            }
        }

        func includes(_ coordinate: Coordinate) -> Bool {
            self == .complete || coordinate.longitude >= -11
        }
    }

    private struct Footprint: Hashable {
        let region: Region
        let frame: Frame
    }

    private struct Key: Hashable {
        let footprint: Footprint
        let resolution: Resolution
    }

    private var paths: [Key: Path] = [:]
    private var projections: [Footprint: RegionArtworkProjection] = [:]

    func path(for region: Region, resolution: Resolution) async -> Path {
        await path(
            for: Footprint(region: region, frame: Frame(region: region)),
            resolution: resolution,
        )
    }

    private func path(for footprint: Footprint, resolution: Resolution) async -> Path {
        let key = Key(footprint: footprint, resolution: resolution)
        if let cached = paths[key] {
            return cached
        }

        let source = await RegionGeometryCatalog.displayOutlines(for: footprint.region)
        guard !Task.isCancelled else { return Path() }
        // Another caller may have populated this key while the actor was
        // suspended on RegionKit's cache.
        if let cached = paths[key] {
            return cached
        }

        let fullOutlines = footprint.frame == .complete ? source : source.filter {
            $0.coordinates.contains(where: footprint.frame.includes)
        }
        guard let projection = projections[footprint] ??
            RegionArtworkProjection(outlines: fullOutlines)
        else { return Path() }
        projections[footprint] = projection
        let longestSide = max(
            projection.maximum.x - projection.minimum.x,
            projection.maximum.y - projection.minimum.y,
        )
        let minimumExtent = longestSide * (resolution.tolerance ?? 0)
        let outlines: [RegionOutline]
        do {
            if let tolerance = resolution.tolerance {
                let visible = try fullOutlines.filter {
                    try Task.checkCancellation()
                    return projection.reachesExtent(minimumExtent, ring: $0.coordinates)
                }
                outlines = try RegionGeometrySimplifier.simplify(
                    visible,
                    tolerance: tolerance,
                )
            } else {
                outlines = fullOutlines
            }
        } catch is CancellationError {
            return Path()
        } catch {
            assertionFailure("Unexpected region simplification failure: \(error)")
            return Path()
        }

        guard !Task.isCancelled else { return Path() }
        let built = projection.path(from: outlines, minimumHoleExtent: minimumExtent)
        paths[key] = built
        return built
    }

    #if DEBUG
        /// Loads the paths a snapshot will draw into this cache before capture.
        func prewarm(_ regions: [Region], at resolutions: [Resolution]) async {
            for region in regions {
                for resolution in resolutions {
                    guard !Task.isCancelled else { return }
                    _ = await path(for: region, resolution: resolution)
                }
            }
        }
    #endif

    /// Return the watermark and fixes together so an island visit changes
    /// both projections in the same refresh. Only geometry enters the cache.
    func watermark(
        for region: Region,
        points: [RegionDayPoint],
    ) async -> (path: Path, points: [RegionLocationConstellationLayout.Point]) {
        let footprint = Footprint(region: region, frame: Frame(region: region, points: points))
        let path = await path(for: footprint, resolution: .medium)
        guard !Task.isCancelled, let projection = projections[footprint] else { return (path, []) }
        let projected = points.map {
            RegionLocationConstellationLayout.Point(
                position: projection.point(for: $0.coordinate),
                horizontalAccuracy: $0.horizontalAccuracy,
            )
        }
        return (path, projected)
    }
}

extension EnvironmentValues {
    /// The scene/root-owned render cache. Optional only so a component rendered
    /// without `whereBroadwayRoot()` can fall back to its symbol treatment.
    @Entry var regionOutlinePathCache: RegionOutlinePathCache?
}
