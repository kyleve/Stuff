import simd

enum CameraMode: CaseIterable {
    case chase
    case driver
    case overhead

    var next: CameraMode {
        switch self {
            case .chase: .driver
            case .driver: .overhead
            case .overhead: .chase
        }
    }
}

struct Viewpoint: Equatable {
    let eye, target: SIMD3<Float>
    let roll: Float
    let verticalDegrees: Float
}

struct DrivingCamera {
    private(set) var mode = CameraMode.chase
    private enum Framing {
        case coupe
        case rail(orbit: Float, parked: Float, chase: Float)

        init(_ vehicle: Vehicle) {
            self = switch vehicle.family {
                case .opel: .coupe
                case .r68, .muni: .rail(orbit: -0.64, parked: 3.92, chase: 7.55)
                case .powell: .rail(orbit: 2.39, parked: 2.69, chase: 4.65)
                case .gvb15g: .rail(orbit: -0.43, parked: 2.87, chase: 8.4)
            }
        }
    }

    private var framing: Framing
    private var orbit: Float = 0
    private var height: Float = 2.77
    private var zoom: Float = 1
    private var showcase: Float = 0
    private var follow: Float
    private var clearance: Float?
    private var previousAspect: Float?
    private(set) var dragging = false
    private var framedByPlayer = false
    private var curbOrbit: Float?

    init(car: Car, map: DrivingMap) {
        framing = Framing(car.vehicle)
        follow = car.pose.heading
        reset(car: car, map: map)
    }

    mutating func reset(car: Car, map: DrivingMap) {
        let survey = map.survey
        framing = Framing(car.vehicle)
        let pose = car.pose
        follow = pose.heading
        zoom = 1
        clearance = nil
        dragging = false
        framedByPlayer = false
        curbOrbit = nil
        showcase = 0
        // Guided vehicles board the centre rail alongside the home lane.
        let atHome = simd_distance(pose.position, survey.home.position) < 2 &&
            cos(pose.heading - survey.home.heading) > 0.99
        switch framing {
            case let .rail(homeOrbit, parked, _):
                showcase = mode == .chase ? 1 : 0
                // Check the arc between portrait and landscape once on arrival.
                // Where a wall cuts it short, start closer to the centreline
                // so the cab stays in frame without steering the user's orbit.
                let tight = [Float(0), 0.29, 0.4, 0.52].contains { swing in
                    let angle = pose.heading + swing
                    return roomBehind(center: pose.position, angle: angle, radius: 23, map: map) <
                        23 ||
                        roomBehind(
                            center: pose.position,
                            angle: angle + .pi,
                            radius: 23,
                            map: map,
                        ) <
                        23
                }
                orbit = atHome ? homeOrbit : (tight ? -0.08 : 0.52)
                height = parked
            case .coupe:
                resetCarView(pose: pose, survey: survey, atHome: atHome)
        }
    }

    private mutating func resetCarView(pose: Pose, survey: Survey, atHome: Bool) {
        if mode == .chase, atHome {
            showcase = 1
            orbit = 1.285
            height = 1.29
            return
        }
        let pin = survey.starts.first { simd_distance(pose.position, $0.pose.position) < 1 }?.pin
        switch pin {
            case .creek:
                orbit = 1.44
                height = 5.48
                zoom = 1.15
            case .school:
                orbit = 0.18
                height = 2.42
            case .recreation:
                orbit = -0.14
                height = 1.92
            case .grocery, nil:
                let junction = simd_distance(pose.position, survey.crossing) < 50
                orbit = junction ? 0 : 0.7
                height = junction ? 2.65 : 1.77
        }
    }

    mutating func cycle() {
        mode = mode.next
        orbit = 0
        showcase = 0
        height = switch framing {
            case .coupe: 2.53
            case let .rail(_, _, height): height
        }
        zoom = 1
        clearance = nil
        dragging = false
        framedByPlayer = false
    }

