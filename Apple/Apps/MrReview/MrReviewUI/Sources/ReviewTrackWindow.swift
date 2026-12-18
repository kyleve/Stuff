import SwiftUI

struct ReviewTrackMarker: Equatable {
    let focusCount: Int
    let critical: Bool
}

extension MrReviewStylesheet.Strip {
    /// The entire strip is one scrubber. Its height gives a finger room to
    /// drag while the individual file spans only need to remain visible.
    var filePitch: CGFloat {
        minimumFileWidth + gap
    }

    /// After reserving the active file, leave at least a tenth of the
    /// remaining width for the differences in line counts.
    private var neighborWidth: CGFloat {
        filePitch / 0.9
    }

    func individualWidth(_ count: Int) -> CGFloat {
        minimumActiveWidth + gap + CGFloat(max(0, count - 1)) * neighborWidth
    }

    func fileCapacity(_ width: CGFloat) -> Int {
        // A description, one current file and at least one group on either side.
        max(4, 1 + Int((width - minimumActiveWidth - gap) / neighborWidth))
    }
}

/// All ranges are indices in the original review. Zooming never changes the
/// reader's target. Even when exploring a distant range, the pin must only
/// appear if the current file really belongs to the displayed window.
struct ReviewTrackWindow<Target: Hashable>: Equatable {
    let display: ReviewMap<Target>
    let ranges: [Range<Int>]
    let selected: Int?
    let projected: Bool

    init(map: ReviewMap<Target>, index: Int) {
        display = map
        ranges = map.groups
        selected = map.groupIndex[index]
        projected = false
    }

    init(map: ReviewMap<Target>, index: Int, zoom: Range<Int>?, capacity: Int) {
        let all = map.fileOffset ..< map.stops.count
        let window = zoom
            .flatMap {
                all.contains($0.lowerBound) && $0.upperBound <= all.upperBound && !$0
                    .isEmpty ? $0 : nil
            }
        let files = window ?? all
        var parts = [Range<Int>]()
        if map.hasDescription, window == nil {
            parts.append(0 ..< 1)
        }

        let slots = min(files.count, max(4, capacity) - parts.count)
        if files.contains(index) {
            // Dividing each side independently avoids tiny overflow buckets
            // while keeping the selected file individually scrubbable.
            let before = index - files.lowerBound
            let after = files.upperBound - index - 1
            let count = slots - 1
            let left = if before == 0 || after == 0 {
                before == 0 ? 0 : count
            } else {
                min(
                    count - 1,
                    max(1, Int((Double(before * count) / Double(before + after)).rounded())),
                )
            }
            Self.partition(files.lowerBound ..< index, into: left, appendingTo: &parts)
            parts.append(index ..< index + 1)
            Self.partition(
                (index + 1) ..< files.upperBound,
                into: count - left,
                appendingTo: &parts,
            )
        } else {
            Self.partition(files, into: slots, appendingTo: &parts)
        }

        ranges = parts
        selected = parts.firstIndex { $0.contains(index) }
        projected = true
        let description = map.hasDescription && window == nil ? map.stops.first : nil
        let buckets = parts.dropFirst(description == nil ? 0 : 1)
        display = ReviewMap(buckets.map { part in
            let stop = map.stops[part.lowerBound]
            // Count binary and unknown changes just like an individual stop.
            // The sum of several valid file counts can exceed Int.max.
            let weight = map.stops[part].reduce(0) { total, file in
                total + min(Int.max - total, max(1, file.weight))
            }
            return .init(id: stop.id, title: stop.title, group: stop.group, weight: weight)
        }, description: description)
    }

    static func nearby(map: ReviewMap<Target>, index: Int, capacity: Int) -> Range<Int> {
        let count = min(map.stops.count - map.fileOffset, capacity)
        let start = min(map.stops.count - count, max(map.fileOffset, index - count / 2))
        return start ..< start + count
    }

    private static func partition(
        _ files: Range<Int>,
        into count: Int,
        appendingTo parts: inout [Range<Int>],
    ) {
        for i in 0 ..< count {
            let start = files.lowerBound + files.count * i / count
            let end = files.lowerBound + files.count * (i + 1) / count
            parts.append(start ..< end)
        }
    }
}
