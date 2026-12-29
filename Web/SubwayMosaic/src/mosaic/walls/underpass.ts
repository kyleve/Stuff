import type { Point, Polygon } from '../../rendering/geometry.ts';
import { cutAbove } from '../ind/grid.ts';
import { closeBench } from './close-bench.ts';
import { disc, type WallContext, type WallSurface } from './geometry.ts';
import type { Projection } from './perspective.ts';
import { roundSockets } from './stone.ts';
import { boards } from './wood.ts';

export interface Underpass {
    down: 'left' | 'right';
    seat?: keyof typeof boards;
}

// The railing ends at the platform edge. Looking along the tiles at
// Spring St, the landing begins two squares past the first letter.
// The flight drops about two courses for every three across.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-05)_04_-_Underpass.jpg
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_22_-_Underpass.jpg
const depth = 13.8;
const guardPlane = depth + .33;
const footing = guardPlane + .57;
const lipEnd = .55;
const length = 32;
const first = -4;
const steps = 14;
const run = length / steps;
const rise = 1.54;
const slope = rise / run;
export const guardHeight = 10.79;

type Project = Projection['project'];

// A standing view looks across the near lip of the opening. The
// bench, its floor shadow and the balustrade stand in front of it.
export function underpass(view: Projection, { down, seat }: Underpass, curb: number, signWidth: number) {
    const side = down === 'left' ? -1 : 1;
    const { project, pitch } = view;
    // The camera looks at the center of the sign. Odd-width names
    // put that axis through a tile, but stairs start on a joint.
    const column = signWidth / (2 * pitch);
    const start = Math.round(column + side * first) - column;
    const at: Project = (x, h, z) => project(start + side * x, h, z);
    const lip = at(0, 0, depth)[1];
    // With a tall tablet the rear handrail can enter the picture
    // before the taller post at the front. Bound both depths.
    const top = Math.min(at(0, guardHeight, 0)[1], at(0, guardHeight, depth)[1]);
    const bench = seat && closeBench({
        ...view, project: (x, h, z) => project(x, h, depth + .51 + z),
    }, start + side * length / 2, boards[seat], 'divided');
    // The coping conceals the treads. Its base projects farther
    // toward us and can extend below the opening on tall designs.
    const front = [at(-lipEnd, 0, footing)[0], at(length + lipEnd, 0, footing)[0]];
    const x = Math.min(...front, bench?.x ?? Infinity);
    const right = Math.max(...front, bench ? bench.x + bench.width : -Infinity);
    return {
        x, width: right - x, bottom: Math.max(bench?.bottom ?? lip, at(0, 0, footing)[1]),
        draw(context: WallContext) {
            const { crop } = context;
            if (crop.y + crop.height < top - pitch) return;
            const [socket, floor] = at(-7.35, 0, 0);
            roundSockets(context, pitch, floor, socket, -side);
            stairwell(context, at, curb, lip);
            guard(context, at);
            bench?.draw(context);
        },
    };
}