    mutating func rotate(delta: SIMD2<Float>) {
        guard mode == .chase else { return }
        dragging = true
        framedByPlayer = true
        orbit += delta.x * 0.007
        switch framing {
            case .coupe: height = (height + delta.y * 0.014).clamped(0.5, 5.8)
            case .rail: height = (height + delta.y * 0.026).clamped(0.81, 13)
        }
    }

    mutating func magnify(by factor: Float) {
        guard mode == .chase, factor > 0 else { return }
        framedByPlayer = true
        zoom = (zoom / factor).clamped(0.59, 1.84)
    }

    mutating func release() {
        dragging = false
    }

    private var startsAtFront: Bool {
        guard case let .rail(angle, _, _) = framing else { return false }
        return abs(angle) > .pi / 2
    }

    /// A full turn spans 2π in the displayed angle. Account for the
    /// narrower orbit in portrait before choosing a path back to the curb.
    private var orbitScale: Float {
        guard case .rail = framing, !startsAtFront, let previousAspect else { return 1 }
        return 1 + 0.46 * ((1.32 / previousAspect).clamped(1, 2.7) - 1)
    }

    private func shortestTurn(_ angle: Float) -> Float {
        let scale = orbitScale
        return atan2(sin(angle / scale), cos(angle / scale)) * scale
    }

    /// Test the arc once per stop. Sweeping the camera through a
    /// garage wall would pull it in over the nearest open door.
    private func angleAtStop(_ car: Car, goal: Float, map: DrivingMap) -> Float {
        let reach = car.spec.length / 2 + 11.5
        var clear: Float = 0
        for step in 1 ... 12 {
            let swing = goal * Float(step) / 12
            let room = roomBehind(
                center: car.pose.position,
                angle: car.pose.heading + swing,
                radius: reach,
                map: map,
            )
            if room < reach {
                break
            }
            clear = swing
        }
        // Even beside a close wall, look past the corner of the cab.
        return min(-0.15, clear)
    }

    mutating func follow(_ car: Car, dt: Float, map: DrivingMap) {
        let delta = car.pose.heading - follow
        follow += atan2(sin(delta), cos(delta)) * (1 - exp(-14 * dt))
        if car.doors == .closed {
            curbOrbit = nil
        }
        guard !dragging else { return }
        if car.doors != .closed, mode == .chase, !framedByPlayer,
           case let .rail(homeOrbit, parked, _) = framing
        {
            let settle = 1 - exp(-3.5 * dt)
            showcase += (1 - showcase) * settle
            let goal = curbOrbit ?? angleAtStop(car, goal: homeOrbit, map: map)
            curbOrbit = goal
            orbit += shortestTurn(goal - orbit) * settle
            height += (parked - height) * settle
            return
        }
        guard abs(car.speed) > 0.2 else { return }
        framedByPlayer = false
        let spring = 1 - exp(-(6.6 - 3.4 * showcase) * dt)
        showcase *= 1 - spring
        orbit = shortestTurn(orbit) * (1 - spring)
        let chase: Float = switch framing {
            case .coupe: 2.77
            case let .rail(_, _, height): height
        }
        height += (chase - height) * spring
        zoom += (1 - zoom) * spring
    }

    mutating func view(
        car: Car,
        suspension: Suspension,
        map: DrivingMap,
        aspect: Float,
        backwards: Bool,
        dt: Float,
    ) -> Viewpoint {
        if previousAspect != aspect {
            clearance = nil
            previousAspect = aspect
        }
        switch framing {
            case .rail:
                return railView(
                    car: car,
                    suspension: suspension,
                    map: map,
                    aspect: aspect,
                    backwards: backwards,
                    dt: dt,
                )
            case .coupe:
                return carView(car: car, map: map, aspect: aspect, backwards: backwards, dt: dt)
        }
    }

