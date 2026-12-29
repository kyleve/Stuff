import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import { captionInk } from '../caption.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';
import type { Recess } from './trackside.ts';
import { missingTiles } from './missing-tiles.ts';

// On the upper level, a break crosses the running bond, the band
// and the white squares. Extend past the original six squares
// only when a longer caption needs the space.
// https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_007.jpg
// https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_009.jpg
export const upperLoss = {
    wall(context: WallContext) {
        const { sign } = context;
        const start = sign.x + Math.max(6 * pitch, sign.width);
        const point = (u: number, v: number): Point => [start + u * pitch, sign.y + v * pitch];
        missingTiles(context, point, [
            [-10.2, 4, 5.81], [-9.5, 3.65, 6.8], [-8.8, 2.34, 6.8],
            [-8.8, 2.34, 4.8], [-8.1, 2.09, 4.71], [-7.4, 2, 4.68],
            [-7.4, 2, 6.06], [-6.7, 2, 6.04], [-6.7, 2, 6.71],
            [-6, 2, 7], [-5, 2, 7], [-4.5, 2, 7], [-3.5, 2.43, 7],
            [-2.5, 3, 7], [-1.5, 3, 7], [-1, 3, 7], [0, 3, 7],
            [1, 3, 7], [2, 3, 7], [3, 3.55, 6.99], [4, 4.01, 6.35],
            [5, 4.71, 5.62], [5.29, 5.04, 5.35],
        ], {
            runningAbove: -6, backing: '#59483f', shades: ['#837269', '#7f6e63', '#7b6c62', '#706059'],
        });
    },
    inside(context: WallContext, { back, top, right }: Recess) {
        // The notice stays beside the same opening when a longer
        // name would move the patch over the following bay.
        const label = (x: number, y: number, w: number, h: number, color: string) =>
            context.tile(rectangle(right + x * pitch, top + y * pitch, w * pitch, h * pitch), color, .02, 'plaster');
        label(1.6, 1.28, 1.79, 1.53, '#cbb296');
        label(1.7, 1.36, 1.57, 1.35, '#82513b');
        label(1.73, 1.39, 1.51, 1.29, '#d9c4a8');
        label(1.91, 1.46, 1.15, .114, '#802516');
        for (const [y, w] of [[1.72, .84], [1.97, 1.23], [2.19, .46], [2.44, .69]]) {
            label(2.48 - w / 2, y, w, .036, '#5a4d3c');
        }
        missingTiles(context, back, [
            [1, 2.14, 5], [2, 1.89, 5], [3, 2, 5], [4, 2, 5], [5, 2, 5], [6, 2, 5], [7, 2.76, 4.96],
        ], { backing: '#766153', shades: ['#908075'], level: -.8 });
    },
};

// A 2018 view on the lower level shows a much larger loss. The
// ridges through the center run across several former tile joints.
// https://commons.wikimedia.org/wiki/File:West_4th_St_td_(2018-03-22)_03.jpg
export const lowerLoss = {
    wall(context: WallContext) {
        const { sign, tile } = context;
        const point = (u: number, v: number): Point => [sign.x + u * pitch, sign.y + v * pitch];
        missingTiles(context, point, [
            [.74, -.83, -.11], [1, -1.24, .51], [2, -2.93, 1.67], [3, -4, 2],
            [3, -5, 2], [4, -6.55, 2], [5, -8, 2], [6, -9.09, 1.97], [7, -10, 1.93],
            [8, -11, 1.94], [9, -12.18, 1.9], [9.6, -12.39, 1.91], [10.15, -12.48, 1.92],
            [11, -12.09, 1.88], [12, -10.45, -1.1],
        ], {
            backing: '#402921', shades: ['#8f7664', '#876651', '#81654d', '#6a4f3d', '#5c4030'],
        });
        const patch = [
            [-6.8, 4.99], [-4.57, 4.93], [-3.01, 4.05], [-2.83, 3.74],
            [-2.96, 4.47], [-1.16, 5.53], [-1.83, 7.72], [-3.55, 8.26],
            [-6.5, 8.12], [-7.32, 9], [-9.84, 8.84], [-10.59, 7.65],
            [-8, 6.83], [-7.66, 5.75],
        ];
        const roll = random(219);
        const scars = patch.flatMap(([x, y], i) => {
            const [end, base] = patch[(i + 1) % patch.length];
            return Array.from({ length: 10 }, (_, j) =>
                point(x + (end - x) * j / 10 + .35 * (roll() - .5), y + (base - y) * j / 10 + .51 * (roll() - .5)));
        });
        tile(scars, '#5e4633', -.91, 'cement');
        for (let i = 0; i < 42; i++) {
            const t = i / 42;
            const y = 4.93 + 3.72 * t;
            const left = -6.26 - 2.77 * t - 1.26 * roll() + (i % 2 ? roll() * 5.1 : 0);
            const right = left + roll() * 2.6 + .35;
            const end = y + .32 * (1 - 2 * roll());
            const color = left < -5.5 ? (roll() < .5 ? '#987d61' : '#7c5f4b') : '#554030';
            tile([point(left, y), point(right, end), point(right - .24, end + .22 * roll()),
                point(left + .56, y + .14), point(left - .37, y + .18)], color, -.85, 'cement');
        }
    },
    inside: cabinet,
};

