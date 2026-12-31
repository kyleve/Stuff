import simd

/// Each pair of sections holds four independent tread edges. Never
/// connect the first and last slots when the ring wraps.
struct TyreTracks {
    private var last: Pose?
    private var cursor = 0
    private var metres: Float = 0
    private(set) var sections: [simd_float4x4] = []

    mutating func follow(_ car: Car, map: DrivingMap) {
        let pose = car.pose.placing(car.rig.rear.axle(car.spec.rear))
        guard let start = last else {
            last = pose
            return
        }
        let length = simd_distance(start.position, pose.position)
        guard length >= 0.28 else { return }
        // Half-metre spans follow steep banks even after a slow frame.
        let count = Int(ceil(length / 0.51))
        var previous = section(start, rear: car.spec.rear, map: map)
        for index in 1 ... count {
            let t = Float(index) / Float(count)
            let p = start.position + (pose.position - start.position) * t
            let current = Pose(
                x: p.x,
                z: p.y,
                heading: start.heading + (pose.heading - start.heading) * t,
            )
            metres += length / Float(count)
            let next = section(current, rear: car.spec.rear, map: map)
            if sections.count < 1024 {
                sections.append(previous)
                sections.append(next)
            } else {
                sections[cursor] = previous
                sections[cursor + 1] = next
                cursor = (cursor + 2) % sections.count
            }
            previous = next
        }
        last = pose
    }

    /// A raw terrain sample misses the raised deck on a bridge approach.
    /// Each column carries the actual tyre contact and its tread coordinate.
    private func section(_ pose: Pose, rear: VehicleSpec.Axle, map: DrivingMap) -> simd_float4x4 {
        func edge(_ side: Float, _ offset: Float) -> SIMD4<Float> {
            let point = pose.offset(
                right: side * rear.track / 2 + offset * rear.halfWidth,
                forward: 0,
            )
            return SIMD4(point.atHeight(map.height(at: point) + 0.012), metres / 0.37)
        }
        return simd_float4x4(columns: (edge(-1, -1), edge(-1, 1), edge(1, -1), edge(1, 1)))
    }
}
