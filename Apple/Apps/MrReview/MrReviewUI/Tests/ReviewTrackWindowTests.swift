import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ReviewTrackWindowTests {
    private let strip = MrReviewStylesheet.default.strip

    private func files(_ count: Int, description: Bool = true) -> ReviewMap<Int> {
        let stops = (1 ... count).map { i in
            ReviewMap<Int>.Stop(
                id: i,
                title: "File \(i)",
                group: String(i),
                weight: i == 2 ? 100_000 : 1,
            )
        }
        return ReviewMap(
            stops,
            description: description ? .init(id: 0, title: "PR description", group: "", weight: 1) :
                nil,
        )
    }

    @Test(arguments: [0, 1, 2, 93, 239, 240])
    func overviewPreservesOrderAndKeepsBothReadingTargetsSeparate(_ index: Int) throws {
        let map = files(240)
        for width in [280.0, 350.0, 780.0] {
            let capacity = strip.fileCapacity(width)
            let window = ReviewTrackWindow(map: map, index: index, zoom: nil, capacity: capacity)
            let selected = try #require(window.selected)
            #expect(window.ranges.count == capacity)
            #expect(window.ranges.flatMap { $0 } == Array(map.stops.indices))
            #expect(window.ranges.first == 0 ..< 1)
            #expect(window.ranges[selected] == index ..< index + 1)
            let layout = ReviewTrackLayout(
                map: window.display,
                width: width,
                displayScale: 3,
                emphasis: .init(group: selected),
                strip: strip,
            )
            let active = layout.segment(selected)
            #expect(active.upperBound - active.lowerBound >= strip.minimumActiveWidth - 0.01)
            for slot in window.ranges.indices {
                let band = layout.segment(slot)
                #expect(band.upperBound - band.lowerBound >= strip.filePitch - strip.gap - 0.01)
                let midpoint = layout.point(in: slot, fraction: 0.5)
                #expect(layout.index(at: midpoint) == slot)
                #expect(abs(midpoint * 3 - (midpoint * 3).rounded()) < 0.001)
            }
        }
    }

    @Test(arguments: [120, Int.max])
    func groupedAndZoomedWidthsReflectAllChanges(_ lastWeight: Int) throws {
        // Each group starts with a tiny change. Only the last file of the last
        // group is large. Files without a line count still contribute one unit.
        let weights = [1, 0, 0, 4, 1, 1, 4, 0, 1, lastWeight]
        let map = ReviewMap(weights.enumerated().map { i, weight in
            ReviewMap<Int>.Stop(id: i, title: "File \(i)", group: String(i), weight: weight)
        })
        let overview = ReviewTrackWindow(map: map, index: 0, zoom: nil, capacity: 4)
        let distant = try #require(overview.ranges.last)
        let zoom = ReviewTrackWindow(map: map, index: 0, zoom: distant, capacity: 4)
        let lastTotal = lastWeight == Int.max ? Int.max : 122
        #expect(overview.display.stops.map(\.weight) == [1, 6, 6, lastTotal])
        #expect(zoom.selected == nil)
        #expect(zoom.display.stops.map(\.id) == [7, 8, 9])

        for window in [overview, zoom] {
            let layout = ReviewTrackLayout(
                map: window.display,
                width: 320,
                displayScale: 2,
                emphasis: window.selected.map { .init(group: $0) } ?? .zero,
                strip: strip,
            )
            let last = try #require(window.ranges.indices.last)
            let small = layout.segment(last - 1)
            let large = layout.segment(last)
            #expect(large.upperBound - large.lowerBound > small.upperBound - small.lowerBound)
            #expect(layout.index(at: small.upperBound) == last - 1)
            #expect(layout.index(at: large.lowerBound) == last)
            #expect(layout.index(at: large.upperBound) == last)
        }
    }

    @Test(arguments: [true, false])
    func aDistantGroupDrillsDownWithoutInventingAPin(_ description: Bool) throws {
        let map = files(1017, description: description)
        let current = map.fileOffset
        var window = ReviewTrackWindow(map: map, index: current, zoom: nil, capacity: 4)
        let last = try #require(map.stops.indices.last)
        var range = try #require(window.ranges.last)
        while range.count > 1 {
            window = ReviewTrackWindow(map: map, index: current, zoom: range, capacity: 4)
            #expect(window.selected == nil)
            #expect(window.ranges.flatMap { $0 } == Array(range))
            let next = try #require(window.ranges.last)
            try #require(next.count < range.count)
            range = next
        }
        #expect(range == last ..< last + 1)
        #expect(window.display.stops.last?.id == map.stops[last].id)
    }

    @Test(arguments: [0, 1, 2, 93, 239, 240])
    func nearbyFilesAreIndividuallySelectableEvenAtTheEdges(_ index: Int) {
        let map = files(240)
        let range = ReviewTrackWindow.nearby(map: map, index: index, capacity: 8)
        let window = ReviewTrackWindow(map: map, index: index, zoom: range, capacity: 8)
        #expect(range.count == 8)
        #expect(!range.contains(0))
        #expect(range.contains(max(1, index)))
        #expect(window.ranges.allSatisfy { $0.count == 1 })
        #expect(window.display.stops.map(\.id) == map.stops[range].map(\.id))
    }

    @Test func anOutsizeChangeCannotEraseTheSmallFilesAroundIt() {
        let map = files(7)
        let width = strip.individualWidth(map.stops.count)
        let window = ReviewTrackWindow(map: map, index: 2)
        let layout = ReviewTrackLayout(
            map: window.display,
            width: width,
            displayScale: 2,
            emphasis: .init(group: 2),
            strip: strip,
        )
        for i in map.stops.indices {
            let point = layout.point(in: i, fraction: 0.5)
            #expect(layout.candidates(at: point) == [i])
            #expect(window.display.stops[i].id == map.stops[i].id)
        }
    }

    @Test(arguments: [1.0, 2.0, 3.0])
    func phoneKeepsTheDescriptionAndFortyThreeFilesIndividuallyScrubbable(_ scale: Double) {
        // #732 had 43 changed files. Give one most of the changed lines to
        // exercise the narrowest bands when a different file expands.
        let map = files(43)
        let width = 350.0
        #expect(strip.individualWidth(map.stops.count) <= width)
        #expect(strip.fileCapacity(width) >= map.stops.count)
        for active in [0, 1, 2, 22, 43] {
            let layout = ReviewTrackLayout(
                map: map,
                width: width,
                displayScale: scale,
                emphasis: .init(group: active),
                strip: strip,
            )
            for slot in map.stops.indices {
                let band = layout.segment(slot)
                let minimum = slot == active ? strip.minimumActiveWidth : strip.minimumFileWidth
                #expect(band.upperBound - band.lowerBound >= minimum - 0.001)
                #expect(layout.index(at: band.lowerBound) == slot)
                #expect(layout.index(at: band.upperBound) == slot)
                #expect(layout.index(at: layout.point(in: slot, fraction: 0.5)) == slot)
            }
            // Check both sides of the gaps too. A slow scrub should never
            // turn a preview into a chooser when the finger lifts.
            var visited = Set<Int>()
            for pixel in 0 ..< Int(width * scale) {
                let x = Double(pixel) / scale
                guard let preview = layout.index(at: x),
                      layout.candidates(at: x) == [preview]
                else {
                    Issue.record("Preview and release disagree at pixel \(pixel)")
                    return
                }
                visited.insert(preview)
            }
            #expect(visited == Set(map.stops.indices))
        }
    }

    @Test(arguments: [1, 2, 3])
    func adjacentFilesKeepEveryMarkerInsideTheirOwnColumn(_ count: Int) {
        let map = files(43)
        let layout = ReviewTrackLayout(
            map: map,
            width: 350,
            displayScale: 2,
            emphasis: .init(group: 2),
            strip: strip,
        )
        for file in [1, 2, 3] {
            let band = layout.segment(file)
            let rect = CGRect(
                x: band.lowerBound,
                y: (strip.target - strip.selectedHeight) / 2,
                width: band.upperBound - band.lowerBound,
                height: strip.selectedHeight,
            )
            let markers = (0 ..< count).map { strip.markerFrame($0, count: count, above: rect) }
            for (i, marker) in markers.enumerated() {
                #expect(marker.minX >= rect.minX && marker.maxX <= rect.maxX)
                #expect(marker.minY >= 0 && marker.maxY < rect.minY)
                #expect(marker.width == strip.markerDiameter)
                #expect(!markers.prefix(i).contains(where: { $0.intersects(marker) }))
            }
            if count > 1 {
                #expect((markers[0].midX == markers[1].midX) == (file != 2))
            }
        }
    }

    @Test func aShorterComparisonCannotReuseAnOutOfBoundsRange() {
        let map = files(15)
        let window = ReviewTrackWindow(map: map, index: 10, zoom: 5 ..< 29, capacity: 7)
        #expect(window.ranges.flatMap { $0 } == Array(map.stops.indices))
    }

    @Test func bucketCountsSeparateConfirmedPendingAndReturnedWork() {
        let map = files(5)
        let review = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
        let states: [ProgressState] = [.reviewed, .remaining, .skipped, .reviewed, .remaining]
        let rows = states.enumerated().map { offset, state in
            ProgressFile(
                path: "File \(offset + 1)",
                target: .init(
                    review: review,
                    fileID: String(offset + 1),
                    fingerprint: "f",
                    generation: UUID(),
                ),
                state: state,
                changed: offset == 1,
            )
        }
        let local = LocalProgress(
            snapshot: .init(review: review, version: UUID(), current: true, files: rows),
            pending: [.init(target: rows[3].target, action: .reset)],
            problems: [:],
            uncertain: [],
            accepted: [],
            paths: [:],
        )
        let summary = ReviewTrackSummary(
            map: map,
            range: 0 ..< 5,
            local: local,
            markers: [
                "1": .init(focusCount: 2, critical: true),
                "2": .init(focusCount: 1, critical: false),
                "4": .init(focusCount: 1, critical: true),
            ],
        )
        #expect(summary.reviewed == 1)
        #expect(summary.waiting == 1)
        #expect(summary.skipped == 1)
        #expect(summary.remaining == 1)
        #expect(summary.changed)
        #expect(summary.critical == 1)
        #expect(summary.focusCount == 2)
    }
}
