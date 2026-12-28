import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, passagePitch as pitch, type WallContext, type WallSubject } from './geometry.ts';
import { landingRail } from './landing-rail.ts';
import { platformView, type Projection } from './perspective.ts';
import { stoneTop } from './stone.ts';

// Looking down from the mezzanine, the edge of the white tile and
// the wall rail drop two courses for every three squares to the right.
// The landing is thirteen courses below the bottom of the mosaic.
// https://www.nycsubway.org/perl/show?130080
// https://www.nycsubway.org/perl/show?161452
// The descent beyond the top few posts is an extrapolation.
const steps = 14, flight = 30;
const slope = 2 / 3, run = flight / steps, rise = run * slope;
const curb = 2.34, nosing = 2.83;
const barHeight = 5.42;

export function jamaicaLanding(subject: WallSubject) {
    const top = stoneTop(subject, pitch, 13, 8);
    const floor = top + curb * pitch;
    const view = platformView(subject, floor, pitch, { distance: 39, paving: '#766349' });
    const corner = subject.sign.width / (2 * pitch) + .42;
    const railY = top - barHeight * pitch;
    const rail = landingRail(view, { first: corner + nosing, run, slope, steps });
    return {
        right: rail.right, bottom: rail.bottom,
        draw(context: WallContext) {
            const end = context.crop.y + context.crop.height;
            const x = view.middle + corner * pitch;
            if (end >= top - .1 * pitch) {
                skirting(context, x, top);
                if (end >= floor) treads(context, view, corner + nosing);
            }
            if (end >= railY - .6 * pitch) handrail(context, x, railY);
            rail.draw(context);
        },
    };
}

// The first slanted tile meets the horizontal joint at the top of
// the curb. Cut that tile on the joint, then follow the flight with
// whole squares. The stair treads hide the foot of the stone.
function skirting({ crop, tile, white }: WallContext, x: number, y: number) {
    const slab = 6 * pitch;
    const finish = x + flight * pitch;
    for (let edge = x; edge > crop.x; edge -= slab) {
        tile(rectangle(edge - slab, y, slab, curb * pitch), '#988467', .55, 'curb');
    }
    for (let edge = finish; edge < crop.x + crop.width; edge += slab) {
        tile(rectangle(edge, y + flight * slope * pitch, slab, curb * pitch), '#756655', .55, 'curb');
    }
    const at = (u: number, v: number): Point => [x + u * pitch, y + (slope * u + v) * pitch];
    for (let i = 0; i < flight; i += 3) {
        tile([at(i, 0), at(i + 3, 0), at(i + 3, curb), at(i, curb)], '#8b795d', .58, 'curb');
    }
    // Black pitch remains in the joint where the incline starts.
    tile([at(.76, .1), at(1.04, .07), at(1.26, 1.12), at(1.84, 1.4),
        at(1.32, 1.64), at(.95, .93), at(.87, .49)], '#4d3e30', .59, 'plaster');
    const diagonal = Math.hypot(1, slope);
    const length = flight * diagonal;
    const strip = (u: number, h: number) => at((u + h * slope) / diagonal, -h * diagonal);
    const first = 1 / slope;
    tile([strip(0, 0), strip(first, 0), strip(first, 1)], white, .66);
    const count = Math.round(length - first);
    const step = (length - first) / count;
    for (let i = 0; i < count; i++) {
        const a = first + step * i, b = a + step;
        tile([strip(a, 0), strip(b, 0), strip(b, 1), strip(a, 1)], white, .66);
    }
}

