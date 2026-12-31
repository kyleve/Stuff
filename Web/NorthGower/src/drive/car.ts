import { vehicles, type Vehicle } from '../car/vehicles.ts';
import { rollOnRails, safeSpeed, type Journey } from '../rail/journey.ts';
import { wrapped } from '../rail/network.ts';
import { runningGear } from '../rail/runningGear.ts';
import { onHardSurface } from '../world/margins.ts';
import type { Elevation } from '../world/elevation.ts';
import { clamp, offset, type Point, type Pose } from '../world/roads.ts';
import { axlePose, bend, inWorld, section, unfolded, type Articulation } from './articulation.ts';
import { advanceDoors, type Doors } from './doors.ts';

interface DrivingSurface {
    blocked: (p: Point) => boolean;
    elevation: Elevation;
    grip?: number;
}

// Fit the chassis to the four tyre contacts. The body can then
// lean and dive on its suspension independently of the road grade.
export function wheelPlane(car: Pose & { vehicle: Vehicle; rig?: Articulation }, elevation: Elevation) {
    const { front, rear } = vehicles[car.vehicle];
    const { rig = unfolded } = car;
    const a = axlePose(rig.front, front), b = axlePose(rig.rear, rear);
    const f = inWorld(car, a), r = inWorld(car, b);
    const contact = (p: Pose, right: number) => elevation(offset(p, p.heading, right));
    const fl = contact(f, -front.track / 2), fr = contact(f, front.track / 2);
    const rl = contact(r, -rear.track / 2), rr = contact(r, rear.track / 2);
    // The two trucks can face different ways on entry and exit. Solve
    // for both slopes from the height change between axle centres and
    // the combined height change from left to right across the trucks.
    const dx = a.x - b.x, span = b.z - a.z;
    const across = front.track * Math.cos(a.heading) + rear.track * Math.cos(b.heading);
    const back = front.track * Math.sin(a.heading) + rear.track * Math.sin(b.heading);
    const rise = (fl + fr - rl - rr) / 2, bank = fr + rr - fl - rl;
    const area = across * span + back * dx;
    const slope = (bank * span + rise * back) / area;
    const grade = (rise * across - bank * dx) / area;
    return {
        y: (fl + fr + rl + rr) / 4 - slope * (a.x + b.x) / 2 + grade * (a.z + b.z) / 2,
        pitch: Math.atan(grade),
        roll: Math.atan(slope),
    };
}

export interface Controls {
    throttle: boolean;
    brake: boolean;
    left: boolean;
    right: boolean;
    handbrake: boolean;
}

export function fits(pose: Pose, vehicle: Vehicle, blocked: DrivingSurface['blocked'], rig: Articulation) {
    const { hinges, probes } = vehicles[vehicle];
    let last: Pose | undefined;
    let origin = pose, s = Math.sin(pose.heading), c = Math.cos(pose.heading);
    for (const { right, forward } of probes) {
        // Adjacent probes share a section. Reuse its frame rather than
        // recomputing the full transform for every sample at 120 Hz.
        if (rig !== unfolded) {
            const part = section(rig, hinges, forward);
            if (part !== last) {
                origin = inWorld(pose, part);
                s = Math.sin(origin.heading);
                c = Math.cos(origin.heading);
                last = part;
            }
        }
        if (blocked({ x: origin.x + c * right + s * forward, z: origin.z + s * right - c * forward })) return false;
    }
    return true;
}

export function parked({ x, z, heading }: Pose, vehicle: Vehicle) {
    return {
        x, z, heading, vehicle, journey: undefined as Journey | undefined, doors: 'closed' as Doors, rig: unfolded, speed: 0, steer: 0, yawRate: 0, slip: 0, travel: 0, trip: 0,
        acceleration: 0, pullingForward: false, brakes: false, reverseDelay: 0, offRoad: false, impact: 0,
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

function roadMotion(car: Car, input: Controls, speed: number, grip: number, dt: number) {
    const { handling, wheelbase, hinges } = vehicles[car.vehicle];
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
    const distance = speed * dt;
    const { rig, yaw } = bend(car.rig, hinges, wheelbase, distance, car.yawRate * dt);
    const heading = car.heading + yaw;
    // A tram follows its track through the midpoint of this step. Applying
    // the leading cab's drift to the whole vehicle would kick the tail out.
    const next = offset(car, heading - (hinges ? yaw / 2 : car.slip), 0, distance);
    return { pose: { ...next, heading }, rig, run: undefined, travel: distance, stop: false };
}

function railMotion(car: Car, journey: Journey, speed: number, dt: number) {
    if (!speed) {
        car.yawRate = 0;
        return { pose: car, rig: car.rig, run: journey, travel: 0, stop: false };
    }
    const step = rollOnRails(journey, speed * dt);
    const { pose, rig } = runningGear(step.run, car.vehicle);
    car.yawRate = wrapped(pose.heading - car.heading) / dt;
    return { pose, rig, ...step };
}

function drive(car: Car, input: Controls, dt: number, { blocked, elevation, grip = 1 }: DrivingSurface) {
    const { handling } = vehicles[car.vehicle];
    car.offRoad = !car.journey && !onHardSurface(car);
    car.pullingForward = false;
    if (car.doors !== 'closed') {
        car.doors = advanceDoors(car.doors, dt);
        car.brakes = true;
        car.reverseDelay = 0.28;
        car.acceleration = car.yawRate = car.slip = 0;
        car.impact = Math.max(0, car.impact - 2.5 * dt);
        return;
    }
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
    car.impact = Math.max(0, car.impact - 2.5 * dt);
    if (car.journey) {
        const safe = safeSpeed(car.journey, speed);
        if (Math.abs(safe) < Math.abs(speed)) {
            const automatic = approach(v, safe, handling.brake * dt);
            if (Math.abs(automatic) < Math.abs(speed)) speed = automatic;
            // Small variations in the sampled curve limit should never
            // pulse the air brakes and marker lights at cruise.
            const brakeThreshold = 0.1; // m/s²
            car.brakes ||= Math.abs(v) - Math.abs(speed) > brakeThreshold * dt;
        }
    }
    const motion = car.journey ? railMotion(car, car.journey, speed, dt) : roadMotion(car, input, speed, grip, dt);
    if (!fits(motion.pose, car.vehicle, blocked, motion.rig)) {
        car.impact = Math.max(car.impact, Math.min(1, Math.abs(speed) / 9));
        car.speed = 0;
        car.acceleration = 0;
        car.yawRate = 0;
        return;
    }
    car.rig = motion.rig;
    car.journey = motion.run;
    car.x = motion.pose.x;
    car.z = motion.pose.z;
    car.heading = motion.pose.heading;
    car.brakes ||= motion.stop;
    car.speed = motion.stop ? 0 : speed;
    car.pullingForward = input.throttle && !car.brakes && speed > 0;
    car.acceleration = motion.stop ? 0 : (speed - v) / dt;
    car.travel += motion.travel;
    car.trip += Math.abs(motion.travel);
}

// A suspended tab must never advance the car across an entire intersection.
// Substeps also keep the collision samples closer than a tyre diameter at top speed.
export function advance(car: Car, input: Controls, seconds: number, surface: DrivingSurface) {
    const elapsed = Math.min(seconds, 0.15);
    const count = Math.ceil(elapsed * 120);
    for (let i = 0; i < count; i++) drive(car, input, elapsed / count, surface);
}