    private mutating func carView(
        car: Car,
        map: DrivingMap,
        aspect: Float,
        backwards: Bool,
        dt: Float,
    ) -> Viewpoint {
        let look: Float = backwards ? .pi : 0
        let plane = car.plane
        let pose = car.pose
        let speed = abs(car.speed)
        let high: Bool
        switch mode {
            case .driver:
                let origin = car.spec.eye
                let eye = pose.offset(right: origin.x, forward: -origin.z)
                let target = pose.position + (pose.heading + look).offset(
                    right: origin.x,
                    forward: 24,
                )
                let grade = (map.height(at: target) - plane.height) * 0.54 + (
                    backwards ? -11 : 11
                ) *
                    plane.pitch
                return Viewpoint(
                    eye: eye.atHeight(plane.height + (backwards ? 1.35 : origin.y)),
                    target: target.atHeight(plane.height + grade - 1.37),
                    roll: plane.roll * (backwards ? -0.55 : 0.55),
                    verticalDegrees: 63 + min(12, speed * 0.28),
                )
            case .overhead: high = true
            case .chase: high = false
        }
        // Fit the car horizontally at rest, including after rotating a phone.
        let portrait = (1.32 / aspect).clamped(1, 2.7) - 1
        let degrees = (high ? 49 : 43) + min(10, speed * 0.34) + portrait * 7.6
        let halfWidth = aspect * tan(degrees * .pi / 360)
        // On wide phones the pedals sit directly below the parked GT.
        // Raise the showcase framing until its wheels clear the controls.
        let wide = ((aspect - 1.72) / 0.4).clamped(0, 1)
        let parked = max(4.45 + wide * 0.35, (2.48 + 0.45 * aspect) / halfWidth)
        let chase = (high ? 8.2 : 6.16 * zoom + speed * 0.019) * (1 + portrait * 0.318)
        let radius = chase + (parked * zoom - chase) * showcase
        let angle = follow + (high ? 0 : orbit) + look
        let room = roomBehind(center: pose.position, angle: angle, radius: radius, map: map)
        let space = min(room, (clearance ?? room) + dt * 8)
        clearance = space
        let eye = pose.position + angle.offset(right: 0, forward: -space)
        let target = pose.position + (pose.heading + look).offset(
            right: 0,
            forward: high ? 3.2 : 0.85 * (speed / 4).clamped(0, 1),
        )
        // Pull in immediately at a wall, rising as the camera runs out of room.
        let lift = sqrt(max(0, min(5.8, radius) * min(5.8, radius) - space * space))
        let y = high ? 9.8 : max(height + portrait * 0.55, 1.1 + lift)
        let ground = map.height(at: eye)
        let rise = high ? 0 : (ground - plane.height).clamped(-0.48, 0.48) * 0.58
        let signal = ((48 - simd_distance(pose.position, map.survey.crossing)) / 28).clamped(0, 1)
        let aim = min(1.18, 0.56 + y * 0.49) - portrait * 0.095 + 0.43 * signal -
            (0.247 + wide * 0.36) * showcase
        let lookout = ((height - 3) * 0.43).clamped(0, 1.1)
        return Viewpoint(
            eye: eye.atHeight(max(plane.height + y + rise, ground + 0.44)),
            target: target.atHeight(plane.height + (high ? 0 : aim + lookout)),
            roll: 0,
            verticalDegrees: degrees,
        )
    }

