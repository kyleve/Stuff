import SwiftUI

/// Animate the old and new segments directly. Animating the file number would
/// expand every file in between on a jump. A second jump can start mid-animation.
struct ReviewTrackVector: VectorArithmetic {
    private(set) var weights: [Int: Double]

    init(group: Int) {
        weights = [group: 1]
    }

    init(starts map: ReviewMap<some Hashable>) {
        weights = [:]
        for group in map.groups.indices {
            let start = map.trackStart(group)
            if start != 0 {
                weights[group] = start
            }
        }
    }

    private init() {
        weights = [:]
    }

    static let zero = Self()

    static func + (lhs: Self, rhs: Self) -> Self {
        var result = lhs
        for (group, weight) in rhs.weights {
            let sum = result[group] + weight
            result.weights[group] = sum == 0 ? nil : sum
        }
        return result
    }

    static func - (lhs: Self, rhs: Self) -> Self {
        var negative = rhs
        negative.scale(by: -1)
        return lhs + negative
    }

    mutating func scale(by rhs: Double) {
        weights = rhs == 0 ? [:] : weights.mapValues { $0 * rhs }
    }

    var magnitudeSquared: Double {
        weights.values.reduce(0) { $0 + $1 * $1 }
    }

    subscript(_ group: Int) -> Double {
        weights[group, default: 0]
    }
}

extension ReviewMap {
    /// The description has its own target. Only files share the surplus.
    fileprivate func trackStart(_ group: Int) -> Double {
        let start = starts[groups[group].lowerBound]
        return hasDescription ? fraction(start, in: fileOffset ..< stops.count) : start
    }
}

/// The map stays in source coordinates. Only the display and its hit targets
/// change when a file expands. Group boundaries are measured in points.
struct ReviewTrackLayout<Target: Hashable>: Equatable {
    let map: ReviewMap<Target>
    let width: Double
    private let displayScale: Double
    private let minimumTickSpacing: Double
    private let gap: Double
    private let projectedStarts: ReviewTrackVector?
    private let pitch: Double
    private let extra: [Int: Double]

    init(
        map: ReviewMap<Target>,
        width: Double,
        displayScale: Double,
        emphasis: ReviewTrackVector,
        projectedStarts: ReviewTrackVector? = nil,
        strip: MrReviewStylesheet.Strip,
    ) {
        self.map = map
        self.projectedStarts = projectedStarts
        self.displayScale = displayScale
        minimumTickSpacing = strip.selectedHeight / 2
        let width = (width * displayScale).rounded() / displayScale
        self.width = width
        let spacing = switch map.unit {
            case .file: strip.gap
            case .page: strip.pageGap
        }
        gap = min(spacing, max(0, width - strip.minimumActiveWidth - 1))
        let minimum = min(strip.minimumActiveWidth + gap, max(0, width - 1))
        // A resize can briefly expose more targets than fit. Keep the active
        // segment scrubbable while the overview regroups its neighbors.
        let neighbors = Double(max(1, map.groups.count - 1))
        pitch = map.unit == .file ? min(strip.filePitch, (width - minimum) / neighbors) : 0
        var extra = [Int: Double]()
        for (i, weight) in emphasis.weights where map.groups.indices.contains(i) {
            if map.unit == .file {
                extra[i] = weight * (minimum - pitch)
            } else {
                // Pages share the full track by source length. Only expand a
                // page if its natural share would be too small to scrub.
                let group = map.groups[i]
                let share = map.starts[group.upperBound] - map.starts[group.lowerBound]
                if share < 1, share * width < minimum {
                    extra[i] = weight * (minimum - share * width) / (1 - share)
                }
            }
        }
        self.extra = extra
    }

    func snapped(_ x: Double) -> Double {
        (x * displayScale).rounded() / displayScale
    }

    /// Round each absolute boundary once. Summing rounded widths would move
    /// the far end of a long comparison as the selected file expands.
    private func boundary(_ group: Int) -> Double {
        guard group < map.groups.count else { return width }
        let x = projectedStarts?[group] ?? map.trackStart(group)
        let available = width - pitch * Double(map.groups.count)
        let base = pitch * Double(group) + available * x
        let position = extra.reduce(base) { result, item in
            result + item.value * (item.key < group ? 1 - x : -x)
        }
        return snapped(position)
    }

