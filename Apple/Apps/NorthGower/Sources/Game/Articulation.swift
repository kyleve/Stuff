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

/// The exported sections all start in straight chassis coordinates.
/// Work outwards from the centre so the same pins hold in reverse.
struct Articulation: Equatable {
    struct End: Equatable {
        let inner, link, outer, cab: Pose

        func axle(_ axle: VehicleSpec.Axle) -> Pose {
            let point = cab.offset(right: 0, forward: -axle.z)
            return Pose(x: point.x, z: point.y, heading: cab.heading)
        }

        init(inner: Float, outer: Float, angle: Float) {
            self.inner = Pose.identity.turned(by: angle / 2, around: inner)
            link = Pose.identity.turned(by: angle, around: inner)
            self.outer = link.turned(by: angle / 2, around: outer)
            cab = link.turned(by: angle, around: outer)
        }
    }

    static let straight = Articulation(inner: 0, outer: 0, angle: 0)

    let angle: Float
    let front, rear: End

    private init(inner: Float, outer: Float, angle: Float) {
        self.angle = angle
        front = End(inner: inner, outer: outer, angle: angle)
        rear = End(inner: -inner, outer: -outer, angle: -angle)
    }

    /// Each hinge takes half the turn between the centre and an outer truck.
    /// Ease in over distance so steering at a stop never swings the ends.
    func bending(spec: VehicleSpec, distance: Float, yaw: Float) -> Self {
        guard let hinges = spec.hinges, distance != 0 else { return self }
        let spacing = spec.wheelbase / 4
        let target = (yaw / distance * spacing).clamped(-hinges.limit, hinges.limit)
        let next = angle + (target - angle) * (1 - exp(-abs(distance) / (0.68 * spacing)))
        if abs(next) < 0.000001 {
            return .straight
        }
        return Self(inner: hinges.inner, outer: hinges.outer, angle: next)
    }

    func section(at forward: Float, hinges: VehicleSpec.Hinges) -> Pose {
        guard abs(forward) > hinges.inner else { return .identity }
        let end = forward > 0 ? front : rear
        return abs(forward) <= hinges.outer ? end.link : end.cab
    }
}
