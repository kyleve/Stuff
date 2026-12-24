import { buildings, onDriveway } from './buildings.ts';
import channels from './data/ditches.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import { proximity } from './proximity.ts';
import { bearing, distance, nearPavement, offset, type Point, type Pose } from './roads.ts';

export const ditches = channels.map(line => line.map(([x, z]) => ({ x, z })));
const nearEnds = proximity(ditches.flatMap(line => [line[0], line[line.length - 1]]), () => 4);

function ditchEnd(target: Point) {
    let closest: Point | undefined;
    let gap = 3.85;
    for (const p of nearEnds(target)) {
        const d = distance(target, p);
        if (d < gap) {
            closest = p;
            gap = d;
        }
    }
    return closest;
}

interface Mouth extends Pose {
    y: number;
    cover: number;
}

// Ditch tips locate the gap but can be a metre or so off the slope.
// Prefer a site near the tip where the fill covers the whole pipe one
// metre in. Silt hides the bottom of the opening.
function mouth(tip: Point, other: Point, elevation: Elevation) {
    const heading = bearing(tip, other);
    let best: Mouth | undefined;
    let score = -Infinity;
    for (let step = -10; step <= 10; step++) {
        const p = offset(tip, heading, 0, step * 0.15);
        if (onDriveway(p, 0.26) || nearPavement(p, 1.04)) continue;
        const y = elevation(p);
        const cover = Math.min(...[-0.18, 0, 0.18].map(x => elevation(offset(p, heading, x, 1)))) - y;
        const value = Math.min(cover, 0.31) - Math.abs(step) * 0.005;
        if (value > score) {
            best = { ...p, y, heading, cover };
            score = value;
        }
    }
    return best;
}

export function culverts(elevation: Elevation) {
    const pipes: { ends: [Mouth, Mouth]; radius: number }[] = [];
    for (const { style, drive } of buildings) {
        if (!style || !drive) continue;
        for (const path of drive.paths) {
            // The principal drive starts at the road. A return branch ends there.
            const [kerb, front] = path[0] === drive.kerb ? path : path.toReversed();
            const heading = bearing(kerb, front);
            const end = (side: number) => ditchEnd(offset(kerb, heading, side * (drive.width / 2 + 1.25), 3.5));
            const a = end(-1), b = end(1);
            if (!a || !b || distance(a, b) < drive.width) continue;
            if (Math.abs(Math.cos(bearing(a, b) - heading)) > 0.36) continue;
            const left = mouth(a, b, elevation), right = mouth(b, a, elevation);
            if (!left || !right || Math.abs(left.y - right.y) > 0.048 * distance(left, right)) continue;
            // The centre is 0.4 radii above the channel floor. Allow another
            // 35 mm of cover above the crown, even at the shallower end.
            const radius = Math.min(0.18, (Math.min(left.cover, right.cover) - 0.035) / 1.4);
            if (radius >= 0.12) pipes.push({ ends: [left, right], radius });
        }
    }
    return pipes;
}

export function pipeMouths(elevation: Elevation) {
    return culverts(elevation).flatMap(({ ends, radius }) => ends.map(end => ({ ...end, radius })));
}

export type PipeMouth = ReturnType<typeof pipeMouths>[number];
