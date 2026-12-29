import { curve, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, indSquare as p, paintedWall, type WallContext } from './geometry.ts';
import { barrel } from './passage-pipes.ts';

// Two gray covers hang from the conduits in the 2005 photograph.
// The longer one is cinched in four places. Give the ridges and
// folds a common edge so they narrow at the ties.
// https://www.nycsubway.org/perl/show?41032
function cover({ tile, overhang, sign, stencil }: WallContext, long: boolean) {
    const side = long ? 2.33 : 6.39;
    const height = long ? 5.21 : 3.15;
    const width = long ? 2.96 : 2.46;
    const folds = Array.from({ length: 35 }, (_, i) => i / 34);
    const roll = random(long ? 41032 : 615);
    const face = (u: number, v: number): Point => {
        const pinch = -.076 * Math.cos(10 * Math.PI * (v + .017 * u)) - .16 * (2 * v - 1) ** 10;
        const x = side + width * u + (2 * u - 1) * pinch + .048 * Math.sin(54 * v + u) + .056 * Math.sin(117 * v - 3.1 * u);
        const y = -5.91 + height * v + .16 * (u - .5) * Math.sin(v * 17 - 1.2) + .068 * Math.cos(3.6 * u + 8 * v);
        return [sign.x + x * p, sign.y + y * p];
    };
    const field = long ? ['#a79fa1', '#bfb8b8', '#ccc7c7', '#c1babc', '#b5afb1', '#989090']
        : ['#706863', '#847977', '#8e8281', '#8e8580', '#837876', '#6e6464'];
    const rim = (u: number) => folds.map(v => face(u, v));
    const outline = [...rim(0), ...rim(1).reverse()];
    overhang(outline, '#352f30', 1.31, { kind: 'ledge', reach: .71 * p, light: 'diffuse' });
    let edge = rim(0);
    for (const [i, paint] of field.entries()) {
        const u = (i + 1) / field.length;
        const next = folds.map(v => face(u + (roll() - .5) * .12 * Math.sin(Math.PI * u), v));
        tile([...edge, ...next.toReversed()], paint, 1.35 + .32 * Math.sin(Math.PI * u), paintedWall);
        edge = next;
    }
    // Short paired folds catch the lamp along one edge. Longer
    // creases continue diagonally under the white ties.
    for (let i = 0; i < 67; i++) {
        const u = roll(), v = .088 + .814 * roll();
        const side = roll() < .5 ? .025 : .975;
        const f = v + .16 * (.46 - roll());
        const edge = curve(u, v, .61 * u + .39 * side, v - .035, side, f, side, f + .011);
        const crease = (d: number) => edge.map(([x, y], j) => face(x, y + d * Math.sin(j / 16 * Math.PI)));
        const mid = crease(0);
        stencil([...mid, ...crease(.019 + .014 * roll()).reverse()], '#c2c1c4');
        tile([...mid, ...crease(-.014 * roll()).reverse()], long ? '#cdc7c6' : '#948988', 1.69, paintedWall);
    }
    if (!long) return;
    for (const [v, end] of [[.17, .19], [.462, .448], [.619, .642], [.79, .805], [.776, .181]]) {
        const strap = (top: number, bottom: number) =>
            [face(0, v + top), face(1, end + top), face(1, end + bottom), face(0, v + bottom)];
        tile(strap(-.004, .026), '#6a6162', 1.84, paintedWall);
        tile(strap(0, .018), '#e1d9d5', 1.91, paintedWall);
    }
}

// The text on the small card is too faded to read. Indicate the
// linework and orange route bullet. Only the F is legible.
function notice({ sign, tile, overhang, stencil }: WallContext, foot: number) {
    const x = sign.x + 2.49 * p;
    const y = foot + .12 * p;
    const box = (u: number, v: number, w: number, h: number) =>
        rectangle(x + u * p, y + v * p, w * p, h * p);
    const roll = random(319);
    overhang(box(-.038, -.033, 2.77, 3.4), '#2e231b', .1, { kind: 'ledge', reach: .18 * p });
    tile(box(.052, .042, 2.58, 3.218), '#d0c6b2', .14, 'plaster');
    tile(box(.327, .083, 1.99, 2.97), '#dfdad1', .17, 'plaster');
    for (const [u, v, w, count] of [[.69, .28, 1.17, 3], [.63, .798, .82, 4], [1.19, 1.93, 1.12, 4], [1, 2.52, 1.21, 7]]) {
        for (let i = 0; i < count; i++) stencil(box(u, v + .084 * i, w * (.68 + .32 * roll()), .06), '#72635f');
    }
    for (let j = 0; j < 5; j++) {
        tile(box(.72, 1.23 + j * .285, .21, .191), '#897e71', .19, 'plaster');
        tile(box(.76, 1.25 + j * .285, .13, .124), '#d5c7b0', .21, 'plaster');
    }
    const bullet = disc(0, 0, 10).map(([u, v]): Point => [x + (1.91 + .041 * u) * p, y + (1.376 + .041 * v) * p]);
    tile(bullet, '#e9580b', .22, paintedWall);
    for (const [u, v, w, h] of [[1.8, 1.127, .109, .49], [1.8, 1.127, .306, .092], [1.8, 1.317, .262, .096]]) {
        tile(box(u, v, w, h), '#fff8ea', .24, paintedWall);
    }
    for (const u of [.179, 2.489]) {
        for (const v of [.221, 1.627, 3.098]) {
            tile(disc(x + u * p, y + v * p, .128 * p), '#645442', .27, 'bronze');
            tile(disc(x + u * p, y + v * p, .071 * p), '#292120', .3, 'plaster');
        }
    }
}

