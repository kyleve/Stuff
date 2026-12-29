import { curve, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { closeBench } from './close-bench.ts';
import { disc, paintedWall, passagePitch as p, type WallContext, type WallSubject } from './geometry.ts';
import { flake, lastCourse } from './high-passage.ts';
import { barrel, tubeSection } from './passage-pipes.ts';
import { benchPosters } from './passage-posters.ts';
import type { Projection } from './perspective.ts';
import { tubeBays } from './tubes.ts';
import { boards } from './wood.ts';

// An empty reflector precedes the lit tube. The front edge of the
// channel and the two cream conduits continue in front of the sockets.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_17.jpg
function ceiling(context: WallContext) {
    const { tile, sign, crop, overhang } = context;
    for (const { x, top, period, gap, radius } of tubeBays(context)) {
        const span = period / p;
        const start = gap / (2 * p);
        const end = span - start;
        const plate = (u: number, v: number, w: number, h: number, color: string, z: number) =>
            tile(rectangle(x + u * p, top + v * p, w * p, h * p), color, z, paintedWall);
        const shell = (points: Polygon, color: string, z: number) =>
            tile(points.map(([u, v]) => [x + u * p, top + v * p]), color, z, paintedWall);
        for (let y = top; y > crop.y; y -= period) {
            tile(rectangle(x, y - period, period, period), '#281f20', -.18, paintedWall);
        }
        plate(0, 0, span, 1.55, '#514438', .02);
        plate(0, .42, span, .28, '#211a1c', .08);
        plate(0, .76, span, .14, '#39302a', .09);
        overhang(rectangle(x, sign.y - 2.07 * p, period, .35 * p), '#584937', .13, { kind: 'soffit', reach: 1.16 * p });
        for (const v of [-3.04, -2.26]) {
            const pipe = (u: number, w: number, r: number, relief: number) =>
                barrel(r, relief, ['#31251d', '#66513c', '#806e56', '#aa906b', '#ab9876', '#dfc596'],
                    (a, b, color, z) => plate(u, v + a, w, b - a, color, z));
            pipe(0, span, .381, .18);
            for (const u of [start + 3.39, start + 4.13, start + 7.28, end - 3.37]) {
                plate(u - .025, v - .41, .29, .82, '#322822', .51);
                pipe(u, .193, .407, .6);
            }
        }
        plate(0, -1.18, span, .99, '#201a1c', .48);
        plate(0, -.26, span, .138, '#6f5d40', .58);
        plate(0, .13, span, .096, '#a78f72', .6);
        plate(start - 4.05, -1.21, end - start + 5.99, 1.04, '#2c2222', .71);
        shell([[start - 4.05, -.21], [end + 1.94, -.21], [end, .29], [start - 4.4, .29]], '#bfb39c', .85);
        for (const u of [start - 3.24, start - 2.23, start - 1.22]) {
            plate(u, -.21, .023, .49, '#736454', .94);
        }
        shell([[start, -.21], [end + .74, -.21], [end, .24], [start - .41, .24]], '#fff4d3', 1.08);
        plate(start - 4.47, .25, end - start + 4.52, .064, '#614e3c', 1.17);
        for (const u of [start, end]) plate(u - .11, -.26, .21, .54, '#746453', 1.32);
        tile(rectangle(x + gap / 2, top - radius, period - gap, 2 * radius), '#eef0f5', 1.46, 'plaster');
    }
}

// The three scrolls meet a straight bar at the top and bottom of
// each bay. Draw their profiles in the plane of the gate, then
// project both edges. The nearest bars are almost twice as wide.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_17.jpg
const bay = 6.46;
function gate({ tile, crop, sign }: WallContext, view: Projection, position: number) {
    const { middle, project } = view;
    if (crop.x + crop.width < position - p) return;
    const x = (position - middle) / p;
    // Captions and decorations can move the floor down. Keep
    // the head rail level with the first row of the inscription.
    const head = (project(0, 0, 0)[1] - sign.y) / p + .35;
    const tie = (head + 1.57) / 2;
    const ceiling = head + 4.85;
    const side = (shape: Polygon, color: string, depth: number, offset = 0) =>
        tile(shape.map(([z, h]) => project(x + offset, h, z)), color, depth, paintedWall);
    const post = (z: number) => {
        side(rectangle(z - .22, .12, .54, ceiling - .12), '#17151f', 2.4);
        side(rectangle(z - .22, 0, .56, .45), '#211d27', 2.48);
        for (const [h, top, paint] of [[0, .45, '#181722'], [.45, ceiling, '#26232f']] as const) {
            tile([project(x - .21, top, z - .22), project(x, top, z - .22),
                project(x, h, z - .22), project(x - .21, h, z - .22)], paint, 2.58, paintedWall);
        }
        side(rectangle(z - .19, .42, .045, ceiling - .42), '#514549', 2.62, -.17);
    };
    const fan = (z: number, h: number, rise: number) => {
        for (const [i, run] of [2.39, 3.55, 4.71].entries()) {
            const end = 2.76 + i * 2.11;
            const start = z + (rise > 0 ? 5.9 - run : run);
            const finish = z + (rise > 0 ? 4.71 : 1.19);
            const arc = curve(start, h, start, h + rise * end * .48,
                finish, h + rise * end * .62, finish, h + rise * end);
            side(tubeSection(arc, 0, 0, 'free', 1)(-.111, .111), '#1b1924', 2.29);
        }
    };
    for (const z of [0, bay]) {
        side(rectangle(z, .53, bay, 1.04), '#14121a', 2.12);
        side(rectangle(z, 1.56, bay, .075), '#443e42', 2.16);
        side(rectangle(z, tie, bay, .11), '#262530', 2.18);
        side(rectangle(z, head, bay, .23), '#211e28', 2.21);
        side(rectangle(z, ceiling - .37, bay, .37), '#1d181c', 2.22);
        for (const [step, low, high] of [[1.19, tie, ceiling], [4.71, 1.57, tie + .11], [5.53, 1.57, ceiling]]) {
            side(rectangle(z + step - .11, low, .22, high - low), '#1b1924', 2.23);
            side(rectangle(z + step - .11, low, .04, high - low), '#49434e', 2.25);
        }
        for (const step of [2.39, 3.55, 4.71]) {
            side(rectangle(z + step - .11, head, .22, ceiling - head), '#211f27', 2.23);
        }
        fan(z, 1.6, 1);
        fan(z, head, -1);
        post(z);
    }
    post(2 * bay);
}

// The black paint continues behind the grille. Most scratches
// cluster at the left end, where the tube catches their edges.
function backboard({ tile, overhang, stencil, crop }: WallContext, left: number, top: number) {
    const panel = rectangle(left, top, 35.2 * p, 10.73 * p);
    overhang(panel, '#2a2731', .106, { kind: 'ledge', reach: .18 * p });
    stencil(panel, '#756f78');
    const roll = random(778);
    for (let i = 0; i < 44; i++) {
        let u = .57 + 24 * roll() ** 2.8, v = .53 + 9.22 * roll() ** 1.5;
        for (let j = 0; j < 8; j++) {
            u += .14 * (roll() - .38);
            v += .17 * (roll() - .44);
            const r = .017 + .05 * roll();
            const amount = roll();
            if (left + (u + .1) * p < crop.x || left + (u - .1) * p > crop.x + crop.width
                || top + (v - .1) * p > crop.y + crop.height) continue;
            const color = amount < .12 ? '#937f71' : amount < .51 ? '#49424a' : '#2e2c32';
            tile([[u - r, v], [u - .51 * r, v - .61 * r], [u + r, v + .32 * r], [u + .21 * r, v + .35 * r]]
                .map(([a, b]): Point => [left + a * p, top + b * p]), color, .116, paintedWall);
        }
    }
}

function cabinet({ tile, overhang }: WallContext, left: number, top: number) {
    const box = (u: number, v: number, w: number, h: number) =>
        rectangle(left + u * p, top + v * p, w * p, h * p);
    overhang(box(0, 0, 7.14, 6.6), '#988d74', .17, { kind: 'ledge', reach: .29 * p });
    tile(box(.024, .2, 7.08, 6.32), '#aaa38c', .21, paintedWall);
    tile(box(0, .13, 7.14, .08), '#756b51', .27, paintedWall);
    tile(box(-.04, 0, 7.21, .102), '#b5ad98', .38, paintedWall);
    for (const u of [.12, 3.55, 6.98]) {
        for (const v of [.17, 6.52]) {
            tile(disc(left + u * p, top + v * p, .055 * p), '#675d47', .45, paintedWall);
            tile(disc(left + u * p, top + (v - .02) * p, .034 * p), '#b9aa87', .46, paintedWall);
        }
    }
}

function tileMarks({ sign, stencil }: WallContext, center: number, foot: number) {
    const roll = random(2517);
    const mark = (u: number, v: number, w: number, h: number, color: string) =>
        stencil(flake(roll, center + u * p, sign.y + v * p, w * p, h * p), color);
    for (const u of [-6.62, 3.78, 5.91, 7.48, 15.81]) {
        for (let i = 0; i < 4; i++) mark(u + .77 * (roll() - .5), -1.66 + .53 * roll(), .09, .28 + .65 * roll(), '#bfbab3');
    }
    for (const u of [-12.66, -10.98, -6.42, 6.32, 15.14, 18.4]) {
        for (let i = 0; i < 12; i++) mark(u + .77 * (roll() - .5), -1.76 + 1.39 * roll(), .096, .05, '#a18c74');
    }
    for (const [u, v] of [[-12.14, .32], [-10.68, 1.9], [-7.73, .45], [-8.02, 1.99], [-10.42, -1.03], [20.7, .89]]) {
        mark(u, v, .18, .21, '#665347');
        mark(u, v, .14, .14, '#201416');
    }
    // Discoloration follows the edge of the empty poster above
    // the cabinet and a square repair under the gate.
    stencil(rectangle(center + 17.49 * p, sign.y - 1.72 * p, 6.03 * p, 3.76 * p), '#9e999b');
    for (let i = 0; i < 93; i++) mark(17.52 + 6.14 * roll(), -1.74 + 3.56 * roll() ** 2,
        .074 + roll() * .39, .161 + roll() * .67, '#d0c9bd');
    stencil(flake(roll, center - 5.71 * p, foot + 1.78 * p, .72 * p, 1.83 * p), '#c6bdaa');
    for (let i = 0; i < 11; i++) stencil(flake(roll, center + (-5.73 + (roll() - .5) * .49) * p,
        foot + (.85 + 1.69 * roll()) * p, .15 * p, .26 * p), '#deded7');
}

// A square drain sits just outside the left foot. Its grid and
// the worn strip below the seat recede with the paving.
function drain({ tile, stencil, crop }: WallContext, { project }: Projection) {
    if (crop.y + crop.height < project(0, 0, 0)[1]) return;
    const floor = (u: number, z: number, w: number, d: number) =>
        rectangle(u, z, w, d).map(([x, depth]) => project(x, 0, depth));
    const roll = random(829);
    stencil(floor(-3.51, 0, 35.32, 1.32), '#897d77');
    for (const side of [1.13, 21.5, 29.1]) {
        for (let i = 0; i < 33; i++) {
            const shape = flake(roll, side + 7.14 * (roll() - .5), .35 + 4.84 * roll(), .53 + 2.34 * roll(), .84 + roll());
            stencil(shape.map(([x, z]) => project(x, 0, Math.max(z, 0))), '#b4a79a');
        }
    }
    tile(floor(-2.11, 3.46, 1.58, 2.39), '#928772', .69, paintedWall);
    tile(floor(-2.03, 3.56, 1.42, 2.17), '#2d241e', .73, paintedWall);
    for (let i = 1; i < 9; i++) {
        tile(floor(-2.06 + i * .161, 3.54, .085, 2.21), '#857867', .77, paintedWall);
        tile(floor(-2.06 + i * .161, 3.54, .022, 2.21), '#b6aa97', .79, paintedWall);
    }
    for (let i = 1; i < 12; i++) tile(floor(-2.03, 3.51 + i * .183, 1.42, .11), '#9e947e', .81, paintedWall);
}

export function adamsLanding(subject: WallSubject) {
    const { sign } = subject;
    const foot = lastCourse(subject);
    const center = sign.x + sign.width / 2;
    const start = center - 3.84 * p;
    const post = Math.max(center + 23.92 * p, subject.bounds.x + subject.bounds.width + p);
    return {
        flush: true, foot,
        draw(context: WallContext) {
            ceiling(context);
            tileMarks(context, center, foot);
            benchPosters(context, center, foot + .67 * p);
            backboard(context, start, foot + .63 * p);
            cabinet(context, center - 11.98 * p, foot + 2.51 * p);
        },
        platform(_floor: number, projection: Projection) {
            const bench = closeBench(projection, 11.43, boards.mahogany, 'fullBack');
            return {
                left: Math.min(bench.x - p, center - 13 * p),
                right: projection.project((post - projection.middle) / p, 0, bay)[0] + 3 * p,
                bottom: Math.max(bench.bottom + p, projection.project(0, 0, bay)[1] + .45 * p),
                draw(context: WallContext) {
                    drain(context, projection);
                    bench.draw(context);
                    gate(context, projection, post);
                },
            };
        },
    };
}
