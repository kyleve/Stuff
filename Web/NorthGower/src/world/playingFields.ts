import type { Footprint } from './footprints.ts';
import { bearing, distance, mix, offset, type Point } from './roads.ts';

// Orient a thin collision box along the same two endpoints as every
// fence panel. Separate paths leave the entrance gates open.
export function fenceLine(path: Point[], height: number) {
    return path.slice(1).map((b, i) => {
        const a = path[i];
        return { ...mix(a, b, 0.5), a, b, width: 0.075, depth: distance(a, b), yaw: -bearing(a, b), height };
    });
}

// Survey points mark the front posts. The entire net is behind them,
// so the centre of the collision footprint lies half a depth back.
export function soccerGoal(front: Point, yaw: number, width: number, height: number, depth: number) {
    return { ...offset(front, -yaw, 0, depth / 2), front, yaw, width, height, depth };
}

export interface Equipment {
    fencing: ReturnType<typeof fenceLine>;
    goals: ReturnType<typeof soccerGoal>[];
    hoops: (Point & { yaw: number })[];
    climbers: (Footprint & { cap?: number })[];
}
