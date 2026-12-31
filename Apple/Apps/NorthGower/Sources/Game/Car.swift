import simd

struct DriverInput: Equatable {
    // Turn right is positive. Keyboard and touch pedals use full travel.
    var turn: Float = 0
    var throttle: Float = 0
    var brake: Float = 0
    var handbrake = false
    var lookBack = false
}

struct WheelPlane {
    let height, pitch, roll: Float

    init(pose: Pose, rig: Articulation = .straight, spec: VehicleSpec, map: DrivingMap) {
        let front = spec.front
        let rear = spec.rear
        let a = rig.front.axle(front)
        let b = rig.rear.axle(rear)
        let leading = pose.placing(a)
        let trailing = pose.placing(b)
        let fl = map.height(at: leading.offset(right: -front.track / 2, forward: 0))
        let fr = map.height(at: leading.offset(right: front.track / 2, forward: 0))
        let rl = map.height(at: trailing.offset(right: -rear.track / 2, forward: 0))
        let rr = map.height(at: trailing.offset(right: rear.track / 2, forward: 0))
        // A bend shortens the wheelbase and moves both trucks to one
        // side. Return the grade to the chassis centre on banked roads.
        let span = b.z - a.z
        let track = (front.track + rear.track) * cos(a.heading)
        let slope = (fr + rr - fl - rl) / track
        height = (fl + fr + rl + rr) / 4 - slope * a.x
        pitch = atan((fl + fr - rl - rr) / (2 * span))
        roll = atan(slope)
    }
}

struct Transmission {
    let gear: Int
    let rpm: Float

    init(speed: Float) {
        let kmh = abs(speed) * 3.6
        if kmh < 0.5 {
            gear = 0
        } else if speed < 0 {
            gear = -1
        } else if kmh < 41 {
            gear = 1
        } else if kmh < 72 {
            gear = 2
        } else if kmh < 112 {
            gear = 3
        } else {
            gear = 4
        }
        let ratios: [Float] = [0, 125, 74, 48, 34]
        rpm = (kmh * ratios[abs(gear)]).clamped(850, 6500)
    }
}

/// Distances use metres, angles
/// use radians and signed speed and wheel travel are positive forward.
struct Car {
    let vehicle: Vehicle
    let spec: VehicleSpec
    private(set) var pose: Pose
    private(set) var plane: WheelPlane
    private(set) var rig = Articulation.straight
    private(set) var speed: Float = 0
    private(set) var steer: Float = 0
    private(set) var yawRate: Float = 0
    private(set) var slip: Float = 0
    private(set) var travel: Float = 0
    private(set) var trip: Float = 0
    private(set) var acceleration: Float = 0
    private(set) var brakes = false
    private(set) var offRoad = false
    private(set) var impact: Float = 0
    private var reverseDelay: Float = 0

    init(_ vehicle: Vehicle, parked pose: Pose, map: DrivingMap, trip: Float = 0) {
        self.vehicle = vehicle
        spec = map.survey.vehicles[vehicle]
        self.pose = pose
        self.trip = trip
        plane = WheelPlane(pose: pose, spec: spec, map: map)
    }

    var transmission: Transmission {
        Transmission(speed: speed)
    }

    mutating func advance(input: DriverInput, seconds: Float, map: DrivingMap, grip: Float) {
        guard seconds > 0 else { return }
        // At top speed each collision sample travels less than one tyre
        // diameter. A stall can never carry the car across an intersection.
        let count = Int(ceil(seconds * 120))
        for _ in 0 ..< count {
            step(input, dt: seconds / Float(count), map: map, grip: grip)
        }
    }

