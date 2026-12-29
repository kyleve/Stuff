import type { Bench } from './bench.ts';
import { fourSeatScale, timberFinish, type Boards } from './wood.ts';
import type { Polygon } from '../../rendering/geometry.ts';
import { disc, type Shadow, type WallContext, type WallSurface } from './geometry.ts';
import type { Projection } from './perspective.ts';

export const closeBackHeight = 6.95;

type Part = { shape: Polygon; color: string; relief: number } & (
    | { surface: WallSurface }
    | { tint: true }
    | { shadow: Shadow }
);

// On the 167 St platform the six seats span 29 squares along the
// back and 36 at the lip. The steel loops are open all the way to
// the wall. Measure the visible extent from the projected pieces,
// including both foot plates, before fitting a crop to the wall.
// https://commons.wikimedia.org/wiki/File:Reopening_of_167_St_on_the_B,_D_lines_(46701858381).jpg
export function closeBench({ project, pitch, light }: Projection, offset: number, wood: Boards, timber?: Bench['timber']) {
    const parts: Part[] = [];
    const finish = timberFinish(wood);
    // The four seats under PRINCE ST have broad dividers and a
    // low back. Measure the timber against the white brick courses.
    // https://commons.wikimedia.org/wiki/File:NYC_Subway_-_Prince_Street_Station_-_Sign_2.jpg
    const wide = timber === 'fourSeats';
    const fullBack = timber === 'fullBack' || wide;
    const along = (x: number) => offset + (wide ? fourSeatScale.width * x : x);
    const point = (x: number, h: number, distance: number) => wide
        ? project(along(x), fourSeatScale.height * h, fourSeatScale.depth * distance)
        : project(along(x), h, distance);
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
        if (timber) {
            timberFoot(x);
            continue;
        }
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

    // Both versions of the 46 St bench have thick wooden legs.
    // A steel angle bolts each leg to the paving on the inside.
    function timberFoot(x: number) {
        const inner = x - .46 * Math.sign(x);
        const angle = inner - Math.sign(x) * .94;
        const left = Math.min(inner, angle);
        parts.push({
            shape: face(x - .48, 0, .96, .12, 4.38), color: '#171210', relief: 1.02,
            shadow: { kind: 'ledge', reach: .38 * pitch },
        });
        material(side(inner, 0, 4.08, 1.21, 4.38), '#1e170e', 1.14, 'matteWood');
        material(face(x - .46, 0, .92, 4.08, 4.38), finish.leg, 1.28, finish.upright);
        material(face(x - .46, 0, .06, 4.08, 4.38), finish.rim, 1.31, 'uprightWood');
        material(top(left, .05, .94, 1.36, 4.3), '#1c1919', 1.32);
        material(side(inner, .05, .8, 1.36, 4.3), '#201d1e', 1.37);
        material(side(inner, .8, .04, 1.36, 4.3), '#54483c', 1.39);
        for (const z of [1.72, 3.91]) {
            for (const [u, v] of [point((inner + angle) / 2, .085, z), point(inner, .44, z)]) {
                material(disc(u, v, .114 * pitch), '#121015', 1.4);
                material(disc(u, v, .075 * pitch), '#817663', 1.43);
                material(disc(u, v - .031 * pitch, .042 * pitch), '#c5bda5', 1.46);
            }
        }
    }

    // The back tilts away at the top. Both long edges cast a
    // continuous shadow across the brick joints behind the bench.
    // The polished wooden arms on High St come right up
    // against the back. On 46 St they stand outside its ends.
    const half = fullBack ? 14.52 : 14.06;
    const high = closeBackHeight, low = high - 2.17;
    function plank(a: number, b: number) {
        const edge = (x: number, y: number) => point(x, y, .67 + .25 * (high - y));
        return [edge(-half, a), edge(half, a), edge(half, b), edge(-half, b)];
    }
    parts.push({ shape: plank(low + .09, low), color: wood.edge, relief: 1, shadow: { kind: 'ledge', reach: 1.8 * pitch } });
    if (timber === 'open') {
        for (let i = -2; i <= 2; i++) {
            material(face(i * 4.68 - .21, 4.18, .42, .91, 1.27), '#382419', 1.21, 'uprightWood');
        }
    }
    material(plank(high, low), wood.back, 1.29, wood.backSurface);
    material(plank(high, high - .071), wood.top, 1.32, 'wood');
    material(plank(low + .073, low), wood.edge, 1.36, 'wood');

    const seat = 4.24, front = 5.16;
    // Project the shadow from the rear edge onto the wall. It
    // extends past the feet to the front edge of the seat.
    const floor = project(0, 0, 0)[1];
    const shadowEnd = point(0, 0, front)[1];
    parts.push({
        shape: face(-14.7, seat - .63, 29.4, .3, 1.2), color: wood.edge, relief: 1.4,
        shadow: { kind: 'ledge', floor, reach: shadowEnd - floor, light },
    });
    material(top(-14.74, seat, 29.48, 1.19, front), wood.seat, 1.56, wood.seatSurface);
    material(face(-14.74, seat - .63, 29.48, .63, front), wood.lip, 1.73, wood.seatSurface);
    const lip = fullBack ? .063 : .12;
    material(face(-14.74, seat - lip, 29.48, lip, front), wood.rim, 1.78, 'wood');
    material(face(-14.74, seat - .63, 29.48, .056, front), wood.edge, 1.8, 'wood');

    // The black pipe at the right of the 2022 view also appears
    // in a 2007 view with an open seat and only low battens.
    // https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_07.jpg
    // https://commons.wikimedia.org/wiki/File:46th_Street_Station_by_David_Shankbone.jpg
    function timberDivider(x: number, end: boolean) {
        if (!end && timber === 'open') {
            material(top(x - .24, seat, .48, 1.21, 4.78), wood.edge, 1.67, 'wood');
            material(top(x - .18, seat + .07, .36, 1.24, 4.71), '#715438', 1.72, 'wood');
            return;
        }
        const polished = wood.backSurface === 'varnishedWood';
        const w = end ? .91 : .58;
        const h = end ? 1.92 : 1.28;
        const z = end ? front : 4.94;
        const base = end ? seat - .66 : seat;
        const left = x - w / 2;
        const inner = x + w / 2 - (along(x) > 0 ? w : 0);
        const cap = base + h;
        // The upper landing tube runs along the bench. Each
        // divider screens a little light from the adjacent seats.
        if (fullBack) {
            for (const spread of [.84, .49, .27]) {
                const a = Math.max(-14.73, left - spread);
                const b = Math.min(14.73, left + w + spread);
                parts.push({
                    shape: top(a, seat, b - a, 1.21, z), color: '#b4a49f', relief: 0, tint: true,
                });
            }
        }
        material(top(left - .14, seat, w + .31, 1.31, z), '#342618', 1.7, 'wood');
        material(side(inner, base, h, 1.21, z), finish.arm, 1.81, finish.side);
        material(side(inner, cap - .11, .11, 1.21, z), wood.lip, 1.85, 'wood');
        material(top(left, cap, w, 1.21, z), wide ? wood.top : wood.back, 1.88, wide ? 'wood' : wood.backSurface);
        material(top(left, cap + .01, .054, 1.21, z), wood.top, 1.89, 'wood');
        if (polished) {
            material(top(left + w - .045, cap, .045, 1.25, z), '#806042', 1.9, 'wood');
            material(top(left + .093, cap + .006, w - .18, z - .23, z), finish.cap, 1.91, 'varnishedWood');
        }
        const edge = .087;
        material([
            point(left, base, z), point(left, cap - edge, z), point(left + edge, cap, z),
            point(left + w - edge, cap, z), point(left + w, cap - edge, z), point(left + w, base, z),
        ], finish.end, 1.92, finish.upright);
        material(face(left + edge, cap - .075, w - 2 * edge, .045, z), wood.rim, 1.96, polished ? 'varnishedWood' : 'wood');
        material(face(left + .035, base + .04, .04, h - .16, z), wood.lip, 1.99, 'uprightWood');
    }

    const seatsPerSide = wide ? 2 : 3;
    for (let i = -seatsPerSide; i <= seatsPerSide; i++) {
        const x = (wide ? fourSeatScale.spacing : 4.68) * i;
        const end = Math.abs(i) === seatsPerSide;
        if (timber) {
            timberDivider(x + (end ? .37 * Math.sign(i) : 0), end);
            continue;
        }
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
        x, width: Math.max(...xs) - x,
        top: Math.min(...points.map(([, y]) => y)),
        bottom: Math.max(shadowEnd, ...points.map(([, y]) => y)),
        draw({ overhang, tile, stencil }: WallContext) {
            for (const piece of parts) {
                const { shape, color, relief } = piece;
                if ('shadow' in piece) overhang(shape, color, relief, piece.shadow);
                else if ('tint' in piece) stencil(shape, color);
                else tile(shape, color, relief, piece.surface);
            }
        },
    };
}
