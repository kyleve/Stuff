import { random, type Point, type Polygon } from '../../rendering/geometry.ts';
import { brickCourse, indSquare, type WallContext } from './geometry.ts';

type Edge = [course: number, left: number, right: number];
type Face = (u: number, v: number) => Point;

// Mark both sides of the break at each joint. Each pair of edges
// bounds one course of mortar. Draw the dark bed first so small
// gaps between pads show its depth in the vector export too.
export function missingTiles(
    { tile, sign }: WallContext, point: Face, edges: Edge[],
    { backing, shades, level = 0, runningAbove }: {
        backing: string; shades: [string, ...string[]]; level?: number; runningAbove?: number;
    },
) {
    const roll = random(1461);
    const side = brickCourse / indSquare;
    const origin = (sign.x - point(0, 0)[0]) / indSquare;
    const edge = (side: 1 | 2) => edges.map(row => point(row[side], row[0]));
    tile([...edge(1), ...edge(2).reverse()], backing, level - 1.26, 'cement');
    for (let i = 1; i < edges.length; i++) {
        const [top, a, b] = edges[i - 1];
        const [bottom, c, d] = edges[i];
        if (top === bottom) continue;
        // The bricks above the stripe overlap by half their width.
        const brick = runningAbove !== undefined && bottom <= runningAbove;
        const width = brick ? 2 * side : 1;
        const shift = brick ? origin + (Math.round((runningAbove - bottom) / side) % 2) * side : 0;
        const left = Math.min(a, c);
        const start = Math.floor((left - shift) / width) * width + shift;
        for (let col = start; col < Math.max(b, d); col += width) {
            if (col + width < left + .04 || col > Math.max(b, d) - .04) continue;
            const shade = Math.floor((i - 1 + .8 * roll()) / (edges.length - 1) * shades.length);
            const spread = .961 + .16 * roll();
            const pad: Polygon = [];
            for (const [u, v] of corners) {
                const t = Math.max(0, Math.min(1, .5 + (v - .5) * spread + .19 * (roll() - .5)));
                const x = col + (.5 + (u - .5) * spread + .19 * (roll() - .5)) * width;
                const cut = Math.max(a + t * (c - a), Math.min(b + t * (d - b), x));
                pad.push(point(cut, top + t * (bottom - top)));
            }
            tile(pad, shades[shade], level - .99 + .32 * roll(), 'cement');
        }
    }
}

const corners: Polygon = [
    [.13, .035], [.47, .02], [.86, .04], [.96, .15],
    [.99, .55], [.97, .85], [.87, .97], [.57, .98],
    [.15, .97], [.04, .85], [.02, .38], [.045, .15],
];
