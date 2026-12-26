import type { Vehicle } from '../car/vehicles.ts';
import type { Conditions } from '../drive/conditions.ts';
import type { signalPhase } from './traffic.ts';

export interface ReflectedLight {
    vehicle: Vehicle;
    conditions: Conditions;
    beams: boolean;
    brakes: boolean;
    phase?: ReturnType<typeof signalPhase>;
}

// The driving clock can be paused while Local time advances or a sunset
// restarts. Both reflection cameras need the actual light in their cache key.
export function lightChange(last: ReflectedLight | undefined, state: ReflectedLight) {
    if (!last || last.vehicle !== state.vehicle) return 'scene';
    const before = last.conditions;
    const current = state.conditions;
    const sun = current.sun;
    const alignment = sun.x * before.sun.x + sun.y * before.sun.y + sun.z * before.sun.z;
    // More than six degrees of solar movement is a jump. Below that,
    // the paint can pick up the new light one cube face at a time.
    if (before.time !== current.time || before.weather !== current.weather || before.season !== current.season
        || alignment < Math.cos(6 * Math.PI / 180)) return 'scene';
    if (before.headlights !== current.headlights || last.beams !== state.beams || last.brakes !== state.brakes
        || last.phase?.fourth !== state.phase?.fourth || last.phase?.roger !== state.phase?.roger) return 'lamps';
    return alignment < Math.cos(0.1 * Math.PI / 180) ? 'sun' : 'none';
}
