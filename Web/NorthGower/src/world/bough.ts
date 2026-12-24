import { Vector3, type Color } from 'three';
import type { Faces } from './geometry.ts';

const up = new Vector3(0, 1, 0);

// Fork each spray off the branch at a different angle. When both planes
// share the same tip, their edges form a conspicuous X from below.
export function bough(leaves: Faces, from: Vector3, to: Vector3, width: number, tint: Color, roll: number) {
    const axis = to.clone().sub(from).normalize();
    const side = axis.clone().cross(up).normalize().multiplyScalar(width / 2);
    const d = side.clone().applyAxisAngle(axis, roll);
    const fork = side.clone().applyAxisAngle(axis, roll + 1.16);
    const tip = to.clone().addScaledVector(fork, 0.64);
    const low = to.clone().addScaledVector(d, -0.57);
    low.y -= width * 0.17;
    leaves.quad(from.clone().sub(d), from.clone().add(d), tip.clone().addScaledVector(d, 0.72),
        tip.clone().addScaledVector(d, -1.09), tint, 1, 1, 0.48);
    leaves.quad(from.clone().sub(fork), from.clone().add(fork), low.clone().add(fork),
        low.clone().addScaledVector(fork, -0.63), tint, 1, 1, 0.58);
}
