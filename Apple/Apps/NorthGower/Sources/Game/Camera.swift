import simd

enum CameraMode: CaseIterable {
    case chase
    case hood
    case overhead

    var next: CameraMode {
        switch self {
            case .chase: .hood
            case .hood: .overhead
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
    private var orbit: Float = 0
    private var height: Float = 2.77
    private var zoom: Float = 1
    private var showcase: Float = 0
    private var follow: Float
    private var clearance: Float?
    private var previousAspect: Float?
    private(set) var dragging = false

    init(pose: Pose, survey: Survey) {
        follow = pose.heading
        reset(pose: pose, survey: survey)
    }

    mutating func reset(pose: Pose, survey: Survey) {
        follow = pose.heading
        zoom = 1
        clearance = nil
        dragging = false
        showcase = 0
        if mode == .chase, simd_distance(pose.position, survey.home.position) < 1 {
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
        height = 2.53
        zoom = 1
        clearance = nil
        dragging = false
    }

    mutating func rotate(delta: SIMD2<Float>) {
        guard mode == .chase else { return }
        dragging = true
        orbit += delta.x * 0.007
        height = (height + delta.y * 0.014).clamped(0.5, 5.8)
    }

    mutating func magnify(by factor: Float) {
        guard mode == .chase, factor > 0 else { return }
        zoom = (zoom / factor).clamped(0.59, 1.84)
    }

    mutating func release() {
        dragging = false
    }

    mutating func follow(_ car: Opel, dt: Float) {
        let delta = car.pose.heading - follow
        follow += atan2(sin(delta), cos(delta)) * (1 - exp(-14 * dt))
        guard abs(car.speed) > 0.2, !dragging else { return }
        let spring = 1 - exp(-(6.6 - 3.4 * showcase) * dt)
        showcase *= 1 - spring
        orbit -= atan2(sin(orbit), cos(orbit)) * spring
        height += (2.77 - height) * spring
        zoom += (1 - zoom) * spring
    }

    mutating func view(
        car: Opel,
        map: DrivingMap,
        aspect: Float,
        backwards: Bool,
        dt: Float,
    ) -> Viewpoint {
        if previousAspect != aspect {
            clearance = nil
            previousAspect = aspect
        }
        let look: Float = backwards ? .pi : 0
        let plane = car.plane
        let pose = car.pose
        let speed = abs(car.speed)
        let high: Bool
        switch mode {
            case .hood:
                let eye = pose.offset(right: -0.25, forward: 0.37)
                let target = pose.position + (pose.heading + look).offset(right: -0.25, forward: 24)
                let grade = (map.height(at: target) - plane.height) * 0.54 + (
                    backwards ? -11 : 11
                ) *
                    plane.pitch
                return Viewpoint(
                    eye: eye.atHeight(plane.height + (backwards ? 1.35 : 1.072)),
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
        let room = roomBehind(pose: pose, angle: angle, radius: radius, map: map)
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

    private func roomBehind(pose: Pose, angle: Float, radius: Float, map: DrivingMap) -> Float {
        for d in stride(from: Float(0.4), to: radius + 0.4, by: 0.4) {
            let point = pose.position + angle.offset(right: 0, forward: -min(d, radius))
            if map.nearWall(point, clearance: 0.79) {
                return max(0.2, d - 0.4)
            }
        }
        return radius
    }
}
