import { random } from '../../rendering/geometry.ts';
import { patch } from '../patch.ts';
import type { WallTile } from './geometry.ts';

type Joint = [number, number, number, number];

// Adjacent stripes share a cut all the way around a bend. Each joint
// gives the ends of the cut. A taper can end in a single triangular tip.
export function glassRows(tile: WallTile, size: number) {
    const choose = random(81);
    return function rows(colors: string[], ...joints: Joint[]) {
        for (let i = 1; i < joints.length; i++) {
            const [x, y, a, b] = joints[i - 1], [u, v, c, d] = joints[i];
            const length = (Math.hypot(u - x, v - y) + Math.hypot(c - a, d - b)) / 2;
            const count = Math.max(1, Math.round(length / size));
            patch(tile, count, colors.length, (s, t) => [
                (x + s * (u - x)) * (1 - t) + (a + s * (c - a)) * t,
                (y + s * (v - y)) * (1 - t) + (b + s * (d - b)) * t,
            ], (_, row) => {
                const choice = choose();
                if (choice < .1 && row > 0) return colors[row - 1];
                if (choice > .9 && row + 1 < colors.length) return colors[row + 1];
                return colors[row];
            });
        }
    };
}