function cabinet({ tile, overhang }: WallContext, { back }: Recess) {
    const [x, y] = back(5.77, 1.32);
    const line = (u: number, v: number) => [x + u * pitch, y + v * pitch] satisfies Point;
    const rect = (u: number, v: number, w: number, h: number, color: string, level = .62) =>
        tile(rectangle(x + u * pitch, y + v * pitch, w * pitch, h * pitch), color, level, 'plaster');
    // A round post with a heavy locking ring reaches the box from below.
    const tube = (width: number, top: number, height: number) => {
        for (const [offset, color] of [
            [1, '#171517'], [.9, '#342b26'], [.8, '#4c413a'], [.69, '#665951'],
            [.56, '#7d6d61'], [.42, '#8d7e70'], [.3, '#998b79'],
        ] as const) {
            const w = offset * width;
            rect(-w / 2 - (width - w) * .21, top, w, height, color);
        }
    };
    overhang(rectangle(x - .96 * pitch, y + .45 * pitch, 2.23 * pitch, 6.56 * pitch),
        '#141217', .51, { kind: 'upright', side: 'right', reach: 2.12 * pitch });
    // The plinth continues below the painted skirt. The two gussets
    // spread out to the ends of a square plate just above the rails.
    tile([line(1.44, 14.49), line(2.32, 13.07), line(2.32, 18.36), line(1.44, 18.36)], '#20191a', .52, 'plaster');
    rect(-1.94, 14.48, 3.42, 3.88, '#392e2c');
    tile([line(-1.92, 14.48), line(-1.04, 13.07), line(2.32, 13.07), line(1.46, 14.48)], '#231d1c', .72, 'plaster');
    rect(-1.74, 14.31, 3.08, .22, '#140f11');
    rect(-1.74, 14.31, 3.08, .056, '#624c3a');
    tube(1.82, 11.38, 2.87);
    for (const d of [-1, 1]) {
        tile([line(d * .52, 11.45), line(d * .88, 11.58), line(d * .91, 13.1),
            line(d * 1.37, 14.22), line(d * .48, 14.22)], d < 0 ? '#57493c' : '#211b1b', .81, 'plaster');
    }
    tile([line(-.08, 11.5), line(.19, 11.5), line(.12, 14.27), line(-.25, 14.27)], '#21191a', .84, 'plaster');
    tube(1.11, 6.3, 5.23);
    tube(1.41, 8.48, .51);
    tube(1.46, 7.27, .61);
    rect(-.74, 7.31, 1.27, .47, '#a79986', .84);
    rect(-.67, 7.77, 1.09, .074, '#443228');
    rect(-.95, .51, 2.46, 6.14, '#171315');
    tube(1.19, -.37, .53);
    tube(.72, -.55, .23);
    rect(.39, -.68, .16, .76, '#201b19');
    rect(-.95, .12, 2.1, 6.89, '#0d0c10');
    rect(-.79, -.12, 1.65, 7.21, '#272222');
    rect(-.89, 0, 1.27, 6.64, '#85796d', .89);
    rect(-.92, .18, .13, 6.23, '#b9ad9d', .92);
    rect(-.76, .13, 1.03, 6.24, '#bfb6a9', .95);
    rect(-.85, 6.69, 1.4, .44, '#9a8e82');
    rect(-.72, .48, .55, 2.88, '#eae8df', 1);
    tile([line(-.86, .11), line(.63, 1.23), line(.63, 1.37), line(-.86, .21)], '#241a17', 1.24, 'plaster');
    tile([line(-.28, 5.1), line(.42, 5.03), line(.42, 5.16)], '#4b4237', 1.18, 'plaster');
    rect(-.49, 6.05, .59, .12, '#756753');
    Array.from('XC218').forEach((ch, i) => {
        for (const path of captionInk(ch, { style: 'ind', tablet: 'indCrosstownCaption' })) {
            tile(path.map(([u, v]) => [x + (.42 * u - .65) * pitch, y + (.76 + (.47 * i) + .42 * v) * pitch]),
                '#241f26', 1.02, 'plaster');
        }
    });
    const lock = (u: number, v: number, r: number, color: string) =>
        tile(disc(x + u * pitch, y + v * pitch, r * pitch), color, 1.14, 'plaster');
    rect(-1.04, 3.32, .96, .17, '#302621');
    lock(-1.07, 3.38, .225, '#221d20');
    lock(-1.06, 3.35, .16, '#8c8177');
    lock(-1.04, 3.35, .091, '#292427');
    tile([line(-1.11, 3.51), line(-1.03, 3.51), line(-1.08, 3.93), line(-1.29, 4.28),
        line(-1.37, 4.24), line(-1.15, 3.85)], '#221c1c', 1, 'plaster');
    tile([line(-1.22, 4.02), line(-1.08, 4.09), line(-1.34, 4.53), line(-1.61, 4.38),
        line(-1.56, 4.27), line(-1.41, 4.3)], '#261f21', 1.05, 'plaster');
    lock(-.14, 8.76, .087, '#241c1b');
    for (const u of [-.68, .68]) {
        for (const v of [11.84, 13.54]) {
            lock(u, v, .22, '#1f1817');
            lock(u - .03, v - .03, .136, '#7e6754');
        }
    }
}
