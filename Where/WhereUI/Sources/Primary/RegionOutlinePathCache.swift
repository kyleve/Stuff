import RegionKit
import SwiftUI
import Synchronization
import WhereCore

/// Keep the path and the projection used for visit dots together, even when
/// the same country is displayed with two different sets of islands.
actor RegionOutlinePathCache {
    private struct Rendered {
        let path: Path
        let projection: RegionArtworkProjection
    }

    /// A newly mounted list row can draw before its task runs. Only dictionary
    /// access takes the lock. Loading and drawing stay outside it.
    private let paths = Mutex<[RegionArtwork.Key: Rendered]>([:])

    func path(for region: Region, resolution: RegionArtwork.Resolution) async -> Path {
        await rendered(.init(region: region, resolution: resolution))?.path ?? Path()
    }

    nonisolated func cachedPickerPath(for region: Region) -> Path? {
        paths.withLock { $0[.picker(region)]?.path }
    }

    func pickerPath(for region: Region) async -> Path {
        await rendered(.picker(region))?.path ?? Path()
    }

    private func rendered(_ key: RegionArtwork.Key) async -> Rendered? {
        if let cached = paths.withLock({ $0[key] }) {
            return cached
        }
        let artwork: RegionArtwork
        do {
            guard let loaded = try await RegionArtwork.load(for: key) else { return nil }
            artwork = loaded
        } catch is CancellationError {
            return nil
        } catch {
            assertionFailure("Unexpected region simplification failure: \(error)")
            return nil
        }
        // Another request may have finished while this one waited for geometry.
        if let cached = paths.withLock({ $0[key] }) {
            return cached
        }
        let result = Rendered(path: artwork.path, projection: artwork.projection)
        guard !Task.isCancelled else { return nil }
        paths.withLock { $0[key] = result }
        return result
    }

    #if DEBUG
        /// Loads the paths a snapshot will draw into this cache before capture.
        func prewarm(_ regions: [Region], at resolutions: [RegionArtwork.Resolution]) async {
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
        let key = RegionArtwork.Key.watermark(region, including: points.lazy.map(\.coordinate))
        guard let artwork = await rendered(key), !Task.isCancelled else { return (Path(), []) }
        let projected = points.map {
            RegionLocationConstellationLayout.Point(
                position: artwork.projection.point(for: $0.coordinate),
                horizontalAccuracy: $0.horizontalAccuracy,
            )
        }
        return (artwork.path, projected)
    }
}

extension EnvironmentValues {
    /// The scene/root-owned render cache. Optional only so a component rendered
    /// without `whereBroadwayRoot()` can fall back to its symbol treatment.
    @Entry var regionOutlinePathCache: RegionOutlinePathCache?
}
