import { noise } from '../../rendering/noise.ts';
import type { Boards } from './bench.ts';
import type { Polygon } from '../../rendering/geometry.ts';
import { disc, type Shadow, type WallContext, type WallSurface } from './geometry.ts';
import type { Projection } from './perspective.ts';

export const closeBackHeight = 6.95;

type Part = { shape: Polygon; color: string; relief: number } & (
    | { surface: WallSurface }
    | { shadow: Shadow }
);

// On the 167 St platform the six seats span 29 squares along the
// back and 36 at the lip. The steel loops are open all the way to
// the wall. Measure the visible extent from the projected pieces,
// including both foot plates, before fitting a crop to the wall.
// https://commons.wikimedia.org/wiki/File:Reopening_of_167_St_on_the_B,_D_lines_(46701858381).jpg
export function closeBench({ project, pitch }: Projection, offset: number, wood: Boards) {
    const parts: Part[] = [];
    const point = (x: number, h: number, distance: number) => project(offset + x, h, distance);
    const material = (shape: Polygon, color: string, relief: number, surface: WallSurface = 'plaster') =>
        parts.push({ shape, color, relief, surface });
    function face(x: number, y: number, w: number, h: number, z: number) {
        return [point(x, y + h, z), point(x + w, y + h, z), point(x + w, y, z), point(x, y, z)];
    }
    function top(x: number, y: number, w: number, rear: number, front: number) {
        return [point(x, y, rear), point(x + w, y, rear), point(x + w, y, front), point(x, y, front)];
    }
    function side(x: number, y: number, h: number, rear: number, front: number) {
        return [point(x, y + h, rear), point(x, y + h, front), point(x, y, front), point(x, y, rear)];
    }

    // The feet are closer to the viewer than the wall-floor junction.
    for (const x of [-9.4, 9.4]) {
        parts.push({ shape: face(x - .54, 0, 1.08, .09, 3.65), color: '#201b18', relief: 1.02, shadow: { kind: 'ledge', reach: .33 * pitch } });
        material(top(x - .54, .09, 1.08, 1.53, 3.65), '#322a25', 1.08);
        for (const z of [1.76, 3.41]) {
            const [u, v] = point(x - Math.sign(x) * .43, .1, z);
            material(disc(u, v, .069 * pitch), '#8c7b70', 1.24);
        }
        material(side(x - Math.sign(x) * .32, .09, 3.95, 1.72, 3.39), '#110e0f', 1.13);
        material(face(x - .32, .09, .64, 3.95, 3.39), '#292421', 1.18);
        material(face(x - .32, .09, .044, 3.95, 3.39), '#5b514b', 1.21);
    }

    // The back tilts away at the top. Both long edges cast a
    // continuous shadow across the brick joints behind the bench.
    const half = 14.06;
    const high = closeBackHeight, low = high - 2.17;
    function plank(a: number, b: number) {
        const edge = (x: number, y: number) => point(x, y, .67 + .25 * (high - y));
        return [edge(-half, a), edge(half, a), edge(half, b), edge(-half, b)];
    }
    parts.push({ shape: plank(low + .09, low), color: wood.edge, relief: 1, shadow: { kind: 'ledge', reach: 1.8 * pitch } });
    material(plank(high, low), wood.back, 1.29, 'oak');
    material(plank(high, high - .071), wood.top, 1.32, 'wood');
    material(plank(low + .073, low), wood.edge, 1.36, 'wood');

    const seat = 4.24, front = 5.16;
    // Project the shadow from the rear edge onto the wall. It
    // extends past the feet to the front edge of the seat.
    const floor = project(0, 0, 0)[1];
    const shadowEnd = project(0, 0, front)[1];
    parts.push({
        shape: face(-14.7, seat - .63, 29.4, .3, 1.2), color: wood.edge, relief: 1.4,
        shadow: { kind: 'ledge', floor, reach: shadowEnd - floor },
    });
    material(top(-14.74, seat, 29.48, 1.19, front), wood.seat, 1.56, 'oak');
    material(face(-14.74, seat - .63, 29.48, .63, front), wood.lip, 1.73, 'oak');
    material(face(-14.74, seat - .12, 29.48, .12, front), wood.rim, 1.78, 'wood');
    material(face(-14.74, seat - .63, 29.48, .056, front), wood.edge, 1.8, 'wood');

    for (let i = -3; i <= 3; i++) {
        const x = 4.68 * i;
        const end = Math.abs(i) === 3;
        const w = end ? .76 : .61;
        const h = end ? 1.26 : .68;
        const z = end ? 4.96 : 4.49;
        const s = x + offset < 0 ? x + w / 2 : x - w / 2;
        const left = x - w / 2;
        const base = end ? .19 : .083;
        material(top(left - .05, seat, w + .11, 1.31, z + .19), '#4c2e21', 1.65, 'wood');
        material(face(left, seat, w, h, 1.4), '#181515', 1.68);
        material(top(left, seat + base, w, 1.24, z), '#52453e', 1.74);
        for (const y of [seat, seat + h - base]) material(side(s, y, base, 1.24, z), '#1d1817', 1.8);
        material(top(left, seat + h, w, 1.24, z), '#4b4240', 1.86);
        material(side(s, seat, h, z - .16, z), '#141010', 1.88);
        const high = seat + h;
        material([
            point(left, seat + .068, z), point(left, high - .098, z), point(left, high - .034, z - .025),
            point(left, high, z - .085), point(left + w, high, z - .085), point(left + w, high - .034, z - .025),
            point(left + w, high - .098, z), point(left + w, seat + .068, z),
            point(left + w, seat, z - .048), point(left, seat, z - .048),
        ], '#30292a', 1.92);
        material(face(left, high - .114, w, .067, z), '#544c4b', 1.96);
        material(face(left, high - .062, w, .029, z), '#a79b94', 1.97);
    }

    const points = parts.flatMap(piece => piece.shape);
    const xs = points.map(([x]) => x);
    const x = Math.min(...xs);
    return {
        x, width: Math.max(...xs) - x, bottom: Math.max(shadowEnd, ...points.map(([, y]) => y)),
        draw({ overhang, tile }: WallContext) {
            for (const piece of parts) {
                const { shape, color, relief } = piece;
                if ('shadow' in piece) overhang(shape, color, relief, piece.shadow);
                else tile(shape, color, relief, piece.surface);
            }
        },
    };
}

// The boards are laminated from narrower strips. Each has its
// own growth rings. Fade the fine lines below two pixels per ring.
export function oakGrain(x: number, y: number, pitch: number) {
    const layer = Math.floor(.36 * y);
    const u = x + layer * 47;
    const turn = .49 * noise(.084 * u, .15 * y) + .23 * noise(.14 * u, .36 * y);
    const ridge = 12.24 * (y + turn) + 2 * noise(.18 * u, y);
    const energy = Math.min(1, Math.max(0, (pitch - 2.1) * .26));
    const ring = energy * (18 * Math.sin(ridge) + 7 * Math.cos(2 * ridge) * energy);
    return ring + 28 * noise(0, layer) + 36 * noise(.37 * u, 5 * y);
}