export function jaySelector(context: WallContext) {
    const { sign, tile, overhang, stencil, bounds } = context;
    const at = (u: number, v: number): Point => [sign.x + u * p, sign.y + v * p];
    const box = (u: number, v: number, w: number, h: number) => rectangle(...at(u, v), w * p, h * p);
    const foot = bounds.y + bounds.height;
    const roll = random(351);
    for (const col of [-3.8, -1.03, 1.52, 3.03, 4.72, 9.79, 11.79, 13.89]) {
        for (let j = 0; j < 9; j++) {
            const u = col + 1.48 * (roll() - .5), v = -10.78 + 8.52 * roll();
            stencil([at(u, v), at(u + .219 * roll(), v), at(u - .08 * roll(), v + roll() * 13)], '#ccc6c1');
        }
    }
    for (const [u, v, w, h] of [[.039, -6.78, .884, .436], [1.43, -7.12, .56, 1.14],
        [3.04, -.76, 1.81, .64], [1.13, 1.25, .62, .2], [1.41, 3.4, .53, .16]]) {
        stencil(box(u, v, w, h), '#5d5346');
    }
    notice(context, foot);
    for (const u of [3.122, 3.32, 4.64]) {
        const end = (foot - sign.y) / p + (u > 4 ? .062 : .83);
        stencil([at(u, -.79), at(u + .13, -.79), at(u - .028, end), at(u - .105, end)], '#433628');
    }
    function rail(x: number, y: number, w: number, h: number, paint: string) {
        const upright = w < h;
        overhang(box(x, y, w, h), '#3b3838', .38, upright
            ? { kind: 'upright', reach: .33 * p } : { kind: 'ledge', reach: .39 * p });
        tile(box(x + .04, y + .026, w - .068, h - .104), paint, .52, 'steel');
    }
    for (const x of [-2.408, 9.08]) rail(x, -11.6, .773, 10.82, '#8d8982');
    for (const y of [-10.12, -6.04, -3.05, -1.23]) {
        rail(-2.38, y, 12.23, .54, y === -6.04 ? '#c7beb4' : '#98918b');
    }
    rail(1.45, -5.51, .592, 3.99, '#dad5d0');
    for (const x of [-2.03, 1.744, 9.49]) {
        for (const y of [-5.757, -3.29, -.97]) {
            if (x < 2 && y === -3.29) continue;
            tile(disc(...at(x, y), .153 * p), '#47403b', .63, 'bronze');
            tile(disc(...at(x, y - .034), .092 * p), '#bcb6a8', .74, 'steel');
        }
    }
    for (const u of [3.95, 7.62]) {
        barrel(.247, .87, ['#372e29', '#534e4c', '#8e8a8d', '#fffdf5', '#bcb7b3', '#676263', '#282225'],
            (a, b, color, z) => tile(box(u + a, -11.66, b - a, 6.21), color, z, paintedWall));
    }
    const flap = (shape: Polygon, paint = '#655c59') => tile(shape.map(([x, y]) => at(x, y)), paint, 1.12, 'plaster');
    flap([[4.89, -6.31], [5.93, -6.61], [7.48, -7.063], [8.87, -6.15], [7.01, -5.32]]);
    flap([[5.31, -1.461], [6.11, -3.47], [8.73, -3.14], [7.4, -1.43], [6.03, -1.69]]);
    flap([[4.98, -6.45], [7.31, -6.93], [8.46, -6.19], [6.93, -6.55]], '#948b8b');
    flap([[5.42, -6.37], [6.82, -6.61], [8.34, -6.34], [7.19, -6.72]], '#463c37');
    flap([[5.51, -1.59], [6.1, -2.64], [7.13, -3.23], [6.42, -1.54]], '#857779');
    flap([[6.02, -1.64], [6.53, -2.31], [7.24, -1.45], [6.58, -1.74]], '#483e3c');
    flap([[7.01, -2.18], [8.37, -2.83], [7.37, -1.67], [7.59, -2.11]], '#8e7e7c');
    cover(context, false);
    cover(context, true);
}
