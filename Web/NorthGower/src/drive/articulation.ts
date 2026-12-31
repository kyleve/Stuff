import { clamp, offset, type Pose } from '../world/roads.ts';

export interface Hinges {
    inner: number;
    outer: number;
    limit: number;
}

const fixed: Pose = { x: 0, z: 0, heading: 0 };
const straight = { inner: fixed, link: fixed, outer: fixed, cab: fixed };
type End = typeof straight;

// One wheelbase of track, ordered from rear axle to front. Curvature is
// radians per metre in the vehicle's forward direction, even in reverse.
interface Arc {
    length: number;
    curvature: number;
}

export interface Articulation {
    readonly track: readonly Arc[];
    readonly front: End;
    readonly rear: End;
}

export const unfolded: Articulation = { track: [], front: straight, rear: straight };

// Keep the track under the tram when the driver changes ends. Append at
// the leading axle and discard just as much at the trailing one. The old
// track must survive if the new footprint hits an obstacle.
function roll(track: readonly Arc[], wheelbase: number, distance: number, curvature: number) {
    const arcs = track.length ? track.slice() : [{ length: wheelbase, curvature: 0 }];
    if (distance < 0) arcs.reverse();
    let remaining = Math.abs(distance);
    while (arcs.length && remaining >= arcs[0].length) {
        remaining -= arcs[0].length;
        arcs.shift();
    }
    if (arcs.length) arcs[0] = { length: arcs[0].length - remaining, curvature: arcs[0].curvature };

    // Combine short steps by distance, preserving the total turn. Creeping
    // at a few cm/s must not save a separate sample for every physics tick.
    const sample = Math.min(wheelbase, Math.abs(distance));
    const last = arcs.at(-1);
    if (last && (last.curvature === curvature || last.length + sample <= 0.25)) {
        const length = last.length + sample;
        arcs[arcs.length - 1] = { length, curvature: (last.length * last.curvature + sample * curvature) / length };
    } else {
        arcs.push({ length: sample, curvature });
    }
    return distance < 0 ? arcs.reverse() : arcs;
}

// Each transform maps a point in the straight model to chassis space.
// Bisect the angle for the bellows so adjoining sections share a pin.
function end(hinges: Hinges, side: number, cabTurn: number, linkTurn: number): End {
    if (!cabTurn && !linkTurn) return straight;
    const inner = side * hinges.inner, outer = side * hinges.outer;
    const around = (parent: Pose, pivot: number, turn: number) => {
        const p = offset(parent, parent.heading, 0, pivot);
        const heading = parent.heading + turn;
        return { ...offset(p, heading, 0, -pivot), heading };
    };
    const second = cabTurn - linkTurn;
    const link = around(fixed, inner, linkTurn);
    return {
        inner: around(fixed, inner, linkTurn / 2), link,
        outer: around(link, outer, second / 2), cab: around(link, outer, second),
    };
}

// The cab follows the tangent at its axle. A heading change at distance s
// from the centre shifts the outer pin sideways by about (outer - s) times
// that angle. Divide by the link length to get the inner hinge's share.
function follow(track: readonly Arc[], hinges: Hinges, half: number, side: number) {
    let start = -half, cab = 0, link = 0;
    for (const arc of track) {
        const stop = start + arc.length;
        const from = Math.max(0, side * start), to = Math.max(0, side * stop);
        const angle = (to - from) * arc.curvature;
        cab += angle;
        link += angle * (hinges.outer - (from + to) / 2);
        start = stop;
    }
    return end(hinges, side, cab, link / (hinges.outer - hinges.inner));
}

export function bend(current: Articulation, hinges: Hinges | null, wheelbase: number, distance: number, yaw: number) {
    if (!distance) return { rig: current, yaw: 0 };
    if (!hinges) return { rig: current, yaw };
    // A tight S loads a hinge most when curvature switches sign at the
    // other pin. Integrate |pin - s| over the half wheelbase to bound
    // steering there. Clipping a hinge afterwards makes the wheels skid.
    const half = wheelbase / 2;
    const reach = (pin: number) => (pin * pin + (half - pin) ** 2) / 2;
    const limit = hinges.limit * (hinges.outer - hinges.inner) / Math.max(reach(hinges.inner), reach(hinges.outer));
    // The steering spring decays asymptotically. Ignore sub-millimetre
    // departures from a straight line over the length of the tram.
    const curvature = Math.abs(yaw / distance) < 1e-6 ? 0 : clamp(yaw / distance, -limit, limit);
    if (!curvature && !current.track.length) return { rig: unfolded, yaw: 0 };
    const track = roll(current.track, wheelbase, distance, curvature);
    const rig = track.some(arc => arc.curvature !== 0) ? {
        track,
        front: follow(track, hinges, half, 1),
        rear: follow(track, hinges, half, -1),
    } : unfolded;
    // Steering changes the leading cab's world heading. Only the part
    // of that turn reaching the centre rotates the chassis this step.
    const leading = distance > 0 ? 'front' : 'rear';
    return { rig, yaw: current[leading].cab.heading + curvature * distance - rig[leading].cab.heading };
}

// Return a pose at the actual axle centre so terrain and tread samples
// follow its path even when a cab rotates about a distant hinge.
export function axlePose(cab: Pose, axle: { z: number }): Pose {
    return { ...offset(cab, cab.heading, 0, -axle.z), heading: cab.heading };
}

// Pose of a cab's original model coordinates in world space. The
// translation includes both hinges, so distances still use the straight
// vehicle's origin even when the cab has moved several metres sideways.
export function inWorld(car: Pose, part: Pose): Pose {
    if (part === fixed) return car;
    return { ...offset(car, car.heading, part.x, -part.z), heading: car.heading + part.heading };
}

export function section(rig: Articulation, hinges: Hinges | null, forward: number) {
    if (!hinges || Math.abs(forward) <= hinges.inner) return fixed;
    const wing = forward > 0 ? rig.front : rig.rear;
    return Math.abs(forward) <= hinges.outer ? wing.link : wing.cab;
}
