import { onboard, type Vehicle } from '../car/vehicles.ts';
import type { Car } from './car.ts';
import { clamp } from '../world/roads.ts';

export type Doors = 'closed' | 'open' | { motion: 'opening' | 'closing'; progress: number };
export const doorSeconds = 1.45;

export function hasPassengerDoors(vehicle: Vehicle) {
    return onboard[vehicle] === 'doors';
}

export function doorAction(car: Car) {
    if (!hasPassengerDoors(car.vehicle)) return;
    if (car.speed !== 0) return 'locked';
    const state = car.doors;
    return state === 'open' || (state !== 'closed' && state.motion === 'opening') ? 'close' : 'open';
}

export function toggleDoors(car: Car) {
    const action = doorAction(car);
    if (action === 'close' || action === 'open') {
        const state = car.doors;
        const progress = state === 'closed' ? 0 : state === 'open' ? 1 : state.progress;
        car.doors = { motion: action === 'open' ? 'opening' : 'closing', progress };
    }
}

export function advanceDoors(state: Doors, dt: number): Doors {
    if (typeof state === 'string' || dt <= 0) return state;
    const progress = state.progress + (state.motion === 'opening' ? dt : -dt) / doorSeconds;
    if (progress >= 1) return 'open';
    if (progress <= 0) return 'closed';
    return { motion: state.motion, progress };
}

// Leave the rubber gasket before travelling past adjacent windows. Reverse
// the same curve on closing so a second tap can turn a panel around in place.
export function doorMotion(state: Doors) {
    const t = state === 'closed' ? 0 : state === 'open' ? 1 : state.progress;
    function ease(value: number) {
        const u = clamp(value, 0, 1);
        return u * u * (3 - 2 * u);
    }
    return { clearance: ease(t / 0.22), slide: ease((t - 0.17) / 0.83) };
}