function stairwell(context: WallContext, at: Project, curb: number, lip: number) {
    const { tile, white } = context;
    const cut = (shape: Polygon, color: string, level: number, surface?: WallSurface) =>
        cutAbove(shape, lip, piece => tile(piece, color, level, surface));
    // Continue the existing white courses through the opening in the
    // curb. The sloped skirting below cuts off their lower corners.
    for (let row = 0; at(0, curb - row, 0)[1] < lip; row++) {
        const h = curb - row;
        for (let x = 0; x < length; x++) {
            cut([at(x, h, 0), at(x + 1, h, 0), at(x + 1, h - 1, 0), at(x, h - 1, 0)], white, 0);
        }
    }
    // The short return at the end of the flight is perpendicular
    // to the inscription. Its joints converge along the platform.
    for (let z = 0; z < depth; z++) {
        const next = Math.min(z + 1, depth);
        for (let h = 0; at(length, h, z)[1] < lip; h--) {
            cut([at(length, h, z), at(length, h, next), at(length, h - 1, next), at(length, h - 1, z)],
                '#978e75', 0);
        }
    }
    const trim = (x: number, y: number) => at(x, curb + y - x * slope, 0);
    const width = 1 / Math.hypot(1, slope);
    for (let x = 0; x < length && trim(x, 1)[1] < lip; x += width) {
        const next = Math.min(x + width, length);
        cut([trim(x, 0), trim(next, 0), trim(next, -4), trim(x, -4)], '#6a5a49', .31, 'granite');
        cut([trim(x, 1), trim(next, 1), trim(next, 0), trim(x, 0)], white, 0);
    }

    // The feature nearest the viewer is the yellow-ended landing
    // plate. The risers below it disappear behind the near coping.
    const visible = (lip - at(0, 0, 0)[1]) / (at(0, -rise, 0)[1] - at(0, 0, 0)[1]);
    for (let n = Math.min(steps - 1, Math.floor(visible)); n >= 0; n--) {
        const x = n * run;
        const h = -n * rise;
        function tread(l: number, r: number, back: number, front: number, color: string, level: number) {
            cut([at(x + l, h, back), at(x + r, h, back), at(x + r, h, front), at(x + l, h, front)],
                color, level, 'plaster');
        }
        const edge = x + run;
        cut([at(edge, h, 0), at(edge, h - rise, 0), at(edge, h - rise, depth), at(edge, h, depth)], '#241e1c', .25, 'plaster');
        tread(0, run, 0, depth, n ? '#373335' : '#756f65', .35);
        for (let k = 0; k < 8; k++) {
            const u = (k + .52) * run / 8;
            tread(u, u + .056, 0, depth, n ? '#211e20' : '#504d47', .38);
        }
        tread(run - .19, run, 0, depth, '#908980', .45);
        tread(run - .14, run - .1, 0, depth, '#b6b2a7', .5);
        if (!n) {
            for (const z of [.27, depth - 1.71]) tread(.07, run - .16, z, z + 1.44, '#f3ba17', .56);
        }
    }
    handrails(context, at, lip);
}

// The stainless rail turns down a little beyond the first socket.
// Broad reflections run along the top of the tube, with a much
// sharper highlight on the side facing the opposite platform.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2019-02-24)_03.jpg
function handrails({ tile, overhang }: WallContext, at: Project, lip: number) {
    const height = 8.45;
    const turn = 1.97;
    const unit = at(0, 0, 0)[1] - at(0, 1, 0)[1];
    function mount(u: number, h: number, r: number) {
        const [x, y] = at(u, h, 0);
        for (const [radius, color, level] of [
            [1, '#302825', .66], [.85, '#81766a', .76], [.63, '#352b26', .81],
        ] as const) {
            cutAbove(disc(x, y, r * unit * radius), lip, piece => tile(piece, color, level, 'plaster'));
        }
    }
    const edge = (point: Point, dy: number): Point => [point[0], point[1] + dy * unit];
    function rod(a: Point, b: Point, r: number, shadow = false) {
        const band = (u: number, v: number): Polygon => [edge(a, u * r), edge(b, u * r), edge(b, v * r), edge(a, v * r)];
        if (shadow) {
            cutAbove(band(-1, 1), lip, piece => overhang(piece, '#121014', .94,
                { kind: 'rail', drop: 1.08 * unit, penumbra: .39 * unit }));
        }
        for (const [u, v, color, z] of [
            [-1, 1, '#2d2726', .97], [-.84, .36, '#766a59', 1], [-.75, -.42, '#b8ac96', 1.1],
            [-.31, -.04, '#f1ebd9', 1.17], [.41, .74, '#534c45', 1.07],
        ] as const) {
            cutAbove(band(u, v), lip, piece => tile(piece, color, z, 'plaster'));
        }
    }
    mount(-2.09, height, .41);
    const z = .94;
    rod(at(-2.09, height, 0), at(-2.09, height, z), .22);
    for (let u = 4; u < length; u += 10.4) {
        const h = height - (u - turn) * slope;
        if (at(u, h, 0)[1] > lip) break;
        mount(u, h - .68, .29);
        rod(at(u, h - .68, 0), at(u, h - .68, z), .115);
        const [x, y] = at(u, h, z);
        cutAbove([[x - .086 * unit, y], [x + .086 * unit, y], [x + .086 * unit, y + .85 * unit],
            [x - .086 * unit, y + .85 * unit]], lip, part => tile(part, '#352c28', .89, 'plaster'));
    }
    const elbow = at(turn, height, z);
    rod(at(-2.09, height, z), elbow, .186, true);
    rod(elbow, at(length, height - (length - turn) * slope, z), .217, true);

    // The other rail returns into the first upright, a little
    // above the seat back. Only the far rail shadows the wall.
    const inside = depth - 1.04;
    const bend = at(1.05, 7.75, inside);
    rod(at(0, 7.75, depth), bend, .24);
    rod(bend, at(15, 7.75 - (15 - 1.05) * slope, inside), .3);
}

