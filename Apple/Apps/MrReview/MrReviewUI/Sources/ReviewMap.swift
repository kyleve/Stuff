import Foundation

/// Keep geometry in source units. A fold or a different text width must not
/// move all the stops that follow it.
struct ReviewMap<Target: Hashable>: Equatable {
    struct Stop: Identifiable, Equatable {
        let id: Target
        let title: String
        let group: String
        let weight: Int
    }

    let stops: [Stop]
    let starts: [Double]

    enum Unit {
        case file
        case page
    }

    let unit: Unit
    let hasDescription: Bool
    var fileOffset: Int {
        hasDescription ? 1 : 0
    }

    let groups: [Range<Int>]
    let groupIndex: [Int]

    init(_ items: [Stop], unit: Unit = .file, description: Stop? = nil) {
        self.unit = unit
        hasDescription = description != nil
        let stops = description.map { [$0] + items } ?? items
        // A plan page has one review decision, even when it has many section stops.
        var groups: [Range<Int>] = []
        var indices: [Int] = []
        for i in stops.indices {
            if i == 0 || stops[i].group != stops[i - 1].group {
                groups.append(i ..< i + 1)
            } else {
                let last = groups.count - 1
                groups[last] = groups[last].lowerBound ..< i + 1
            }
            indices.append(groups.count - 1)
        }
        self.groups = groups
        groupIndex = indices
        self.stops = stops
        var total = 0.0
        let offsets = stops.map { stop in
            defer { total += Double(max(1, stop.weight)) }
            return total
        }
        starts = offsets.map { $0 / total } + [1]
    }

    func location(_ index: Int, fraction: Double) -> Double {
        guard stops.indices.contains(index) else { return 0 }
        return starts[index] + (starts[index + 1] - starts[index]) * min(1, max(0, fraction))
    }

    func fraction(_ x: Double, in range: Range<Int>) -> Double {
        let start = starts[range.lowerBound]
        let span = starts[range.upperBound] - start
        return span > 0 ? min(1, max(0, (x - start) / span)) : 0
    }

    /// Entering another section advances the same page segment.
    func localPosition(_ index: Int, fraction: Double) -> Double {
        let group = groups[groupIndex[index]]
        guard group.count > 1 else { return min(1, max(0, fraction)) }
        return self.fraction(location(index, fraction: fraction), in: group)
    }

    func sectionTicks(_ index: Int) -> [Double] {
        let group = groups[groupIndex[index]]
        return group.dropFirst().map { fraction(starts[$0], in: group) }
    }

    func distance(_ index: Int, percent: String) -> String {
        if index < fileOffset {
            return percent + " through description"
        }
        return percent + (unit == .file ? " through file" : " through page")
    }

    func position(_ index: Int) -> String {
        let group = groupIndex[index]
        switch unit {
            case .file:
                let count = groups.count - fileOffset
                if index < fileOffset {
                    return count == 1 ? "1 file" : "\(count) files"
                }
                return "File \(group + 1 - fileOffset)/\(count)"
            case .page:
                let sections = groups[group]
                let page = "Page \(group + 1)/\(groups.count)"
                guard sections.count > 1 else { return page }
                return page + " · Section \(index - sections.lowerBound + 1)/\(sections.count)"
        }
    }

    func index(_ x: Double) -> Int? {
        guard !stops.isEmpty else { return nil }
        var lo = 0, hi = stops.count
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if starts[mid] <= x {
                lo = mid
            } else {
                hi = mid
            }
        }
        return lo
    }
}
