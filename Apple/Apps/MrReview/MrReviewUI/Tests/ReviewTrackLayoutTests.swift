@testable import MrReviewUI
import SwiftUI
import Testing

@MainActor
struct ReviewTrackLayoutTests {
    private let strip = MrReviewStylesheet.default.strip

    private func map(_ sizes: [Int], unit: ReviewMap<Int>.Unit = .file) -> ReviewMap<Int> {
        ReviewMap(sizes.enumerated().map { index, size in
            .init(id: index, title: "File", group: String(index), weight: size)
        }, unit: unit)
    }

    @Test(arguments: [0, 1, 2])
    func tinyFileHasScrubbableSpaceAtEitherEdgeAndInTheMiddle(_ active: Int) {
        var weights = [1000, 1500, 3000]
        weights[active] = 1
        let layout = ReviewTrackLayout(
            map: map(weights),
            width: 320,
            displayScale: 2,
            emphasis: .init(group: active),
            strip: strip,
        )
        let band = layout.segment(active)
        let width = band.upperBound - band.lowerBound
        #expect(width >= strip.minimumActiveWidth)
        let reserved = strip.minimumActiveWidth + strip.gap
        let surplus = layout.width - reserved - Double(weights.count - 1) * strip.filePitch
        let total = Double(weights.reduce(0, +))
        for i in weights.indices {
            let range = layout.segment(i)
            let minimum = i == active ? reserved : strip.filePitch
            let ideal = minimum + surplus * Double(weights[i]) / total
            // Rounding both boundaries can move the measured width by a pixel.
            #expect(abs(range.upperBound - range.lowerBound + strip.gap - ideal) <= 0.5)
        }
        for f in [0.0, 0.25, 0.5, 0.85, 1.0] {
            let point = band.lowerBound + f * width
            #expect(layout.candidates(at: point) == [active])
            let position = layout.fraction(at: point, in: active ..< active + 1)
            #expect(abs(position - f) < 0.0001)
        }
    }

    @Test(arguments: [[5, 4, 25], [7, 8, 35]])
    func tappingTheMiddleTickStartsTheSecondChange(_ weights: [Int]) {
        let layout = ReviewTrackLayout(
            map: map(weights),
            width: 320,
            displayScale: 2,
            emphasis: .init(group: 1),
            strip: strip,
        )
        let point = layout.point(in: 1, fraction: 0.5)
        #expect(layout.fraction(at: point, in: 1 ..< 2, changeTicks: [0.5]) == 0.5)
        #expect(layout.fraction(at: point - 0.01, in: 1 ..< 2, changeTicks: [0.5]) < 0.5)
    }

    @Test(arguments: [1.0, 2.0, 3.0])
    func expandedPageKeepsItsSectionBoundariesAndLocalFractions(_ scale: Double) throws {
        let map = ReviewMap<Int>([
            .init(id: 0, title: "A", group: "first", weight: 1000),
            .init(id: 1, title: "B", group: "current", weight: 1),
            .init(id: 2, title: "C", group: "current", weight: 6),
        ], unit: .page)
        let layout = ReviewTrackLayout(
            map: map,
            width: 300,
            displayScale: scale,
            emphasis: .init(group: 1),
            strip: strip,
        )
        let band = layout.segment(1)
        let tick = try #require(layout.visibleTicks(map.sectionTicks(1), in: 1).first)
        #expect(layout.index(at: tick.x - 0.01) == 1)
        #expect(layout.index(at: tick.x) == 2)
        #expect(layout.candidates(at: tick.x) == [1, 2])
        let x = (tick.x + band.upperBound) / 2
        #expect(abs(layout.fraction(at: x, in: 2 ..< 3) - 0.5) < 0.0001)
    }

    @Test func aJumpAndImmediateReversalKeepTheInterveningFilesInPlace() {
        let map = map([1, 500, 1, 500, 1])
        let first = ReviewTrackVector(group: 0)
        let last = ReviewTrackVector(group: 4)
        var step = last - first
        step.scale(by: 0.5)
        let midpoint = first + step
        func layout(_ emphasis: ReviewTrackVector) -> ReviewTrackLayout<Int> {
            ReviewTrackLayout(
                map: map,
                width: 320,
                displayScale: 2,
                emphasis: emphasis,
                strip: strip,
            )
        }
        let start = layout(first)
        let mid = layout(midpoint)
        let end = layout(last)
        #expect(start.segment(0).upperBound > mid.segment(0).upperBound)
        #expect(mid.segment(0).upperBound > end.segment(0).upperBound)
        let middle = mid.segment(2)
        #expect(middle.upperBound - middle.lowerBound == Double(strip.filePitch - strip.gap))
        for i in map.groups.indices {
            let band = mid.segment(i)
            let center = (band.lowerBound + band.upperBound) / 2
            #expect(mid.candidates(at: center).contains(i))
            if band.lowerBound < band.upperBound {
                #expect(mid.index(at: center) == i)
            }
        }
        #expect(layout(midpoint - step) == start)
    }

    @Test(arguments: [1.0, 2.0, 3.0])
    func absoluteBoundariesKeepLongComparisonsOnThePixelGrid(_ scale: Double) {
        // Page tracks keep every page even when hundreds share a small screen.
        let pages = map([2048] + Array(repeating: 7, count: 317) + [1024], unit: .page)
        let layout = ReviewTrackLayout(
            map: pages,
            width: 373.25,
            displayScale: scale,
            emphasis: .init(group: 0),
            strip: strip,
        )
        // Each of the 317 small pages occupies less than one point, with no gap.
        for i in 1 ... 317 {
            let segment = layout.segment(i)
            let start = (layout.width * pages.starts[i] * scale).rounded() / scale
            let end = (layout.width * pages.starts[i + 1] * scale).rounded() / scale
            #expect(segment == start ... end)
            let drawn = layout.visibleSegment(i)
            let center = (drawn.lowerBound + drawn.upperBound) / 2
            #expect(drawn.lowerBound < drawn.upperBound)
            #expect(layout.candidates(at: center).contains(i))
        }
    }

