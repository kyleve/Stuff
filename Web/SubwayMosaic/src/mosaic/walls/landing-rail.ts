import { random, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, type WallContext } from './geometry.ts';
import type { Projection } from './perspective.ts';

// The center rail stands out from the tiled wall. Project its floor
// marks, feet and two bars at the same depth so that the paint stays
// under the first post when the lettering above the stairs changes.
// https://www.nycsubway.org/perl/show?130080
const depth = 17.4;
const black = ['#19171c', '#26242a', '#3a383c', '#5b5a5e'];
const yellow = ['#6c5018', '#c79815', '#d3a929', '#f2da74'];

interface Flight {
    first: number;
    run: number;
    slope: number;
    steps: number;
}

export function landingRail(view: Projection, { first, run, slope, steps }: Flight) {
    const { project } = view;
    const origin = first - 2.05;
    // Include the bases on the landing and the first tread.
    const [right, bottom] = project(first + 2.4 * run, -run * slope - .52, depth);
    const at = (x: number, h: number) => project(origin + x, h, depth);
    const unit = at(1, 0)[0] - at(0, 0)[0];
    const top = (x: number) => 9.74 - x * slope;
    const length = first - origin + steps * run;
    // The first two posts stand close together on either side of
    // the lip. The remaining uprights are roughly five treads apart.
    const posts = [0];
    for (let i = 0; i < steps; i += 5) posts.push(first - origin + (i + .33) * run);
    posts.push(length);
    const finial = at(0, top(0));
    return {
        right, bottom,
        draw({ crop, tile }: WallContext) {
            if (finial[1] - unit > crop.y + crop.height) return;
            const roll = random(130080);
            const metal = (shape: Polygon, color: string, level: number) => tile(shape, color, level, 'plaster');
            const mark = (x: number, z: number, radius: number, color: string) => {
                const chalk = disc(0, 0, 10).map(([u, v]): Point => {
                    const r = radius * (.095 + .009 * roll());
                    return project(Math.min(first - .32, x + r * u), 0, Math.max(.02, z + r * v));
                });
                metal(chalk, color, .9);
            };
            mark(first - 1.46, .31, 1.82, '#d6a940');
            if (finial[0] - 2.5 * unit > crop.x + crop.width) return;
            mark(origin, depth, 2.23, '#c2a246');
            const foot = (x: number, h: number, radius: number, color: string) => {
                metal(disc(0, 0, 1).map(([u, v]) =>
                    project(origin + x + u * radius, h, depth + v * radius)), color, 1.02);
            };
            foot(0, 0, .68, '#af8732');
            foot(0, 0, .48, '#926522');

            function pipe(a: Point, b: Point, r: number, colors = black) {
                const dx = b[0] - a[0], dy = b[1] - a[1];
                const span = Math.hypot(dx, dy) / unit, k = r / span;
                const point = (t: number, u: number): Point =>
                    [a[0] + t * dx + k * u * dy, a[1] + t * dy - k * u * dx];
                const band = (u: number, v: number, tint: number, level: number) =>
                    metal([point(0, u), point(1, u), point(1, v), point(0, v)], colors[tint], level);
                band(-1, 1, 0, 1.22);
                band(-.61, .92, 1, 1.31);
                band(.12, .78, 2, 1.42);
                band(.24, .46, 3, 1.57);
                for (let i = 0; i < span * 2; i++) {
                    const t = .05 + roll() * .9, u = .92 - 1.84 * roll();
                    metal(disc(...point(t, u), (.014 + .036 * roll()) * unit),
                        roll() < .56 ? '#232022' : '#847763', 1.64);
                }
            }
            for (const x of posts) {
                const n = Math.min(steps, Math.max(0, Math.ceil((origin + x - first) / run)));
                const base = -n * run * slope;
                foot(x, base, .35, '#433729');
                pipe(at(x, base), at(x, top(x)), .188);
                pipe(at(x, base + .24), at(x, base + .69), .227);
                pipe(at(x, base + .61), at(x, base + .72), .245);
            }
            const bar = (x: number, h: number) => at(x, top(x) - h);
            for (const h of [4.78, 0]) {
                pipe(bar(0, h), bar(length, h), .126);
                if (h === 0) {
                    for (const [u, v] of [[.13, .33], [.43, 1.07], [1.19, 1.31], [1.59, 2.46], [2.64, 3.13], [3.28, 3.5]]) {
                        pipe(bar(u, h), bar(v, h), .13, yellow);
                    }
                }
                for (const x of posts) {
                    const [a, b] = bar(x, h);
                    const colors = h === 0 && x > 0 ? yellow : black;
                    const base = h > 0 ? .42 : .29;
                    pipe([a, b + base * unit], [a, b - .08 * unit], .24, colors);
                    metal(disc(a, b, unit * .241), colors[0], 1.72);
                    metal(disc(a, b - .04 * unit, unit * .21), colors[1], 1.82);
                    metal(disc(a - .05 * unit, b - .1 * unit, unit * .081), colors[3], 1.93);
                }
            }
        },
    };
}
