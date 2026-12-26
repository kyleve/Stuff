import rows from './data/culverts.json' with { type: 'json' };
import channels from './data/ditches.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import { bearing, type Point } from './roads.ts';

export const ditches = channels.map(line => line.map(([x, z]) => ({ x, z })));

// The bank covers the rest of each pipe. The channel floor hides the
// bottom of the opening beneath silt.
export const pipeInset = 1.27;

export function culverts(elevation: Elevation) {
    return rows.map(([ax, az, bx, bz, diameter]) => {
        const a = { x: ax, z: az }, b = { x: bx, z: bz };
        const radius = diameter / 2;
        const mouth = (p: Point, toward: Point) => ({
            ...p, heading: bearing(p, toward), radius, y: elevation(p) + radius * 0.28,
        });
        return [mouth(a, b), mouth(b, a)] as const;
    });
}

export type PipeMouth = ReturnType<typeof culverts>[number][number];
