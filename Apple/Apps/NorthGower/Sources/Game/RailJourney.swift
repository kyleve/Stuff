import simd

/// The cursor faces the front cab even when the train travels backwards.
/// Only a centre crossing sets the return route. Looking ahead, drawing
/// the map and placing the trucks all read the same switches without
/// changing them.
struct RailJourney {
    enum Command: Equatable {
        case left
        case right
        case cycle
    }

    struct Approach: Hashable {
        let line: Int
        let start: Bool
    }

    struct Junction {
        let approach: Approach
        let metres: Float
        let exits: [RailLine.Exit]
        let index: Int

        var selected: RailLine.Exit? {
            exits.isEmpty ? nil : exits[index]
        }
    }

    private struct Lock {
        let approach: Approach
        let index: Int
    }

    private struct Cursor {
        let line: Int
        let reverse: Bool
        var metres: Double
        var locked: Lock?

        func approach(backing: Bool) -> Approach {
            Approach(line: line, start: reverse != backing)
        }
    }

    private let lines: [RailLine]
    private let halfLength: Float
    private var cursor: Cursor
    private var settings: [Approach: Int] = [:]
    private(set) var backing = false

    init(near pose: Pose, length: Float, lines: [RailLine]) {
        self.lines = lines
        halfLength = length / 2
        // Leave both ends clear of a switch, including after a map jump.
        let margin = Double(length / 2) + 0.5
        var nearest: Cursor?
        var best = Float.infinity
        for (line, section) in lines.enumerated()
            where section.street != nil && section.length >= 2 * margin
        {
            let limit = section.length - margin
            for (a, b) in zip(section.points, section.points.dropFirst())
                where b.metres >= margin && a.metres <= limit
            {
                let delta = b.position - a.position
                let span = b.metres - a.metres
                // Project only onto this chord. Its extension can pass
                // much closer to a map pin than the actual curved rail.
                let along = Double(simd_dot(pose.position - a.position, delta)) / span
                let metres = min(limit, b.metres, max(margin, a.metres, a.metres + along))
                let p = a.position + Float((metres - a.metres) / span) * delta
                let turn = pose.heading - atan2(delta.x, -delta.y)
                let score = simd_distance(pose.position, p) + 3 * abs(sin(turn))
                if score < best {
                    nearest = Cursor(line: line, reverse: cos(turn) < 0, metres: metres)
                    best = score
                }
            }
        }
        guard let nearest else { preconditionFailure("No boarding track in validated railway") }
        cursor = nearest
    }

    private func junction(from point: Cursor, backing: Bool, distance: Double) -> Junction {
        let approach = point.approach(backing: backing)
        let line = lines[point.line]
        let exits = approach.start ? line.start : line.end
        let gap = approach.start ? point.metres : line.length - point.metres
        let occupied = point.locked.flatMap { $0.approach == approach ? $0.index : nil }
        let index = occupied ?? settings[approach] ?? exits.indices
            .min { abs(exits[$0].turn) < abs(exits[$1].turn) } ?? 0
        return Junction(
            approach: approach,
            metres: Float(distance + gap),
            exits: exits,
            index: index,
        )
    }

    private func entering(_ exit: RailLine.Exit, backing: Bool) -> Cursor {
        Cursor(
            line: exit.line,
            reverse: exit.reverse != backing,
            metres: exit.reverse ? lines[exit.line].length : 0,
        )
    }

    var nextSwitch: Junction {
        junctionAhead(backing: backing, overhang: halfLength)
    }

    private func junctionAhead(backing: Bool, overhang: Float) -> Junction {
        var point = cursor
        var distance = -Double(overhang)
        while true {
            let next = junction(from: point, backing: backing, distance: distance)
            guard let exit = next.selected else {
                // Snap sub-millimetre remainders at a buffer to zero so
                // holding the pedal cannot keep adding trip distance.
                return Junction(
                    approach: next.approach,
                    metres: next.metres < 0.001 ? 0 : next.metres,
                    exits: [],
                    index: 0,
                )
            }
            // A switch under the train is locked until the tail clears.
            if next.metres > 0 || overhang == 0, next.exits.count > 1 {
                return next
            }
            distance = Double(next.metres)
            point = entering(exit, backing: backing)
        }
    }

