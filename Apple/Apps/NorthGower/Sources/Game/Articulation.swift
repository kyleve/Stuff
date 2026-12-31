import simd

extension Pose {
    static let identity = Pose(x: 0, z: 0, heading: 0)

    func placing(_ part: Pose) -> Pose {
        guard part != .identity else { return self }
        let point = offset(right: part.x, forward: -part.z)
        return Pose(x: point.x, z: point.y, heading: heading + part.heading)
    }

    fileprivate func turned(by angle: Float, around pivot: Float) -> Pose {
        let pin = offset(right: 0, forward: pivot)
        let direction = heading + angle
        let origin = pin + direction.offset(right: 0, forward: -pivot)
        return Pose(x: origin.x, z: origin.y, heading: direction)
    }
}

/// One wheelbase of track, ordered rear to front. Curvature is measured
/// in radians per metre in the tram's forward direction, even in reverse.
struct Articulation: Equatable {
    private struct Arc: Equatable {
        var length, curvature: Float
    }

    struct Motion {
        let rig: Articulation
        let yaw: Float
    }

    struct End: Equatable {
        let inner, link, outer, cab, truck: Pose

        fileprivate init() {
            inner = .identity
            link = .identity
            outer = .identity
            cab = .identity
            truck = .identity
        }

        func axle(_ axle: VehicleSpec.Axle) -> Pose {
            let point = truck.offset(right: 0, forward: -axle.z)
            return Pose(x: point.x, z: point.y, heading: truck.heading)
        }

        /// The outboard truck follows the track tangent. On a single-joint
        /// car the cab spans the two trucks, so it faces along their chord.
        /// On the 15G the truck and cab move together after a suspended link.
        init(pins: VehicleSpec.Hinges.Link?, half: Float, side: Float, angle: Float, first: Float) {
            let a = pins?.inner ?? 0
            let b = pins?.outer ?? half
            let second = angle - first
            let section = Pose.identity.turned(by: first, around: side * a)
            truck = section.turned(by: second, around: side * b)
            if pins == nil {
                inner = .identity
                link = .identity
                outer = .identity
                cab = section
            } else {
                inner = Pose.identity.turned(by: first / 2, around: side * a)
                link = section
                outer = section.turned(by: second / 2, around: side * b)
                cab = truck
            }
        }
    }

    static let straight = Articulation(track: [], front: End(), rear: End())
    private let track: [Arc]
    let front, rear: End

    static func guided(front: End, rear: End) -> Self {
        Self(track: [], front: front, rear: rear)
    }

    var isStraight: Bool {
        // Guided cars get their pose from the rails and never have a
        // steering history. Their cabs can still swing into a building.
        self == .straight
    }

    /// Extend the track at the leading axle and drop the same distance
    /// from the other end. A rejected move must preserve the previous track.
    private func rolling(wheelbase: Float, distance: Float, curvature: Float) -> [Arc] {
        var arcs = track.isEmpty ? [Arc(length: wheelbase, curvature: 0)] : track
        if distance < 0 {
            arcs.reverse()
        }
        var remaining = abs(distance)
        while let first = arcs.first, remaining >= first.length {
            remaining -= arcs.removeFirst().length
        }
        if !arcs.isEmpty {
            arcs[0].length -= remaining
        }

        // Keep at most a quarter metre of changing curvature per sample.
        // Creeping forward must not save an arc for every physics tick.
        let sampleLength: Float = 0.25
        let sample = min(wheelbase, abs(distance))
        if let last = arcs.last,
           last.curvature == curvature || last.length + sample <= sampleLength
        {
            let length = last.length + sample
            let turn = last.length * last.curvature + sample * curvature
            arcs[arcs.count - 1] = Arc(length: length, curvature: turn / length)
        } else {
            arcs.append(Arc(length: sample, curvature: curvature))
        }
        if distance < 0 {
            arcs.reverse()
        }
        return arcs
    }

    /// A heading change at distance s from the centre shifts the outer
    /// pivot sideways by about (pin - s) times that angle. The cab or
    /// suspended link follows the chord between the two pivots.
    private func following(
        _ arcs: [Arc],
        hinges: VehicleSpec.Hinges,
        half: Float,
        side: Float,
    ) -> End {
        var start = -half
        let pin = hinges.link?.outer ?? half
        var turn: Float = 0
        var shift: Float = 0
        for arc in arcs {
            let stop = start + arc.length
            let from = max(0, side * start)
            let to = max(0, side * stop)
            let angle = (to - from) * arc.curvature
            turn += angle
            shift += angle * (pin - (from + to) / 2)
            start = stop
        }
        let first = shift / (pin - (hinges.link?.inner ?? 0))
        return End(pins: hinges.link, half: half, side: side, angle: turn, first: first)
    }

    func bending(spec: VehicleSpec, distance: Float, yaw: Float) -> Motion {
        guard distance != 0 else { return Motion(rig: self, yaw: 0) }
        guard let hinges = spec.hinges else { return Motion(rig: self, yaw: yaw) }
        // The tightest S reverses curvature at the opposite pin. Integrate
        // |pin - s| over half the wheelbase to bound steering there. Clipping
        // a hinge afterwards would force the wheels to skid sideways.
        let half = spec.wheelbase / 2
        func reach(_ pin: Float) -> Float {
            (pin * pin + (half - pin) * (half - pin)) / 2
        }
        let limit: Float = if let link = hinges.link {
            hinges.limit * (link.outer - link.inner) / max(reach(link.inner), reach(link.outer))
        } else {
            hinges.limit / half
        }
        // The steering spring decays asymptotically. Ignore sub-millimetre
        // departures from a straight line over the length of the tram.
        let straightThreshold: Float = 0.000001 // radians per metre
        let curvature = abs(yaw / distance) < straightThreshold ? 0 : (yaw / distance).clamped(
            -limit,
            limit,
        )
        if curvature == 0, isStraight {
            return Motion(rig: self, yaw: 0)
        }
        let arcs = rolling(wheelbase: spec.wheelbase, distance: distance, curvature: curvature)
        let rig = arcs.contains { $0.curvature != 0 } ? Self(
            track: arcs,
            front: following(arcs, hinges: hinges, half: half, side: 1),
            rear: following(arcs, hinges: hinges, half: half, side: -1),
        ) : .straight
        // Only the part of the leading truck's turn reaching the centre
        // rotates the chassis. The rest stays in the leading joints.
        let before = distance > 0 ? front : rear
        let after = distance > 0 ? rig.front : rig.rear
        return Motion(
            rig: rig,
            yaw: before.truck.heading + curvature * distance - after.truck.heading,
        )
    }

    func section(at forward: Float, hinges: VehicleSpec.Hinges) -> Pose {
        guard abs(forward) > (hinges.link?.inner ?? 0) else { return .identity }
        let end = forward > 0 ? front : rear
        guard let link = hinges.link else { return end.cab }
        return abs(forward) <= link.outer ? end.link : end.cab
    }
}
