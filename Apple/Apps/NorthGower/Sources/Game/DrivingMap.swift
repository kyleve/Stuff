import simd

/// The car probes its surroundings up to 120 times per second. Index
/// shapes by every 32 m square they overlap, including their clearance.
struct Neighbourhood<Element> {
    private var cells: [SIMD2<Int32>: [Element]] = [:]

    private func key(_ point: SIMD2<Float>) -> SIMD2<Int32> {
        SIMD2<Int32>(floor(point / 32))
    }

    subscript(_ point: SIMD2<Float>) -> [Element] {
        cells[key(point)] ?? []
    }

    mutating func insert(_ element: Element, from low: SIMD2<Float>, through high: SIMD2<Float>) {
        let a = key(low)
        let b = key(high)
        for z in a.y ... b.y {
            for x in a.x ... b.x {
                cells[SIMD2(x, z), default: []].append(element)
            }
        }
    }

    mutating func insert(_ element: Element, center: SIMD2<Float>, radius: Float) {
        insert(element, from: center - radius, through: center + radius)
    }

    mutating func insert(_ element: Element, enclosing path: [SIMD2<Float>]) {
        guard let first = path.first else { return }
        insert(element, from: path.reduce(first, simd_min), through: path.reduce(first, simd_max))
    }
}

private struct Segment {
    let start: SIMD2<Float>
    let edge: SIMD2<Float>
    let inverseLengthSquared: Float
    let radius: Float

    init(from a: SIMD2<Float>, to b: SIMD2<Float>, radius: Float) {
        start = a
        edge = b - a
        inverseLengthSquared = 1 / max(simd_length_squared(edge), .leastNormalMagnitude)
        self.radius = radius
    }

    func distanceSquared(to point: SIMD2<Float>) -> Float {
        simd_length_squared((point - start) - edge * fraction(of: point))
    }

    func fraction(of point: SIMD2<Float>) -> Float {
        (simd_dot(point - start, edge) * inverseLengthSquared).clamped(0, 1)
    }
}

private struct Street {
    let name: String
    let segment: Segment
    let starts: [Pose]
    let barriers: [Survey.Barrier]
}

private struct Post {
    let center: SIMD2<Float>
    let radiusSquared: Float
}

private struct Bank {
    let a, b: SIMD2<Float>
    let waterIndex: Int
}

private func crossesRay(from p: SIMD2<Float>, a: SIMD2<Float>, b: SIMD2<Float>) -> Bool {
    (a.y > p.y) != (b.y > p.y) && p.x < a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y)
}

private func contains(_ point: SIMD2<Float>, in path: [SIMD2<Float>]) -> Bool {
    guard var a = path.last else { return false }
    var inside = false
    for b in path {
        if crossesRay(from: point, a: a, b: b) {
            inside.toggle()
        }
        a = b
    }
    return inside
}

extension Survey.Obstacle {
    fileprivate func contains(_ point: SIMD2<Float>, clearance: Float) -> Bool {
        let delta = point - center
        if let radius {
            return simd_length(delta) < radius + clearance
        }
        let along = simd_dot(delta, SIMD2(cos(yaw), -sin(yaw)))
        let across = simd_dot(delta, SIMD2(sin(yaw), cos(yaw)))
        return abs(along) < width / 2 + clearance && abs(across) < depth / 2 + clearance
    }

    fileprivate var reach: Float {
        (radius ?? hypot(width, depth) / 2) + 1.2
    }
}

/// One local survey serves the driver, camera, map and reset picker.
/// Only actual streets participate in naming. Tapers, lots and driveways
/// support the tyres without attracting a tap on a parallel street.
struct DrivingMap {
    let survey: Survey
    let elevation: Elevation
    let barriers: [Survey.Barrier]
    private var streets: [Street] = []
    private var roads = Neighbourhood<Street>()
    private var drives = Neighbourhood<Segment>()
    private var lots = Neighbourhood<Survey.Lot>()
    private var paving = Neighbourhood<[SIMD2<Float>]>()
    private var slabs = Neighbourhood<Slab>()
    private var buildings = Neighbourhood<Survey.Obstacle>()
    private var yard = Neighbourhood<Survey.Obstacle>()
    private var posts = Neighbourhood<Post>()
    private var banks: [Int: [Bank]] = [:]

