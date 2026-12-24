import type { Footprint } from './footprints.ts';
import { bearing, distance, mix, type Point } from './roads.ts';

// Orient a thin collision box along the same two endpoints as every
// fence panel. Separate paths leave the entrance gates open.
export function fenceLine(path: Point[], height: number) {
    return path.slice(1).map((b, i) => {
        const a = path[i];
        return { ...mix(a, b, 0.5), a, b, width: 0.075, depth: distance(a, b), yaw: -bearing(a, b), height };
    });
}

export interface Equipment {
    fencing: ReturnType<typeof fenceLine>;
    goals: Footprint[];
    hoops: (Point & { yaw: number })[];
    climbers: Footprint[];
}
