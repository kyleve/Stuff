import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import type { TrackFitting } from './trackside.ts';
import { indSquare as p, paintedWall, type WallContext, type WallSubject } from './geometry.ts';
import { missingTiles } from './missing-tiles.ts';
import { barrel } from './passage-pipes.ts';

const patchStart = -42;

// The top of the old inscription survives just below the bare
// mortar. New porcelain stops around a tongue of the old wall.
// https://commons.wikimedia.org/wiki/File:Jay_money_train_door_jeh.JPG
function bareWall(context: WallContext, end: number, startRow: (column: number) => number) {
    const { sign, crop, stencil } = context;
    const point = (u: number, v: number): Point => [sign.x + u * p, sign.y + v * p];
    missingTiles(context, point, [
        [-8.93, -.94, 2.94], [-8.81, -1.32, 3.4], [-8, -1.7, 4.06],
        [-7.03, -1.96, 4.15], [-7.01, -1.96, 5.04], [-5, -1.74, 4.96],
        [-4, -1.99, 4.94], [-3, -1.86, 5.12], [-2, -1.98, 5.06],
        [-1.08, -1.86, 5.03], [-.79, -1.16, 2.56], [-.31, -.19, 1.55],
    ], { backing: '#847768', shades: ['#b8b0a5', '#c1b9a9', '#c3bcaf'] });
    for (const [u, v] of [[-1.2, -8.66], [3.34, -1.03]]) {
        stencil([point(u, v), point(u + .73, v - .14), point(u + .16, v + .25), point(u + .19, v + .96)], '#fa8449');
    }
    const first = Math.max(patchStart, Math.floor((crop.x - sign.x) / p));
    for (let c = first; c < end && sign.x + c * p < crop.x + crop.width; c++) {
        const roll = random(815 + c);
        const x = sign.x + c * p;
        const y = sign.y + startRow(c) * p;
        for (let j = 0; j < 6; j++) {
            const edge = Array.from({ length: 10 }, (_, i): Point =>
                [x + i / 9 * p, y - (.137 * j + .19 * roll()) * p]);
            stencil([...edge, [x + p, y], [x, y]], '#dedbd2');
        }
    }
}

const tornEdge = 11.63;
const castingEnd = 52.1;

export function jayDoor(origin: number, bottom: number, sign: WallSubject['sign']): TrackFitting {
    const last = Math.round((bottom - sign.y) / p);
    const end = Math.round((origin - sign.x) / p) + 15;
    const startRow = (column: number) => last - (column >= 0 && column < 3 ? 9 : 11);
    const stock = { color: '#e5e4dc', surface: { surface: 'satin', grout: [190, 182, 184] } } as const;
    return {
        blocks: (x, width) => x < origin + castingEnd * p && x + width > origin + tornEdge * p,
        replacement(column, row) {
            if (column >= patchStart && column < end && row >= startRow(column) && row < last) return stock;
        },
        draw(context, floor) {
            bareWall(context, end, startRow);
            jambs(context, origin, bottom, floor);
        },
    };
}

// The hood and the two jambs reflect the opposite platform. The
// shallow ribs of the roll-up shutter turn into shadow at the sill.
function shutter({ tile, overhang }: WallContext, x: number, top: number, sill: number) {
    const width = 18.89 * p;
    const hood = top - 3.57 * p;
    overhang(rectangle(x - .24 * p, hood, width + 4.39 * p, sill - hood), '#191619',
        -.71, { kind: 'upright', side: 'right', reach: .38 * p });
    tile(rectangle(x + .12 * p, hood + .28 * p, width + 1.71 * p, 3.07 * p), '#9c9588', -.17, 'steel');
    for (const [at, span, paint] of [[-.29, .29, '#5e5852'], [18.88, .28, '#222026'], [19.16, .38, '#b2a799'],
        [19.54, 1.17, '#534e44'], [20.71, .81, '#766d5d'], [21.52, .19, '#b6b4ae']] as const) {
        tile(rectangle(x + at * p, top, span * p, sill - top), paint, .18, 'steel');
    }
    const rows = Math.max(1, Math.round((sill - top) / (.64 * p)));
    const step = (sill - top) / rows;
    for (let j = 0; j < rows; j++) {
        const y = top + j * step;
        tile(rectangle(x, y, width, step), '#4b4338', -.18, paintedWall);
        for (const [start, end, paint, z] of [
            [.064, .201, '#777266', -.11], [.201, .573, '#989086', -.068], [.573, .857, '#8b847a', -.093],
            [.857, .93, '#6f695f', -.122],
        ] as const) tile(rectangle(x, y + start * step, width, (end - start) * step), paint, z, 'steel');
    }
}