    init(survey: Survey, elevation: Elevation, trees: [Tree]) {
        self.survey = survey
        self.elevation = elevation
        barriers = survey.roads.flatMap(\.barriers)

        for road in survey.roads {
            for chord in road.segments {
                let a = chord.a
                let b = chord.b
                let segment = Segment(
                    from: a,
                    to: b,
                    radius: road.width / 2 + survey.drivingClearance,
                )
                let street = Street(
                    name: road.name,
                    segment: segment,
                    starts: chord.starts,
                    barriers: road.barriers,
                )
                streets.append(street)
                roads.insert(street, from: simd_min(a, b) - 18, through: simd_max(a, b) + 18)
            }
            if let circle = road.circle {
                let p = SIMD2(circle.x, circle.z)
                let r = circle.radius + survey.drivingClearance
                drives.insert(Segment(from: p, to: p, radius: r), center: p, radius: r)
            }
        }
        for strip in survey.strips + survey.merges {
            for (a, b) in zip(strip.path, strip.path.dropFirst()) {
                let r = strip.width / 2
                drives.insert(
                    Segment(from: a, to: b, radius: r),
                    from: simd_min(a, b) - r,
                    through: simd_max(a, b) + r,
                )
            }
        }
        for path in survey.paving {
            paving.insert(path, enclosing: path)
        }
        for lot in survey.lots {
            lots.insert(lot, enclosing: lot.outline)
        }
        for walkway in survey.walkways {
            let slab = Slab(walkway, ground: elevation)
            slabs.insert(slab, enclosing: slab.corners.map { SIMD2($0.x, $0.y) })
        }
        for wall in survey.buildings {
            buildings.insert(
                wall,
                center: wall.center,
                radius: wall.reach,
            )
        }
        for wall in survey.yard {
            yard.insert(wall, center: wall.center, radius: wall.reach)
        }
        for p in survey.poles {
            posts.insert(Post(center: p, radiusSquared: 0.8), center: p, radius: 1)
        }
        for tree in trees {
            let r = 0.72 + tree.height * 0.016
            let point = tree.center.ground
            posts.insert(Post(center: point, radiusSquared: r * r), center: point, radius: r)
        }
        // A ray to the east only needs edges crossing the current row.
        // Keep the sets separate so a hole in one creek cannot mask a pond.
        for (index, water) in survey.waterways.enumerated() {
            for ring in water.banks {
                guard let last = ring.last else { continue }
                var a = SIMD2(last.x, last.y)
                for vertex in ring {
                    let b = SIMD2(vertex.x, vertex.y)
                    for row in Self.row(min(a.y, b.y)) ... Self.row(max(a.y, b.y)) {
                        banks[row, default: []].append(Bank(a: a, b: b, waterIndex: index))
                    }
                    a = b
                }
            }
        }
    }

    private static func row(_ south: Float) -> Int {
        Int(floor(south / 8))
    }

    func water(at point: SIMD2<Float>) -> String? {
        guard let edges = banks[Self.row(point.y)] else { return nil }
        var inside: Int?
        for edge in edges where crossesRay(from: point, a: edge.a, b: edge.b) {
            if let inside, inside != edge.waterIndex {
                return survey.waterways[inside].name
            }
            inside = inside == nil ? edge.waterIndex : nil
        }
        return inside.map { survey.waterways[$0].name }
    }

    func height(at point: SIMD2<Float>) -> Float {
        let ground = elevation.surface(point)
        for slab in slabs[point] {
            if let top = slab.top(at: point) {
                return max(top, ground)
            }
        }
        return ground
    }

    func nearWall(_ point: SIMD2<Float>, clearance: Float) -> Bool {
        buildings[point].contains { $0.contains(point, clearance: clearance) }
    }

    func blocked(_ point: SIMD2<Float>) -> Bool {
        guard survey.bounds.contains(point) else { return true }
        let crossing = elevation.crossing(at: point)
        if crossing?
            .barrier == true || (crossing?.deck == nil && water(at: point) != nil)
        {
            return true
        }
        for barrier in barriers {
            let delta = point - barrier.center
            let right = barrier.restart.heading.offset(right: 1, forward: 0)
            if abs(simd_dot(delta, right)) < 6,
               abs(delta.y * right.x - delta.x * right.y) < 1.1
            {
                return true
            }
        }
        if nearWall(point, clearance: 0.8) {
            return true
        }
        if yard[point].contains(where: { $0.contains(point, clearance: 0.8) }) {
            return true
        }
        return posts[point].contains { simd_distance_squared(point, $0.center) < $0.radiusSquared }
    }

