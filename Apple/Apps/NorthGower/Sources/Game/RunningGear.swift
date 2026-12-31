import simd

/// The links between pivots are rigid chords. On a curve the trucks
/// travel a little farther along the rails to keep those chords the
/// right length. Measure against the selected route on both sides of
/// the centre, even when the driver is backing through a switch.
struct RunningGear {
    let pose: Pose
    let rig: Articulation

    init(on run: RailJourney, spec: VehicleSpec) {
        let half = spec.wheelbase / 2
        if let hinges = spec.hinges {
            let center = run.pose(at: 0)
            let inner = hinges.link?.inner ?? 0
            let outer = hinges.link?.outer ?? half
            func end(_ side: Float) -> Articulation.End {
                let pin = center.offset(right: 0, forward: inner * side)
                var span = half
                var truck = run.pose(at: span * side)
                var joint = truck.offset(right: 0, forward: (outer - half) * side)
                for _ in 0 ..< 3 {
                    let error = outer - inner - simd_distance(pin, joint)
                    if abs(error) < 0.0001 {
                        break
                    }
                    span += error
                    truck = run.pose(at: span * side)
                    joint = truck.offset(right: 0, forward: (outer - half) * side)
                }
                let chord = side * (joint - pin)
                return Articulation.End(
                    pins: hinges.link,
                    half: half,
                    side: side,
                    angle: (truck.heading - center.heading).wrappedAngle,
                    first: (atan2(chord.x, -chord.y) - center.heading).wrappedAngle,
                )
            }
            pose = center
            rig = .guided(front: end(1), rear: end(-1))
        } else {
            var span = half
            var front = run.pose(at: span)
            var rear = run.pose(at: -span)
            for _ in 0 ..< 3 {
                let error = half - simd_distance(front.position, rear.position) / 2
                if abs(error) < 0.0001 {
                    break
                }
                span += error
                front = run.pose(at: span)
                rear = run.pose(at: -span)
            }
            let center = (front.position + rear.position) / 2
            let heading = atan2(front.x - rear.x, rear.z - front.z)
            pose = Pose(x: center.x, z: center.y, heading: heading)
            func truck(_ side: Float, _ point: Pose) -> Articulation.End {
                Articulation.End(
                    pins: nil,
                    half: half,
                    side: side,
                    angle: (point.heading - heading).wrappedAngle,
                    first: 0,
                )
            }
            rig = .guided(front: truck(1, front), rear: truck(-1, rear))
        }
    }
}
