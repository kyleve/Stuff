import RegionKit
import SwiftUI
import Testing
import WhereCore
@testable import WhereUI

struct RegionOutlinePathCacheTests {
    @Test func cachesProgressivelySimplifiedPathsWithStableFraming() async throws {
        let alaska = try #require(Region(rawValue: "us-AK"))
        let cache = RegionOutlinePathCache()
        let full = await cache.path(for: alaska, resolution: .full)
        let medium = await cache.path(for: alaska, resolution: .medium)
        let small = await cache.path(for: alaska, resolution: .small)
        let micro = await cache.path(for: alaska, resolution: .micro)
        let repeatedMicro = await cache.path(for: alaska, resolution: .micro)

        #expect(!full.isEmpty)
        #expect(elementCount(full) > elementCount(medium))
        #expect(elementCount(medium) > elementCount(small))
        #expect(elementCount(small) > elementCount(micro))
        #expect(full.boundingRect == medium.boundingRect)
        #expect(medium.boundingRect == small.boundingRect)
        #expect(small.boundingRect == micro.boundingRect)
        #expect(repeatedMicro == micro)
    }

    @Test func everyMappedChoiceFitsItsPickerSlot() async throws {
        let cache = RegionOutlinePathCache()
        let style = WhereStylesheet.default.regionPicker
        let size = CGSize(width: style.icon.size, height: style.icon.size)
        for region in RegionCatalog.shared.all {
            let path = await cache.pickerPath(for: region)
            #expect(cache.cachedPickerPath(for: region) == path)
            let transform = try #require(
                RegionArtworkTransform(path: path, size: size, style: style.silhouette),
                "Missing picker silhouette for \(region.rawValue)",
            )
            let bounds = path.boundingRect
                .offsetBy(dx: transform.translation.x, dy: transform.translation.y)
                .applying(CGAffineTransform(scaleX: transform.scale, y: transform.scale))
            let inset = (style.silhouette.stroke?.width ?? 0) / 2
            #expect(CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
                .contains(bounds))
        }
    }

    @Test func hawaiiPickerFitsTheMainIslandsAndLeavesTheStampIntact() async throws {
        let hawaii = try #require(Region(rawValue: "us-HI"))
        let cache = RegionOutlinePathCache()
        let stamp = await cache.path(for: hawaii, resolution: .small)
        #expect(cache.cachedPickerPath(for: hawaii) == nil)
        let icon = await cache.pickerPath(for: hawaii)
        #expect(cache.cachedPickerPath(for: hawaii) == icon)
        let outlines = await RegionGeometryCatalog.displayOutlines(for: hawaii)
        let islands = outlines.filter { outline in
            outline.coordinates.contains { $0.longitude >= -161 }
        }
        #expect(islands.allSatisfy { $0.coordinates.allSatisfy { $0.longitude >= -161 } })
        let projection = try #require(RegionArtworkProjection(outlines: islands))
        #expect(icon.contains(projection.point(for: .init(latitude: 22.07, longitude: -159.5))))
        #expect(icon.contains(projection.point(for: .init(latitude: 19.6, longitude: -155.5))))
        #expect(icon.boundingRect.width < stamp.boundingRect.width)
        let repeated = await cache.path(for: hawaii, resolution: .small)
        #expect(repeated == stamp)
    }

    @Test func otherRegionHasNoPath() async {
        let cache = RegionOutlinePathCache()
        let path = await cache.path(for: .other, resolution: .full)
        #expect(path.isEmpty)
    }

    @Test func smallResolutionRetainsThinNewYorkGeography() async throws {
        let cache = RegionOutlinePathCache()
        let small = await cache.path(for: .newYork, resolution: .small)
        let outlines = await RegionGeometryCatalog.displayOutlines(for: .newYork)
        let projection = try #require(RegionArtworkProjection(outlines: outlines))
        // Sample the eastern end of Long Island and the open Atlantic south of
        // it. This guards the silhouette independently of the publisher's vertex count.
        #expect(small.contains(projection.point(for: .init(latitude: 40.97, longitude: -72.17))))
        #expect(!small.contains(projection.point(for: .init(latitude: 40.69, longitude: -72.18))))
    }

    @Test func offshoreTrackingFixProjectsOutsideTheDisplayedCardMask() async throws {
        let coast = Coordinate(latitude: 40.946, longitude: -73.067)
        let sound = Coordinate(latitude: 40.998, longitude: -73.066)
        let cache = RegionOutlinePathCache()
        let path = await cache.path(for: .newYork, resolution: .full)
        let locations = [coast, sound]
            .map { RegionDayPoint(coordinate: $0, horizontalAccuracy: 10) }
        let dots = await cache.watermark(for: .newYork, points: locations).points
        try #require(dots.count == 2)
        #expect(path.contains(dots[0].position))
        #expect(!path.contains(dots[1].position))
        #expect(RegionAttributor(for: [.newYork]).region(at: sound) == .newYork)
    }

    @Test(arguments: [
        (
            "pt",
            Coordinate(latitude: 38.72, longitude: -9.14),
            Coordinate(latitude: 37.78, longitude: -25.5)
        ),
        (
            "pt",
            Coordinate(latitude: 38.72, longitude: -9.14),
            Coordinate(latitude: 32.75, longitude: -16.95)
        ),
        (
            "es",
            Coordinate(latitude: 39.63, longitude: 2.85),
            Coordinate(latitude: 28.28, longitude: -16.62)
        ),
    ])
    func distantVisitsWidenOnlyTheWatermark(
        id: String,
        nearby: Coordinate,
        island: Coordinate,
    ) async throws {
        let region = try #require(Region(rawValue: id))
        let cache = RegionOutlinePathCache()
        let visits = [nearby, island].map { RegionDayPoint(coordinate: $0, horizontalAccuracy: 10) }
        let local = await cache.watermark(for: region, points: [visits[0]])
        let wide = await cache.watermark(for: region, points: visits)
        let hidden = await cache.watermark(for: region, points: [])
        let stamp = await cache.path(for: region, resolution: .small)
        let complete = await RegionGeometryCatalog.displayOutlines(for: region)
        let projection = try #require(RegionArtworkProjection(outlines: complete))

        #expect(local.path.boundingRect.width < wide.path.boundingRect.width)
        let dot = try #require(local.points.first)
        #expect(local.path.contains(dot.position))
        #expect(wide.points.map(\.position) == [nearby, island].map(projection.point(for:)))
        #expect(wide.points.allSatisfy { wide.path.contains($0.position) })
        #expect(hidden.path == local.path)
        #expect(hidden.points.isEmpty)
        #expect(stamp.boundingRect == local.path.boundingRect)
        #expect(RegionAttributor(for: [region]).region(at: island) == region)
    }

    @Test func microResolutionBoundsRepeatedBorderDetail() async {
        let cache = RegionOutlinePathCache()
        let micro = await cache.path(for: .newYork, resolution: .micro)

        #expect(!micro.isEmpty)
        #expect(
            elementCount(micro) <= 60,
            "The repeated eight-point border path should stay within its rendering budget.",
        )
    }

    private func elementCount(_ path: Path) -> Int {
        var count = 0
        path.forEach { _ in count += 1 }
        return count
    }
}