// With the viewer above the stairs, the near edge of a tread can
// cover the step below it. Work from the bottom back to the landing.
function treads({ crop, tile }: WallContext, view: Projection, first: number) {
    const { project, middle, pitch, paving, distance } = view;
    const left = (crop.x - middle) / pitch, right = left + crop.width / pitch;
    const end = first + steps * run;
    // Stop just before the eye plane, using the same finite scale as the platform slabs.
    const depth = distance * (1 - 1 / 128);
    const slab = (a: number, b: number, height: number, color: string, level: number) => {
        tile([project(a, height, 0), project(b, height, 0), project(b, height, depth), project(a, height, depth)],
            color, level, 'paving');
    };
    // Keep whole pours of concrete at either end. Cutting them at
    // the crop edge changes their center and hence the stone finish.
    const pour = 24;
    for (let x = end; x < right; x += pour) slab(x, x + pour, -steps * rise, paving, .5);
    for (let n = steps; n > 0; n--) {
        const x = first + (n - 1) * run;
        if (x > right) continue;
        slab(x, x + run, -n * rise, '#796e62', .57);
        slab(x, x + .3, -n * rise, '#464039', .64);
        slab(x + run - .24, x + run, -n * rise, '#342f2a', .7);
        slab(x + run - .22, x + run - .16, -n * rise, '#a29a8c', .78);
    }
    for (let x = first; x > left; x -= pour) slab(x - pour, x, 0, paving, .77);
    // Scuffs on the landing grow toward the camera. Anchor them in
    // the floor plane and skip rows hidden below the current crop.
    for (let row = 0; row + 1 < distance && project(0, 0, row)[1] < crop.y + crop.height; row += 6) {
        for (let col = 0; first - col > left; col += 6) {
            const roll = random(10843 + 237 * col + 631 * row);
            for (let i = 0; i < 11; i++) {
                const x = first - col - .57 - roll() * 5.37, z = row + .27 + 5.65 * roll();
                if (z + .28 >= distance) continue;
                const size = .059 + .194 * roll();
                const shape = disc(0, 0, 1).map(([u, v]) => project(x + u * size * (.64 + roll() * .42),
                    0, z + v * size * (.84 + roll() * .58)));
                tile(shape, roll() < .28 ? '#574739' : '#695844', .78, 'plaster');
            }
        }
    }
    slab(first - .29, first, 0, '#453f38', .86);
}

// The return is level for two squares, then rounds the elbow
// just past the right edge of the panel. Follow its underside
// with the same silhouette used to cast the shadow.
function handrail({ tile, overhang }: WallContext, x: number, y: number) {
    const point = (u: number, v: number): Point => [x + u * pitch, y + v * pitch];
    const end = flight + .8;
    const bar = (u: number) => (u - .82) * slope;
    const socket = (u: number, v: number, radius: number) => {
        for (const [offset, size, color, level] of [
            [0, 1, '#373231', .4], [-.06, .9, '#aca18e', .61], [.06, .82, '#5b514b', .68],
            [-.025, .66, '#c1b7a7', .79], [.043, .56, '#37302c', .84],
        ] as const) {
            tile(disc(...point(u, v + offset), radius * size * pitch), color, level, 'plaster');
        }
    };
    socket(-1.78, 0, .39);
    for (const u of [5.06, 17.06, 28.55]) {
        const v = bar(u) + .91;
        socket(u, v, .29);
        tile([point(u - .14, v), point(u - .43, v - 1.22), point(u + .61, v - .54), point(u + .14, v + .04)],
            '#88785a', .91, 'plaster');
        tile([point(u - .11, v - .15), point(u - .34, v - 1.1), point(u + .37, v - .65)],
            '#bfae89', .99, 'plaster');
    }
    const path = (v: number): Polygon => [
        point(-1.78, v), point(.35, v), point(.61, .02 + v), point(.88, .09 + 1.04 * v),
        point(1.08, .18 + 1.13 * v), point(1.31, bar(1.31) + 1.2 * v), point(end, bar(end) + 1.2 * v),
    ];
    const band = (a: number, b: number) => [...path(a), ...path(b).reverse()];
    overhang(band(-.17, .17), '#403932', 1.08, { kind: 'rail', drop: .405 * pitch, penumbra: .355 * pitch });
    tile(band(-.155, .096), '#6b5c4e', 1.19, 'plaster');
    tile(band(-.15, -.01), '#928b85', 1.36, 'plaster');
    tile(band(-.11, -.076), '#d4d1ce', 1.45, 'plaster');
    tile(band(.068, .11), '#776753', 1.36, 'plaster');
    tile([point(-1.69, -.1), point(.39, -.1), point(.26, -.055), point(-1.17, -.026), point(-1.49, -.041)],
        '#fffcf3', 1.54, 'plaster');
    tile(disc(...point(end, bar(end)), .17 * pitch), '#635b51', 1.54, 'plaster');
}