    private mutating func step(_ input: DriverInput, dt: Float, map: DrivingMap, grip: Float) {
        offRoad = !map.isPaved(pose.position)
        let velocity = accelerate(input, dt: dt, pitch: plane.pitch, grip: grip)
        turn(input, dt: dt, velocity: velocity, grip: grip)
        let yaw = velocity == 0 ? 0 : yawRate * dt
        let heading = pose.heading + yaw
        let candidate = rig.bending(spec: spec, distance: velocity * dt, yaw: yaw)
        let position = pose.position + (heading - slip).offset(right: 0, forward: velocity * dt)
        let next = Pose(x: position.x, z: position.y, heading: heading)
        impact = max(0, impact - 2.5 * dt)
        guard map.fits(next, vehicle: vehicle, rig: candidate) else {
            impact = max(impact, min(1, abs(velocity) / 9))
            speed = 0
            acceleration = 0
            yawRate = 0
            return
        }
        if pose != next || candidate.angle != rig.angle {
            rig = candidate
            plane = WheelPlane(pose: next, rig: rig, spec: spec, map: map)
        }
        pose = next
        acceleration = (velocity - speed) / dt
        speed = velocity
        travel += velocity * dt
        trip += abs(velocity) * dt
    }

    private mutating func accelerate(
        _ input: DriverInput,
        dt: Float,
        pitch: Float,
        grip: Float,
    ) -> Float {
        let handling = spec.handling
        let forward = input.throttle > 0
        let back = input.brake > 0
        brakes = input.handbrake || (back && (forward || speed > 0)) || (forward && speed < 0)
        // Holding the brake stops the vehicle first. Only keeping the pedal
        // down beyond that short stop engages reverse.
        if speed > 0 {
            reverseDelay = 0.28
        } else if !back {
            reverseDelay = 0
        } else {
            reverseDelay = max(0, reverseDelay - dt)
        }

        let gravity = 9.81 * sin(pitch).clamped(-0.3, 0.3)
        if brakes {
            let force = input.handbrake ? handling.emergency : handling.brake * max(
                input.brake,
                input.throttle,
            )
            let downhill = speed > 0 ? gravity : -gravity
            return approach(speed, target: 0, amount: dt * max(0, force * grip + downhill))
        }

        let traction = sqrt(grip)
        let force: Float = if forward {
            max(handling.thrust * traction / (1 + speed * 0.028), gravity + 1) * input.throttle
        } else if back, reverseDelay == 0 {
            // Full reverse can still back out of an icy ditch.
            -max(handling.reverse * traction, 1 - gravity) * input.brake
        } else {
            0
        }
        let rolling = speed + dt * (force - gravity)
        if force == 0, rolling * speed <= 0 {
            return 0
        }
        let drag = 0.28 + speed * speed * 0.00095 + (offRoad ? abs(speed) * 0.66 : 0)
        let lift = force == 0 ? handling.lift * (1 + abs(speed) * (0.086 / 1.12)) : 0
        return approach(
            rolling.clamped(-handling.maxReverse, handling.maxSpeed),
            target: 0,
            amount: (drag + lift) * dt,
        )
    }

    private mutating func turn(
        _ input: DriverInput,
        dt: Float,
        velocity: Float,
        grip: Float,
    ) {
        // Tight lock for a driveway, gentler inputs at highway speed.
        // Releasing or reversing a turn recentres faster than entering one.
        let handling = spec.handling
        let lock = handling.lock / (1 + velocity * velocity * handling.steeringFalloff)
        let target = input.turn * lock
        let returning = target == 0 || steer * target < 0
        steer = approach(steer, target: target, amount: lock * dt * (returning ? 20 : 6.4))
        let lateral = grip *
            (input.handbrake ? handling.lateral * 1.2 : offRoad ? 6.5 : handling.lateral)
        let limit = lateral / max(abs(velocity), 1)
        let turn = (velocity * tan(steer) * handling.steeringAxles / spec.wheelbase).clamped(
            -limit,
            limit,
        )
        yawRate += (turn - yawRate) * (1 - exp(-(returning ? 50 : 24) * dt))
        let drift = input.handbrake ? 0.29 : 0.026 + (1 - grip) * 0.17
        slip += (yawRate * drift - slip) * (1 - exp(-12 * dt))
    }

    private func approach(_ value: Float, target: Float, amount: Float) -> Float {
        value + (target - value).clamped(-amount, amount)
    }
}
