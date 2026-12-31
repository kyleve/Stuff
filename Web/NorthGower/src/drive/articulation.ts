import { clamp, offset, type Pose } from '../world/roads.ts';

export interface Hinges {
    inner: number;
    outer: number;
    limit: number;
}

const fixed: Pose = { x: 0, z: 0, heading: 0 };
const straight = { inner: fixed, link: fixed, outer: fixed, cab: fixed };
type End = typeof straight;

// Each transform maps a point in the straight model to chassis space.
// Both turns start from the centre, so reversing needs no trail of poses.
function end(inner: number, outer: number, angle: number): End {
    const around = (parent: Pose, pivot: number, turn: number) => {
        const p = offset(parent, parent.heading, 0, pivot);
        const heading = parent.heading + turn;
        return { ...offset(p, heading, 0, -pivot), heading };
    };
    const link = around(fixed, inner, angle);
    return {
        inner: around(fixed, inner, angle / 2), link,
        outer: around(link, outer, angle / 2), cab: around(link, outer, angle),
    };
}

export const unfolded = { angle: 0, front: straight, rear: straight };
export type Articulation = typeof unfolded;

export function articulate(hinges: Hinges, angle: number): Articulation {
    const { inner, outer, limit } = hinges;
    angle = clamp(angle, -limit, limit);
    if (!angle) return unfolded;
    return { angle, front: end(inner, outer, angle), rear: end(-inner, -outer, -angle) };
}

// At constant curvature each of the two hinges takes half the change
// of heading from centre to truck. Ease in over distance so turning the
// controls while stopped can never sweep a cab through a wall.
export function bend(current: Articulation, hinges: Hinges | null, wheelbase: number, distance: number, yaw: number) {
    if (!hinges || !distance) return current;
    const spacing = wheelbase / 4;
    const target = clamp(yaw / distance * spacing, -hinges.limit, hinges.limit);
    const angle = current.angle + (target - current.angle) * (1 - Math.exp(-Math.abs(distance) / (0.68 * spacing)));
    return articulate(hinges, Math.abs(angle) < 1e-6 ? 0 : angle);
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
