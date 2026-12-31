import simd

extension simd_float4x4 {
    static func translation(_ position: SIMD3<Float>) -> simd_float4x4 {
        var result = matrix_identity_float4x4
        result.columns.3 = SIMD4(position, 1)
        return result
    }

    static func rotation(_ radians: Float, axis: SIMD3<Float>) -> simd_float4x4 {
        simd_float4x4(simd_quatf(angle: radians, axis: axis))
    }

    static func look(
        from eye: SIMD3<Float>,
        towards target: SIMD3<Float>,
        up: SIMD3<Float>,
    ) -> simd_float4x4 {
        let back = simd_normalize(eye - target)
        let right = simd_normalize(simd_cross(up, back))
        let vertical = simd_cross(back, right)
        return simd_float4x4(rows: [
            SIMD4(right, -simd_dot(right, eye)),
            SIMD4(vertical, -simd_dot(vertical, eye)),
            SIMD4(back, -simd_dot(back, eye)),
            SIMD4(0, 0, 0, 1),
        ])
    }

    /// Reversed depth keeps a pane of glass distinct from trim only a
    /// few millimetres behind it. Compute the reversed projection directly.
    /// Subtracting a rounded depth from one would lose that separation.
    static func perspective(degrees: Float, aspect: Float) -> simd_float4x4 {
        let near = NG_CAMERA_NEAR
        let far = NG_CAMERA_FAR
        let y = 1 / tan(degrees * .pi / 360)
        let d = near / (far - near)
        return simd_float4x4(columns: (
            SIMD4(y / aspect, 0, 0, 0),
            SIMD4(0, y, 0, 0),
            SIMD4(0, 0, d, -1),
            SIMD4(0, 0, d * far, 0),
        ))
    }

    static func shadow(
        center: SIMD3<Float>,
        light: SIMD3<Float>,
        width: Float,
        pixels: Int,
    ) -> simd_float4x4 {
        // Snap the light-space centre to texels so the road shadows do not
        // swim as the car moves. Leave room behind it for tall casters.
        let basis = look(from: .zero, towards: -light, up: [0, 1, 0])
        let focus = basis * SIMD4(center, 1)
        let step = width / Float(pixels)
        var matrix = simd_float4x4(diagonal: [2 / width, 2 / width, -1 / 256, 1])
        matrix.columns.3 = SIMD4(
            -round(focus.x / step) * step * 2 / width,
            -round(focus.y / step) * step * 2 / width,
            0.5 + focus.z / 256,
            1,
        )
        return matrix * basis
    }
}

extension Viewpoint {
    func projection(aspect: Float) -> simd_float4x4 {
        let perspective = simd_float4x4.perspective(degrees: verticalDegrees, aspect: aspect)
        let rotation = simd_float4x4.rotation(-roll, axis: [0, 0, 1])
        return perspective * rotation * simd_float4x4.look(
            from: eye,
            towards: target,
            up: [0, 1, 0],
        )
    }
}

extension Pose {
    var transform: simd_float4x4 {
        if self == .identity {
            return matrix_identity_float4x4
        }
        return .translation(position.atHeight(0)) * .rotation(-heading, axis: [0, 1, 0])
    }
}

extension Car {
    var chassis: simd_float4x4 {
        let base = simd_float4x4.translation(pose.position.atHeight(plane.height))
        let yaw = simd_float4x4.rotation(-pose.heading, axis: [0, 1, 0])
        let pitch = simd_float4x4.rotation(plane.pitch, axis: [1, 0, 0])
        let roll = simd_float4x4.rotation(plane.roll, axis: [0, 0, 1])
        return base * yaw * pitch * roll
    }

    func body(on suspension: Suspension) -> simd_float4x4 {
        let pitch = simd_float4x4.rotation(suspension.pitch, axis: [1, 0, 0])
        let roll = simd_float4x4.rotation(suspension.roll, axis: [0, 0, 1])
        return chassis * pitch * roll
    }
}