    private mutating func railView(
        car: Car,
        suspension: Suspension,
        map: DrivingMap,
        aspect: Float,
        backwards: Bool,
        dt: Float,
    ) -> Viewpoint {
        let pose = car.pose
        let look: Float = backwards ? .pi : 0
        let speed = abs(car.speed)
        let ground = car.plane.height
        let high: Bool
        switch mode {
            case .driver:
                // Look through the operator's window in the cab at either end.
                let side: Float = backwards ? -1 : 1
                let eye = car.spec.eye
                // The desk moves with the body. Even a small amount of dive
                // over the long wheelbase can push it through a fixed camera.
                let end = backwards ? car.rig.rear : car.rig.front
                let cab = car.body(on: suspension) * end.cab.transform
                let z = backwards ? (eye.rearZ ?? -eye.z) : eye.z
                let origin = cab * SIMD4<Float>(eye.x * side, eye.y, z, 1)
                let tilt: Float = 0.154
                let direction = cab * SIMD4<Float>(0, -sin(tilt), -side * cos(tilt), 0)
                let up = cab * SIMD4<Float>(0, cos(tilt), -side * sin(tilt), 0)
                let window = SIMD3(origin.x, origin.y, origin.z)
                return Viewpoint(
                    eye: window,
                    target: window + SIMD3(direction.x, direction.y, direction.z),
                    roll: atan2(cab.columns.0.y * side, up.y),
                    verticalDegrees: 64 + min(6, speed * 0.28),
                )
            case .overhead: high = true
            case .chase: high = false
        }
        let half = car.spec.length / 2
        let portrait = (1.32 / aspect).clamped(1, 2.7) - 1
        let swing = high ? 0 : orbit / orbitScale
        let angle = follow + swing + look
        let degrees = (high ? 51 : 43) + min(8, speed * 0.34) + portrait * 8
        let halfWidth = aspect * tan(degrees * .pi / 360)
        let distance = half + min(4.93, half) + max(2.19, half * 0.209) / halfWidth
        // A front three-quarter start swings through a full side view during departure.
        let parked = (startsAtFront ? max(distance, (half + 1.4) / halfWidth) : distance) * zoom
        let chase = half + (high ? 4 : min(11.92, half * 2.14) * zoom + portrait * 1.55)
        // At full zoom the nearest cab still fits the short edge of
        // the screen, including a narrow phone held in portrait.
        let close = half + max(3.96, 1.34 / halfWidth)
        let radius = high ? chase : max(close, chase + (parked - chase) * showcase)
        // Each cab reaches the corner separately. Follow the nearer one
        // so its sign stays in frame on a narrow phone.
        let cab = backwards ? car.rig.front.cab : car.rig.rear.cab
        let shift = cab.offset(right: 0, forward: backwards ? half : -half).x
        let center = pose.offset(right: shift * (high ? 0.5 : 0.74), forward: 0)
        let room = roomBehind(center: center, angle: angle, radius: radius, map: map)
        let space = min(room, (clearance ?? room) + dt * 12)
        clearance = space
        let eye = center + angle.offset(right: 0, forward: -space)
        // A side street can put the camera directly above the coupler.
        // Ease the target towards the centre as the view opens up.
        let reach = min(radius, half + 6.2)
        let squeeze: Float = high ? 0 : ((reach - space) / 6.2).clamped(0, 1)
        // On a narrow screen, zoom toward the near cab so the outer
        // window and its rollsign stay in frame at a three-quarter angle.
        let blend = max(0, 1 - zoom) * portrait
        let fraction = half / radius + (1 - half / radius) * blend
        let aim: Float = high ? 3.3 : -showcase * half * cos(swing) * fraction * (1 - squeeze)
        let target = center + (pose.heading + look).offset(right: 0, forward: aim)
        let lift = sqrt(max(0, reach * reach - space * space))
        // Keep the lift near walls, but allow a clear line of sight
        // from platform height when the driver lowers the camera.
        let top = max(25.5, 2.68 * half)
        let y = max(high ? top : height + portrait * 0.68, min(3.65, height) + 1.32 * lift)
        return Viewpoint(
            eye: eye.atHeight(max(ground + y, map.height(at: eye) + 0.59)),
            target: target.atHeight(ground + (high ? 0 : 1.89 - showcase * 0.41)),
            roll: 0,
            verticalDegrees: degrees + 24 * sqrt(squeeze),
        )
    }

    private func roomBehind(
        center: SIMD2<Float>,
        angle: Float,
        radius: Float,
        map: DrivingMap,
    ) -> Float {
        for d in stride(from: Float(0.4), to: radius + 0.4, by: 0.4) {
            let point = center + angle.offset(right: 0, forward: -min(d, radius))
            if map.nearWall(point, clearance: 0.79) {
                return max(0.2, d - 0.4)
            }
        }
        return radius
    }
}