    @Test(arguments: [1.0, 2.0, 3.0])
    func sharedPixelsAtBothEndsKeepEveryFileInTheChooser(_ scale: Double) {
        let tiny = Array(repeating: 1, count: 12)
        let layout = ReviewTrackLayout(
            map: map(tiny + [1_000_000] + tiny, unit: .page),
            width: 320,
            displayScale: scale,
            emphasis: .init(group: tiny.count),
            strip: strip,
        )
        #expect(layout.candidates(at: 0.5 / scale) == Array(0 ... 12))
        #expect(layout.candidates(at: layout.width - 0.5 / scale) == Array(12 ... 24))
        #expect(layout.visibleSegment(0).lowerBound == 0)
        #expect(layout.visibleSegment(24).upperBound == layout.width)
    }

    @Test(arguments: [1.0, 2.0, 3.0])
    func pinAndChangeSelectionFollowTicksRoundedInEitherDirection(_ scale: Double) {
        let layout = ReviewTrackLayout(
            map: map([100]),
            width: 317,
            displayScale: scale,
            emphasis: .init(group: 0),
            strip: strip,
        )
        let ticks = [0.23, 0.47, 0.77]
        let visible = layout.visibleTicks(ticks, in: 0)
        #expect(visible.map(\.fraction) == ticks)
        for tick in visible {
            #expect(tick.x == layout.point(in: 0, fraction: tick.fraction))
            #expect(abs(tick.x * scale - (tick.x * scale).rounded()) < 0.0001)
            let at = layout.fraction(at: tick.x, in: 0 ..< 1, changeTicks: ticks)
            let before = layout.fraction(at: tick.x - 0.01, in: 0 ..< 1, changeTicks: ticks)
            #expect(at == tick.fraction)
            #expect(before < tick.fraction)
        }
    }

    @Test(arguments: [1.0, 2.0, 3.0])
    func shortAndLongEditsShareTheSurplusEvenWithALongDescription(_ scale: Double) {
        let files = map([2, 281, 17])
        let description = ReviewMap<Int>.Stop(id: -1, title: "Description", group: "", weight: 4000)
        let layout = ReviewTrackLayout(
            map: ReviewMap(files.stops, description: description),
            width: 485,
            displayScale: scale,
            emphasis: .init(group: 0),
            strip: strip,
        )
        let header = layout.segment(0)
        #expect(header.upperBound - header.lowerBound == Double(strip.minimumActiveWidth))
        let small = layout.segment(1)
        let large = layout.segment(2)
        #expect(large.upperBound - large.lowerBound > 5 * (small.upperBound - small.lowerBound))
        for i in 1 ... 3 {
            let center = layout.point(in: i, fraction: 0.5)
            #expect(layout.index(at: center) == i)
            #expect(layout.candidates(at: center) == [i])
            // A five-point segment can have an odd pixel count. Its midpoint
            // should land within half a display pixel of the geometric center.
            let band = layout.segment(i)
            let error = abs(layout.fraction(at: center, in: i ..< i + 1) - 0.5)
            #expect(error * (band.upperBound - band.lowerBound) <= 0.5 / scale + 0.001)
        }
    }

    @Test func changingFilesInTheSameSlotMovesTheHitTargetWithTheBand() throws {
        let files = map([2, 2, 281, 2, 2, 2, 2, 2, 2, 2, 2])
        let before = ReviewTrackWindow(map: files, index: 2, zoom: nil, capacity: 4)
        let after = ReviewTrackWindow(map: files, index: 3, zoom: nil, capacity: 4)
        let slot = try #require(after.selected)
        try #require(slot == before.selected)
        let start = ReviewTrackVector(starts: before.display)
        let end = ReviewTrackVector(starts: after.display)
        #expect(.zero + start == start)
        var half = end - start
        half.scale(by: 0.5)
        func layout(_ starts: ReviewTrackVector) -> ReviewTrackLayout<Int> {
            ReviewTrackLayout(
                map: after.display,
                width: 320,
                displayScale: 2,
                emphasis: .init(group: slot),
                projectedStarts: starts,
                strip: strip,
            )
        }
        let midpoint = layout(start + half)
        let edge = midpoint.segment(slot).lowerBound
        #expect(layout(start).segment(slot).lowerBound < edge)
        #expect(edge < layout(end).segment(slot).lowerBound)
        #expect(midpoint.index(at: edge - strip.gap) == slot - 1)
        #expect(midpoint.index(at: edge) == slot)
    }

    @Test func aLargeFileKeepsItsShareAndAnEmptyTrackHasNoTargets() {
        let layout = ReviewTrackLayout(
            map: map([3, 1]),
            width: 400,
            displayScale: 2,
            emphasis: .init(group: 0),
            strip: strip,
        )
        let reserved = strip.minimumActiveWidth + strip.gap
        let surplus = layout.width - reserved - strip.filePitch
        let expected = strip.minimumActiveWidth + 0.75 * surplus
        let band = layout.segment(0)
        #expect(abs(band.upperBound - band.lowerBound - expected) <= 0.25)
        let empty = ReviewTrackLayout(
            map: map([]),
            width: 0,
            displayScale: 2,
            emphasis: .init(group: 0),
            strip: strip,
        )
        #expect(empty.candidates(at: 0).isEmpty)
    }
}