    func segment(_ group: Int) -> ClosedRange<Double> {
        let start = boundary(group)
        let end = boundary(group + 1)
        // Give the leading side the odd pixel so two adjacent insets always
        // add up to one gap, even at 1x and 3x.
        let space = snapped(min(gap, max(0, end - start - 1)))
        let leading = snapped(space / 2)
        return snapped(start + leading) ... snapped(end - (space - leading))
    }

    /// Adjacent files can share a pixel. Keep their original hit boundaries
    /// so this minimum drawing width never pushes a later target aside.
    func visibleSegment(_ group: Int) -> ClosedRange<Double> {
        let band = segment(group)
        guard band.lowerBound == band.upperBound, width > 0 else { return band }
        let pixel = 1 / displayScale
        let start = min(band.lowerBound, width - pixel)
        return start ... (start + pixel)
    }

    func point(in group: Int, fraction: Double) -> Double {
        point(in: segment(group), fraction: fraction)
    }

    private func point(in band: ClosedRange<Double>, fraction: Double) -> Double {
        snapped(band.lowerBound + (band.upperBound - band.lowerBound) * fraction)
    }

    struct Tick {
        let x: Double
        let fraction: Double
    }

    func visibleTicks(_ ticks: [Double], in group: Int) -> [Tick] {
        guard !ticks.isEmpty else { return [] }
        let band = segment(group)
        var last = band.lowerBound
        return ticks.compactMap { fraction in
            let x = point(in: band, fraction: fraction)
            guard x - last >= minimumTickSpacing, band.upperBound - x >= minimumTickSpacing else {
                return nil
            }
            last = x
            return Tick(x: x, fraction: fraction)
        }
    }

    private func position(_ stop: Int, in group: Int) -> Double {
        let stops = map.groups[group]
        if stop == stops.lowerBound {
            return segment(group).lowerBound
        }
        if stop == stops.upperBound {
            return segment(group).upperBound
        }
        return point(in: group, fraction: map.fraction(map.starts[stop], in: stops))
    }

    /// Split gaps between neighboring files. Sections inside one page have
    /// no gap, so their actual tick marks are the hit boundaries.
    func index(at point: Double) -> Int? {
        guard width > 0, !map.stops.isEmpty else { return nil }
        // An odd gap pixel belongs to the leading inset. Move the hit
        // boundary by that same half pixel so the end pin stays in its file.
        let offset = pitch >= gap + 1 ? snapped(gap / 2) - gap / 2 : 0
        var lo = 0
        var hi = map.stops.count
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            let group = map.groupIndex[mid]
            let start = map.groups[group].lowerBound == mid ? boundary(group) + offset : position(
                mid,
                in: group,
            )
            if start <= point {
                lo = mid
            } else {
                hi = mid
            }
        }
        return lo
    }

    func fraction(at point: Double, in stops: Range<Int>, changeTicks: [Double] = []) -> Double {
        let group = map.groupIndex[stops.lowerBound]
        let start = position(stops.lowerBound, in: group)
        let end = position(stops.upperBound, in: group)
        guard point > start, end > start else { return 0 }
        guard point < end else { return 1 }
        var fraction = (point - start) / (end - start)
        // A change can round to either side of its source fraction. A tap on
        // its visible tick must enter that change and a tap before it must not.
        for tick in visibleTicks(changeTicks, in: group) {
            if point < tick.x {
                return min(fraction, tick.fraction.nextDown)
            }
            if point == tick.x {
                return tick.fraction
            }
            fraction = max(fraction, tick.fraction)
        }
        return fraction
    }

    func candidates(at point: Double) -> [Int] {
        // A file has its own visible span. Releasing close to the edge must
        // choose the same file the tooltip previewed, including in the gap.
        if map.unit == .file, pitch >= 1, let index = index(at: point) {
            return [index]
        }
        // Include both edges of the touched pixel as well as the usual
        // one-point target. Multiple stops can round to either edge.
        let left = min(point - 0.5, (point * displayScale).rounded(.down) / displayScale)
        let right = max(point + 0.5, (point * displayScale).rounded(.up) / displayScale)
        guard let first = index(at: left.nextDown),
              let last = index(at: right) else { return [] }
        return Array(first ... last)
    }
}