extension Drive {
    func transforms(joints: [SceneCatalog.Car.Pivot]) -> [Joint: simd_float4x4] {
        let chassis = car.chassis
        let body = car.body(on: suspension)
        // The exporter has applied the scale and baked the vertices in
        // chassis space. Each axle rotates about its own centre, then yaws
        // with its truck. Derive both from the same pivot, in any file order.
        func truck(_ end: Joint) -> simd_float4x4 {
            guard let pivot = joints.first(where: { $0.name == end }) else {
                preconditionFailure("Missing truck in a validated vehicle")
            }
            let heading = if car.journey != nil {
                end == .frontTruck ? car.rig.front.truck.heading : car.rig.rear.truck.heading
            } else {
                end == .frontTruck ? car.steer : -car.steer
            }
            let turn = simd_float4x4.rotation(-heading, axis: [0, 1, 0])
            return chassis * .translation(pivot.origin) * turn * .translation(-pivot.origin)
        }
        var transforms: [Joint: simd_float4x4] = [:]
        for joint in joints {
            let parent: simd_float4x4
            let turn: simd_float4x4
            switch joint.name {
                case .body:
                    transforms[joint.name] = body
                    continue
                case .frontInner:
                    transforms[joint.name] = body * car.rig.front.inner.transform
                    continue
                case .frontLink:
                    transforms[joint.name] = body * car.rig.front.link.transform
                    continue
                case .frontOuter:
                    transforms[joint.name] = body * car.rig.front.outer.transform
                    continue
                case .frontCab:
                    transforms[joint.name] = body * car.rig.front.cab.transform
                    continue
                case .rearInner:
                    transforms[joint.name] = body * car.rig.rear.inner.transform
                    continue
                case .rearLink:
                    transforms[joint.name] = body * car.rig.rear.link.transform
                    continue
                case .rearOuter:
                    transforms[joint.name] = body * car.rig.rear.outer.transform
                    continue
                case .rearCab:
                    transforms[joint.name] = body * car.rig.rear.cab.transform
                    continue
                case .frontLeft, .frontRight:
                    parent = chassis
                    let yaw = simd_float4x4.rotation(-car.steer, axis: [0, 1, 0])
                    turn = yaw * .rotation(-car.travel / car.spec.front.radius, axis: [1, 0, 0])
                case .rearLeft, .rearRight:
                    parent = chassis
                    turn = .rotation(-car.travel / car.spec.rear.radius, axis: [1, 0, 0])
                case .frontTruck, .rearTruck:
                    if car.spec.hinges != nil {
                        let end = joint.name == .frontTruck ? car.rig.front : car.rig.rear
                        transforms[joint.name] = body * end.truck.transform
                    } else {
                        transforms[joint.name] = truck(joint.name)
                    }
                    continue
                case .frontLeading, .frontTrailing:
                    parent = truck(.frontTruck)
                    turn = .rotation(-car.travel / car.spec.front.radius, axis: [1, 0, 0])
                case .rearLeading, .rearTrailing:
                    parent = truck(.rearTruck)
                    turn = .rotation(-car.travel / car.spec.rear.radius, axis: [1, 0, 0])
                case .leftLamp, .rightLamp:
                    parent = body
                    turn = .rotation(.pi * (suspension.opening - 1), axis: joint.axis)
                case .grip:
                    parent = body
                    let pull = car.pullingForward ? car.speed / car.spec.handling.maxSpeed : 0
                    turn = .rotation(0.43 * pull, axis: [1, 0, 0])
                case .trackBrake:
                    parent = body
                    turn = .rotation(car.brakes ? 0.38 : 0, axis: [1, 0, 0])
                case .steering:
                    parent = body
                    turn = .rotation(-car.steer * 12, axis: joint.axis)
            }
            transforms[joint.name] = parent * .translation(joint.origin) * turn *
                .translation(-joint.origin)
        }
        return transforms
    }
}
