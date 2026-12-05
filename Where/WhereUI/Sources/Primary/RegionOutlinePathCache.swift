import Foundation
import RegionKit
import SwiftUI
import Synchronization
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

    /// Select whole land components across a gap in open water. The projection
    /// fits their actual bounds and preserves coastlines and holes.
    private enum Frame: Hashable {
        case complete
        case eastOf(Double)

        private static let nearIberia = Frame.eastOf(-11)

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
            switch self {
                case .complete: true
                case let .eastOf(longitude): coordinate.longitude >= longitude
            }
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

    // A newly mounted list row can draw before its task runs. Allow a synchronous
    // hit on the finished path. Only dictionary access takes the lock. Projection
    // and simplification remain on this actor, outside the critical section.
    private let paths = Mutex<[Key: Path]>([:])
    private var projections: [Footprint: RegionArtworkProjection] = [:]

    func path(for region: Region, resolution: Resolution) async -> Path {
        await path(
            for: Footprint(region: region, frame: Frame(region: region)),
            resolution: resolution,
        )
    }

    private nonisolated func pickerFootprint(for region: Region) -> Footprint {
        // At row size the distant northwestern islands shrink Hawaii to a speck.
        // The gap west of Niihau separates the main islands without cutting land.
        let frame: Frame = region.rawValue == "us-HI" ? .eastOf(-161) : Frame(region: region)
        return Footprint(region: region, frame: frame)
    }

    nonisolated func cachedPickerPath(for region: Region) -> Path? {
        let key = Key(footprint: pickerFootprint(for: region), resolution: .small)
        return cachedPath(for: key)
    }

    func pickerPath(for region: Region) async -> Path {
        await path(for: pickerFootprint(for: region), resolution: .small)
    }

    private nonisolated func cachedPath(for key: Key) -> Path? {
        paths.withLock { $0[key] }
    }

    private func path(for footprint: Footprint, resolution: Resolution) async -> Path {
        let key = Key(footprint: footprint, resolution: resolution)
        if let cached = cachedPath(for: key) {
            return cached
        }

        let source = await RegionGeometryCatalog.displayOutlines(for: footprint.region)
        guard !Task.isCancelled else { return Path() }
        // Another caller may have populated this key while the actor was
        // suspended on RegionKit's cache.
        if let cached = cachedPath(for: key) {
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
        paths.withLock { $0[key] = built }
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