// Two torn edges expose rough concrete. On the right the loading
// sill projects past the far jamb, almost to the cast iron riser.
function jambs(context: WallContext, origin: number, bottom: number, floor: number) {
    const { sign, tile, overhang } = context;
    const point = (u: number, v: number): Point => [origin + u * p, sign.y + v * p];
    const last = (bottom - sign.y) / p;
    const mortar = { backing: '#524737', shades: ['#a19787', '#a99d8d', '#807460'] as [string, string, string] };
    missingTiles(context, point, [
        [-6.8, 13.54, 16.66], [-6, 12.61, 17.29], [-5, 12, 17.38], [-4, tornEdge, 17.41],
        [-3, 11.69, 17.26], [-2, 12, 17.14], [-1, 12.69, 17.38], [0, 13.07, 17.31],
        [1, 13.17, 17.46], [2, 13.64, 17.42], [3, 13.92, 17.5],
    ], mortar);
    missingTiles(context, point, [
        [-6.81, 40.05, 41.32], [-6, 39.27, 43.1], [-5, 38.73, 43.58], [-4, 38.77, 44.84],
        [-3, 38.49, 44.98], [-2, 38.7, 45.43], [-1, 38.49, 45.95], [0, 38.51, 46.14],
        [1, 38.68, 46.17], [2, 38.57, 46.33], [3, 38.5, 46.08],
    ], mortar);
    for (let row = 3; row < last; row++) {
        for (const [x, w, color] of [[14, 3.41, '#a99c86'], [38.45, 7.8, '#76644e']] as const) {
            tile(rectangle(...point(x, row), w * p, p), color, -.94, 'cement');
        }
    }
    const sill = bottom - 1.27 * p;
    shutter(context, origin + 17.31 * p, sign.y - 4.83 * p, sill);
    tile(rectangle(...point(16.99, -11.61), .32 * p, 11 * p), '#4f4844', .39, 'steel');
    tile(rectangle(...point(17.26, -11.61), .12 * p, 11 * p), '#cac7bf', .42, 'steel');
    tile(rectangle(...point(17.13, -6.83), .38 * p, .48 * p), '#ba4325', .45, 'plaster');
    tile(rectangle(...point(46, -.23), (castingEnd - 46) * p, floor - sign.y + .23 * p), '#201b19', .11, 'plaster');
    barrel(1.37, .27, ['#1b1615', '#251f21', '#373030', '#2f2827', '#181419'],
        (a, b, color, z) => tile(rectangle(...point(49.18 + a, -2.11), (b - a) * p, floor - sign.y + 2.11 * p), color, z, paintedWall));
    for (let row = 2; row < last; row += 4.03) {
        tile(rectangle(...point(47.54, row), 3.32 * p, .52 * p), '#342e2b', .72, 'plaster');
    }
    const left = origin + 15.82 * p, right = origin + 50.88 * p;
    overhang(rectangle(left, sill, right - left, 2.94 * p), '#29221f', .72, { kind: 'ledge', reach: 2.72 * p });
    tile(rectangle(left, sill, right - left, .97 * p), '#50473f', 1.02, 'plaster');
    tile(rectangle(left, sill + 1.02 * p, right - left, 1.69 * p), '#39312c', 1.25, 'plaster');
}