    func fits(_ pose: Pose, vehicle: Vehicle, rig: Articulation) -> Bool {
        let spec = survey.vehicles[vehicle]
        var part = Pose.identity
        var origin = pose
        var right = origin.heading.offset(right: 1, forward: 0)
        for probe in spec.probes {
            // Neighbouring probes usually share the same section and basis.
            if !rig.isStraight, let hinges = spec.hinges {
                let next = rig.section(at: probe.forward, hinges: hinges)
                if next != part {
                    part = next
                    origin = pose.placing(part)
                    right = origin.heading.offset(right: 1, forward: 0)
                }
            }
            let forward = SIMD2(right.y, -right.x)
            if blocked(origin.position + right * probe.right + forward * probe.forward) {
                return false
            }
        }
        return true
    }

    /// A restart seven metres from a closure is clear for the GT but
    /// can leave the rear cab of a train on the far side of the fence.
    func parkingPose(near pose: Pose, for vehicle: Vehicle) -> Pose {
        func clearSpace(_ origin: Pose) -> Pose? {
            if fits(origin, vehicle: vehicle, rig: .straight) {
                return origin
            }
            let length = survey.vehicles[vehicle].length
            for distance in stride(from: Float(1), through: length, by: 1) {
                for step in [distance, -distance] {
                    let point = origin.offset(right: 0, forward: step)
                    let candidate = Pose(x: point.x, z: point.y, heading: origin.heading)
                    if fits(candidate, vehicle: vehicle, rig: .straight) {
                        return candidate
                    }
                }
            }
            return nil
        }
        if let nearby = clearSpace(pose) {
            return nearby
        }
        if let street = roadStart(near: pose.position, within: .infinity),
           let onRoad = clearSpace(street.pose)
        {
            return onRoad
        }
        return survey.home
    }

    private func lot(at point: SIMD2<Float>) -> Survey.Lot? {
        lots[point].first { lot in
            contains(point, in: lot.outline) && !lot.islands.contains { contains(point, in: $0) }
        }
    }

    func isPaved(_ point: SIMD2<Float>) -> Bool {
        func overlaps(_ segment: Segment) -> Bool {
            segment.distanceSquared(to: point) <= segment.radius * segment.radius
        }
        return roads[point].contains { overlaps($0.segment) } ||
            drives[point].contains(where: overlaps) || paving[point].contains { contains(
                point,
                in: $0,
            ) } ||
            lot(at: point) != nil || elevation.crossing(at: point)?.deck != nil
    }

    func location(at point: SIMD2<Float>) -> String {
        if let bridge = elevation.crossing(at: point), let name = water(at: bridge.center),
           !name.isEmpty
        {
            return name
        }
        if let lot = lot(at: point) {
            return lot.name
        }
        return nearestStreet(to: point)?.name ?? "North Gower"
    }

    private func nearestStreet(to point: SIMD2<Float>) -> Street? {
        func nearest(_ candidates: [Street]) -> Street? {
            candidates
                .min {
                    $0.segment.distanceSquared(to: point) < $1.segment.distanceSquared(to: point)
                }
        }
        if let local = nearest(roads[point]),
           local.segment.distanceSquared(to: point) <= 18 * 18
        {
            return local
        }
        return nearest(streets)
    }

    func roadStart(near point: SIMD2<Float>, within distance: Float) -> Survey.Start? {
        // Sampled every two metres from the lane that owns each turn pocket.
        // Drive checks clearance for the selected vehicle when parking.
        guard let street = nearestStreet(to: point),
              street.segment.distanceSquared(to: point) <= distance * distance,
              !street.starts.isEmpty else { return nil }
        let fraction = street.segment.fraction(of: point)
        let center = street.segment.start + street.segment.edge * fraction
        // Evaluate the barrier at the exact point on the road. A tap beside
        // the lane or its nearest sample can fall outside the turnaround.
        let barrier = street.barriers.first {
            simd_distance_squared(center, $0.center) < $0.radius * $0.radius
        }
        let index = min(Int(fraction * Float(street.starts.count)), street.starts.count - 1)
        let pose = barrier?.restart ?? street.starts[index]
        return Survey.Start(name: street.name, pose: pose, pin: nil)
    }
}
