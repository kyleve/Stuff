import { vehicles, type Vehicle } from '../car/vehicles.ts';
import { onHardSurface } from '../world/margins.ts';
import type { Elevation } from '../world/elevation.ts';
import { clamp, offset, type Point, type Pose } from '../world/roads.ts';

interface DrivingSurface {
    blocked: (p: Point) => boolean;
    elevation: Elevation;
    grip?: number;
}

// Fit the rigid chassis to the four tyre contacts. The body can then
// lean and dive on its suspension independently of the road grade.
export function wheelPlane(car: Pose & { vehicle?: Vehicle }, elevation: Elevation) {
    const { front, rear, wheelbase } = vehicles[car.vehicle ?? 'opel'];
    const contact = (right: number, forward: number) => elevation(offset(car, car.heading, right, forward));
    const fl = contact(-front.track / 2, -front.z), fr = contact(front.track / 2, -front.z);
    const rl = contact(-rear.track / 2, -rear.z), rr = contact(rear.track / 2, -rear.z);
    return {
        y: (fl + fr + rl + rr) / 4,
        pitch: Math.atan((fl + fr - rl - rr) / (2 * wheelbase)),
        roll: Math.atan((fr + rr - fl - rl) / (front.track + rear.track)),
    };
}

export interface Controls {
    throttle: boolean;
    brake: boolean;
    left: boolean;
    right: boolean;
    handbrake: boolean;
}

export function fits(pose: Pose, vehicle: Vehicle, blocked: DrivingSurface['blocked']) {
    const s = Math.sin(pose.heading), c = Math.cos(pose.heading);
    for (const { right, forward } of vehicles[vehicle].probes) {
        if (blocked({ x: pose.x + c * right + s * forward, z: pose.z + s * right - c * forward })) return false;
    }
    return true;
}

export function parked({ x, z, heading }: Pose, vehicle: Vehicle = 'opel') {
    return {
        x, z, heading, vehicle, speed: 0, steer: 0, yawRate: 0, slip: 0, travel: 0, trip: 0,
        acceleration: 0, brakes: false, reverseDelay: 0, offRoad: false, impact: 0,
    };
}
export type Car = ReturnType<typeof parked>;

export function transmission(speed: number) {
    const kmh = Math.abs(speed) * 3.6;
    const gear = kmh < 0.5 ? 0 : speed < 0 ? -1 : kmh < 41 ? 1 : kmh < 72 ? 2 : kmh < 112 ? 3 : 4;
    const rpm = Math.min(6500, Math.max(850, kmh * [0, 125, 74, 48, 34][Math.abs(gear)]));
    return { gear, rpm };
}

function approach(value: number, target: number, amount: number) {
    return value + clamp(target - value, -amount, amount);
}

function drive(car: Car, input: Controls, dt: number, { blocked, elevation, grip = 1 }: DrivingSurface) {
    const { handling, wheelbase } = vehicles[car.vehicle];
    car.offRoad = !onHardSurface(car);
    const v = car.speed;
    const braking = (input.brake && v > 0) || (input.throttle && v < 0);
    car.brakes = braking || input.handbrake || (input.brake && input.throttle);
    // Holding the brake stops the car before reverse engages. The handbrake only stops it.
    if (v > 0) car.reverseDelay = 0.28;
    else if (!input.brake) car.reverseDelay = 0;
    else car.reverseDelay = Math.max(0, car.reverseDelay - dt);
    // Gravity acts along the car, so a downhill run gains speed in either
    // direction. Keep hill hold at rest and let the driver back out of a ditch.
    const pitch = wheelPlane(car, elevation).pitch;
    const gravity = 9.81 * clamp(Math.sin(pitch), -0.3, 0.3);
    let speed: number;
    if (car.brakes) {
        speed = approach(v, 0, dt * Math.max(0, (input.handbrake ? handling.emergency : handling.brake) * grip + Math.sign(v) * gravity));
    } else {
        // Letting go of the accelerator scrubs speed before a bend, even
        // when both thumbs are busy changing direction on the touch controls.
        const traction = Math.sqrt(grip);
        // On a steep, slippery bank reverse needs at least 1 m/s²
        // against gravity to overcome rolling resistance and crawl out.
        const reverse = Math.max(handling.reverse * traction, 1 - gravity);
        const forward = Math.max(handling.thrust * traction / (1 + v * 0.028), gravity + 1);
        const force = input.throttle ? forward : input.brake && !car.reverseDelay ? -reverse : 0;
        const resistance = 0.28 + v * v * 0.00095 + (car.offRoad ? Math.abs(v) * 0.66 : 0);
        const lift = force ? 0 : handling.lift * (1 + Math.abs(v) * (0.086 / 1.12));
        const rolling = v + dt * (force - gravity);
        speed = !force && rolling * v <= 0 ? 0 : approach(clamp(rolling, -handling.maxReverse, handling.maxSpeed), 0, (resistance + lift) * dt);
    }
    // Bicycle model with a speed-dependent steering lock and a lateral grip limit.
    const lock = handling.lock / (1 + speed * speed * handling.steeringFalloff);
    const target = (Number(input.right) - Number(input.left)) * lock;
    // Ramp into a turn for small corrections, but centre promptly on release
    // or a change of direction so the car doesn't keep steering past the apex.
    const returning = target === 0 || car.steer * target < 0;
    car.steer = approach(car.steer, target, lock * dt * (returning ? 20 : 6.4));
    const limit = grip * (input.handbrake ? handling.lateral * 1.2 : car.offRoad ? 6.5 : handling.lateral) / Math.max(Math.abs(speed), 1);
    const turn = clamp(speed * Math.tan(car.steer) * handling.steeringAxles / wheelbase, -limit, limit);
    car.yawRate += (turn - car.yawRate) * (1 - Math.exp(-(returning ? 50 : 24) * dt));
    const slip = input.handbrake ? 0.29 : 0.026 + (1 - grip) * 0.17;
    car.slip += (car.yawRate * slip - car.slip) * (1 - Math.exp(-12 * dt));
    const heading = car.heading + car.yawRate * dt;
    const next = offset(car, heading - car.slip, 0, speed * dt);
    car.impact = Math.max(0, car.impact - 2.5 * dt);
    if (!fits({ ...next, heading }, car.vehicle, blocked)) {
        car.impact = Math.max(car.impact, Math.min(1, Math.abs(speed) / 9));
        car.speed = 0;
        car.acceleration = 0;
        car.yawRate = 0;
        return;
    }
    car.x = next.x;
    car.z = next.z;
    car.heading = heading;
    car.speed = speed;
    car.acceleration = (speed - v) / dt;
    car.travel += speed * dt;
    car.trip += Math.abs(speed) * dt;
}

// A suspended tab must never advance the car across an entire intersection.
// Substeps also keep the collision samples closer than a tyre diameter at top speed.
export function advance(car: Car, input: Controls, seconds: number, surface: DrivingSurface) {
    const elapsed = Math.min(seconds, 0.15);
    const count = Math.ceil(elapsed * 120);
    for (let i = 0; i < count; i++) drive(car, input, elapsed / count, surface);
}
