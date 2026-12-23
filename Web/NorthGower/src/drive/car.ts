import { clamp, nearestRoad, offset, type Point, type Pose } from '../world/roads.ts';

export interface Controls {
    throttle: boolean;
    brake: boolean;
    left: boolean;
    right: boolean;
    handbrake: boolean;
}

export function parked(pose: Pose) {
    return {
        ...pose, speed: 0, steer: 0, yawRate: 0, slip: 0, travel: 0, trip: 0,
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

function drive(car: Car, input: Controls, dt: number, blocked: (p: Point) => boolean) {
    const here = nearestRoad(car);
    car.offRoad = here.distance > here.road.width / 2 + 0.35;
    const v = car.speed;
    const braking = (input.brake && v > 0) || (input.throttle && v < 0);
    car.brakes = braking || input.handbrake;
    // Holding the brake stops the car before reverse engages. The handbrake only stops it.
    if (v > 0 || !input.brake || input.handbrake || input.throttle) car.reverseDelay = 0.28;
    else car.reverseDelay = Math.max(0, car.reverseDelay - dt);
    const drag = 0.38 + v * v * 0.00095 + (car.offRoad ? Math.abs(v) * 0.64 : 0);
    let speed: number;
    if (car.brakes || (input.brake && input.throttle)) {
        speed = approach(v, 0, dt * (input.handbrake ? 9.5 : 7.8));
    } else {
        const force = input.throttle ? 4.35 / (1 + v * 0.021) : input.brake && !car.reverseDelay ? -2.9 : 0;
        speed = approach(clamp(v + dt * force, -8, 50), 0, drag * dt);
    }
    // Bicycle model with a speed-dependent steering lock and a lateral grip limit.
    const lock = 0.54 / (1 + speed * speed * 0.012);
    const target = (Number(input.right) - Number(input.left)) * lock;
    car.steer = approach(car.steer, target, lock * dt * (target ? 4.5 : 6.5));
    const limit = (input.handbrake ? 13 : car.offRoad ? 5 : 9.1) / Math.max(Math.abs(speed), 1);
    const turn = clamp(speed * Math.tan(car.steer) / 2.43, -limit, limit);
    car.yawRate += (turn - car.yawRate) * (1 - Math.exp(-12 * dt));
    car.slip += (car.yawRate * (input.handbrake ? 0.45 : 0.065) - car.slip) * (1 - Math.exp(-7 * dt));
    const heading = car.heading + car.yawRate * dt;
    const next = offset(car, heading - car.slip, 0, speed * dt);
    car.impact = Math.max(0, car.impact - 2.5 * dt);
    if (blocked(next) || blocked(offset(next, heading, 0, 1.25)) || blocked(offset(next, heading, 0, -1.25))) {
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
export function advance(car: Car, input: Controls, seconds: number, blocked: (p: Point) => boolean) {
    const elapsed = Math.min(seconds, 0.15);
    const count = Math.ceil(elapsed * 120);
    for (let i = 0; i < count; i++) drive(car, input, elapsed / count, blocked);
}