// Two bays of thirteen narrow pickets sit between three square
// uprights. The middle post stops at the underside of the timber.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_17_-_Underpass.jpg
function guard({ tile, overhang }: WallContext, at: Project) {
    const cap = 9.68;
    const z = guardPlane;
    function face(x: number, y: number, w: number, h: number, d = z): Polygon {
        return [at(x, y + h, d), at(x + w, y + h, d), at(x + w, y, d), at(x, y, d)];
    }
    function top(x: number, y: number, w: number, back: number, front: number): Polygon {
        return [at(x, y, back), at(x + w, y, back), at(x + w, y, front), at(x, y, front)];
    }
    const metal = (shape: Polygon, color: string, relief: number) => tile(shape, color, relief, 'plaster');
    const span = length / 2;
    for (let i = 0; i < 2; i++) {
        for (let k = 0; k < 13; k++) {
            const x = span * i + 1.21 + k * (span - 2.42) / 12;
            metal(face(x - .109, .54, .218, cap - .54), '#100f14', 1.22);
            metal(face(x - .09, .54, .029, cap - .54), '#383432', 1.26);
        }
    }
    const unit = at(0, 0, z)[1] - at(0, 1, z)[1];
    overhang(face(-lipEnd, 0, length + 2 * lipEnd, .53, footing), '#0d0c10', 1.35, { kind: 'ledge', reach: .68 * unit });
    metal(top(-lipEnd, .53, length + 2 * lipEnd, depth, footing), '#252323', 1.45);
    metal(face(0, cap - .13, length, .21, z + .11), '#0c0a0f', 1.49);
    tile(top(0, cap + .4, length, depth, z + .31), '#d7bd8c', 1.56, 'wood');
    tile(face(0, cap, length, .4, z + .31), '#9b754b', 1.62, 'wood');
    tile(face(0, cap + .36, length, .052, z + .31), '#ba9c72', 1.74, 'wood');
    tile(face(0, cap, length, .069, z + .31), '#543519', 1.69, 'wood');
    metal(face(0, cap + .385, length, .031, z + .31), '#e9d6ad', 1.75);
    for (const x of [0, span, length]) {
        const end = x !== span;
        const h = end ? guardHeight : cap - .08;
        const width = end ? .78 : .69;
        const left = x - width / 2;
        metal(face(left, .49, width, h - .49, z + .35), '#101014', 1.81);
        metal(face(left + .053, .49, .072, h - .49, z + .35), '#302a28', 1.9);
        metal(face(left + width - .11, .49, .073, h - .49, z + .35), '#08070a', 1.84);
        metal(face(left - .11, .44, width + .22, .26, z + .45), '#17161a', 1.95);
        metal(face(left - .11, .69, width + .22, .038, z + .45), '#373234', 2.02);
        metal(face(left - .042, h - .1, width + .084, .1, z + .42), '#29262a', 2.01);
    }
}