    mutating func select(_ command: Command) {
        let next = nextSwitch
        guard !next.exits.isEmpty else { return }
        let target = switch command {
            case .left: max(0, next.index - 1)
            case .right: min(next.exits.count - 1, next.index + 1)
            case .cycle: (next.index + 1) % next.exits.count
        }
        guard target != next.index else { return }
        // A loop can bring the same switch back as the next choice.
        // Keep this visit's route under the nose until the centre
        // crosses or the driver backs clear of the points.
        let current = junction(from: cursor, backing: backing, distance: 0)
        if current.approach == next.approach, current.metres <= halfLength {
            cursor.locked = Lock(approach: current.approach, index: current.index)
        }
        settings[next.approach] = target
    }

    /// Keep the markers on the committed curve even when the driver
    /// has already set another switch farther down the line.
    var litCurve: Int? {
        if lines[cursor.line].street == nil,
           let back = junction(from: cursor, backing: !backing, distance: 0).selected
        {
            let previous = entering(back, backing: !backing)
            if junction(from: previous, backing: backing, distance: 0).exits.count > 1 {
                return cursor.line
            }
        }
        // Look through an unlit bend. On Fourth Line the straight
        // between two junctions can be shorter than a single cab.
        return junctionAhead(backing: backing, overhang: 0).selected?.line
    }

    private mutating func walk(_ delta: Float, commit: Bool) {
        let reverse = delta < 0
        var left = abs(Double(delta))
        while left > 0 {
            let end = cursor.approach(backing: reverse)
            let gap = end.start ? cursor.metres : lines[cursor.line].length - cursor.metres
            guard left > gap,
                  let exit = junction(from: cursor, backing: reverse, distance: 0).selected
            else {
                cursor.metres += (end.start ? -1 : 1) * min(left, gap)
                if let lock = cursor.locked {
                    let gap = lock.approach.start ? cursor.metres : lines[cursor.line]
                        .length - cursor.metres
                    if gap > Double(halfLength) {
                        cursor.locked = nil
                    }
                }
                return
            }
            left -= gap
            cursor = entering(exit, backing: reverse)
            if commit {
                let previous = junction(from: cursor, backing: !reverse, distance: 0)
                if previous.exits.count > 1 {
                    settings[previous.approach] = previous.exits.firstIndex { $0.line == end.line }
                }
            }
        }
    }

    func pose(at delta: Float) -> Pose {
        var copy = self
        copy.walk(delta, commit: false)
        let point = copy.cursor
        var pose = lines[point.line].pose(at: point.metres)
        pose.heading = (pose.heading + (point.reverse ? .pi : 0)).wrappedAngle
        return pose
    }

    func routePreview() -> [SIMD2<Float>] {
        let next = nextSwitch
        let reach = halfLength + next.metres + (next.exits.isEmpty ? 0 : 75)
        let steps = Int(ceil(reach / 5))
        let step = (backing ? -reach : reach) / Float(steps)
        return (0 ... steps).map { pose(at: Float($0) * step).position }
    }

    func safeSpeed(_ speed: Float) -> Float {
        guard speed != 0 else { return 0 }
        let sign: Float = speed < 0 ? -1 : 1
        let next = junctionAhead(backing: speed < 0, overhang: halfLength)
        // Service braking at 4 m/s². Inspect only the selected route,
        // leaving a short crawl into a buffer on the final step.
        var squared = speed * speed
        if next.exits.isEmpty {
            squared = min(squared, max(0.25, 8 * next.metres))
        }
        if squared > 36 {
            var s = -halfLength
            var heading = pose(at: s * sign).heading
            while s < halfLength + squared / 8 {
                let tangent = pose(at: (s + 10) * sign).heading
                let bend = abs((tangent - heading).wrappedAngle)
                if bend > 0.01 {
                    squared = min(squared, 40 / bend + 8 * max(0, s - halfLength))
                }
                heading = tangent
                s += 10
            }
        }
        return sign * sqrt(squared)
    }

    mutating func roll(_ delta: Float) -> (distance: Float, stopped: Bool) {
        guard delta != 0 else { return (0, false) }
        backing = delta < 0
        let next = nextSwitch
        let stop = next.exits.isEmpty && next.metres <= abs(delta)
        let distance = stop ? (backing ? -next.metres : next.metres) : delta
        walk(distance, commit: true)
        return (distance, stop)
    }
}
