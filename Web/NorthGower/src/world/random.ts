import type { Point } from './roads.ts';

// Stable placement means that changing one garden doesn't reshuffle its neighbours.
export function randomAt(point: Point) {
    let state = Math.imul(Math.round(point.x * 100), 73856093) ^ Math.imul(Math.round(point.z * 100), 19349663);
    return () => {
        state = (Math.imul(1664525, state) + 1013904223) >>> 0;
        return state / 4294967296;
    };
}
