import type { PerspectiveCamera } from 'three';
import type { Doors } from '../drive/doors.ts';
import { lightChange, type ReflectedLight } from './reflectedLight.ts';

export interface MirrorFrame {
    seconds: number;
    driving: boolean;
    doors: Doors;
    light: ReflectedLight;
}

export interface MirrorView extends MirrorFrame {
    camera: Pick<PerspectiveCamera, 'position' | 'quaternion' | 'aspect' | 'fov'>;
    level: number;
}

// Measure from the last rendered image. Comparing adjacent driving frames
// would let a slow turn reuse the same view all the way around a corner.
function canReuse(last: MirrorView, current: MirrorView, otherHeldSince?: number) {
    // Even with a fixed camera, the parked vehicle moves in the water.
    if (last.doors !== current.doors) return false;
    const age = current.seconds - last.seconds;
    const a = last.camera, b = current.camera;
    if (age < 0 || age >= 0.25 || a.aspect !== b.aspect || lightChange(last.light, current.light) !== 'none') return false;
    if (a.position.equals(b.position) && a.quaternion.equals(b.quaternion)
        && a.fov === b.fov && last.level === current.level) return true;
    // Between captures the shader can follow the driver for a fraction
    // of a metre. Refresh earlier on bumps, zooms and changes of heading.
    // If both mirrors last drew together and the other one is resting,
    // refresh this one early to put them on different driving frames.
    const interval = otherHeldSince === last.seconds ? 0.024 : 0.048;
    return current.driving && age < interval && a.position.distanceToSquared(b.position) < 0.8 ** 2
        && Math.abs(last.level - current.level) < 0.05 && Math.abs(a.position.y - b.position.y) < 0.08
        && a.quaternion.angleTo(b.quaternion) < 0.022 && Math.abs(a.fov - b.fov) < 0.5;
}

// A parked view or a conditions preview may be the last frame for a
// while. Only driving frames can reuse a slightly different camera pose.
// Keep the snapshot separate until the mirror actually renders.
export function nextCapture(last: MirrorView | undefined, current: MirrorView, otherHeldSince?: number) {
    if (last && canReuse(last, current, otherHeldSince)) return;
    const { position, quaternion, aspect, fov } = current.camera;
    return { ...current, camera: { position: position.clone(), quaternion: quaternion.clone(), aspect, fov } };
}
