import { rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { rosette, scroll } from '../bleecker.ts';
import { disc, type WallTile } from './geometry.ts';

const green = '#52623b', light = '#788353', dark = '#26311f';

// The photograph from the Historic American Engineering Record gives
// the cuts. The restoration shows the color of the water and gilding.
// https://www.nycsubway.org/perl/show?7871
// https://bostonvalley.com/wp-content/uploads/2014/12/Subway-Columbus-Circle01.jpg
export function shipPlaque(tile: WallTile) {
    for (const [d, color, level] of [
        [0, dark, .62], [.13, green, 1.21], [.28, light, 1.55], [.42, green, 1.78],
        [.54, '#3f4f30', 1.16], [.68, green, .89], [1.43, dark, 1],
        [1.54, green, 1.64], [1.72, light, 1.93],
    ] as const) tile(rectangle(-4 + d, 0, 8 - 2 * d, 7.64 - d), color, level);
    scene((shape, color, level) => tile(shape.map(([x, y]) => [-1.98 + .2 * x, .34 + .2 * y]), color, level));

    // The rope has no upper run. A flower covers each turn and
    // separates the two strands at the foot of the frame.
    const flower: PlaceTile = (shape, color) => tile(shape, color === 'rim' ? green : light, color === 'rim' ? 1.97 : 2.22);
    for (const side of [-1, 1]) {
        const strand: WallTile = (shape, color, z) => tile(shape.map(([x, y]) => [x * side, y]), color, z);
        for (let k = 0; k < 32; k++) {
            const y = .35 + .195 * k;
            strand([[2.83, y], [3.03, y + .1], [3.03, y + .27], [2.83, y + .17]], '#65794d', 1.7);
        }
        for (let k = 0; k < 15; k++) {
            const x = k * .194;
            strand([[x, 6.42], [x + .15, 6.42], [x + .28, 6.63], [x + .11, 6.63]], '#65794d', 1.7);
        }
        for (const y of [.96, 3.6, 6.51]) rosette(flower, 2.94 * side, y, .56, 6);
    }
    rosette(flower, 0, 6.51, .54, 6);
    garland(tile);
}

// The two main sails billow to the right. The rigging and the
// smaller rear mast remain visible between them and the rail.
function scene(tile: WallTile) {
    const ivory = '#f5df9e', umber = '#684220', gold = '#bf8741';
    tile(rectangle(0, 0, 20, 27), '#272d45', 1.27);
    tile(rectangle(0, 18, 20, 9), '#547d58', 1.4);
    for (let i = 0; i < 4; i++) {
        for (let j = 0; j < 5; j++) {
            const x = j * 4, y = 19 + i * 1.99 + .4 * Math.sin(i * 4 - j * 7);
            tile([[x, y], [x + 1.6, y - .36], [x + 3.9, y + .79],
                [x + 1.6, y + .39]], i % 2 ? '#96a674' : '#7b985a', 1.74);
        }
    }
    const line = (x: number, y: number, u: number, v: number, width: number, color: string) => {
        const r = width / Math.hypot(u - x, v - y);
        const a = (v - y) * r, b = (x - u) * r;
        tile([[x, y], [u, v], [u + a, v + b], [x + a, y + b]], color, 1.83);
    };
    for (const [x, y, u, v] of [[1, 9.14, 4.46, 3.3], [4.46, 3.3, 11.04, 9.46],
        [8.4, 8.31, 11.34, 6.17], [11.34, 6.17, 16.5, 9.99], [4.46, 3.3, 1.22, 14.96]]) {
        line(x, y, u, v, .2, '#cfb576');
    }
    for (const [x, y] of [[4.27, 2.21], [11.18, 5.57], [2.07, 11.64]]) {
        line(x, y, x + .9, 20.71, .46, '#ae7c3e');
        tile([[x, y], [x + 1.5, y + .29], [x + 3, y + 1.23], [x + 4.86, y + .78],
            [x + 3.04, y + 1.97], [x + 1.38, y + 1.27], [x, y + 1.02]], ivory, 1.87);
    }
    for (const [x, y] of [[11, 2.14], [15, 4.15], [16.08, 7.55]]) {
        tile([[x, y], [x + 1.41, y + .29], [x + 2.81, y - .33], [x + 1.32, y + .84]], ivory, 1.9);
    }
    tile([[.65, 15.31], [3.39, 17.68], [5.09, 19.34], [9.48, 19.56], [13.41, 17.62],
        [18.87, 14.56], [17.69, 19.85], [13, 22.42], [9.43, 22.58], [4.64, 21.28]], umber, 1.85);
    tile([[1.49, 16.32], [5.31, 19.6], [10.24, 19.51], [17.79, 15.45],
        [16.72, 18.24], [10.48, 20.96], [5.02, 20.37]], gold, 2);
    tile([[12.98, 17.4], [14.64, 17.06], [14.31, 21.97], [13.48, 22.31]], ivory, 2.14);
    for (const [x, y, scale] of [[.4, 12.37, .48], [8.31, 7.94, .85], [1.75, 7.95, 1]]) {
        const canvas: WallTile = (shape, color, z) => tile(shape.map(([a, b]) => [x + scale * a, y + scale * b]), color, z);
        canvas([[0, 0], [6.31, 1.17], [8.56, 1.59], [9.84, 4.27], [9.98, 6.28],
            [8.46, 7.7], [6.07, 8.82], [3.06, 11.46], [3.81, 7.37], [3.2, 4.06]], '#ebca7e', 2.06);
        canvas([[0, 0], [6.31, 1.15], [7.57, 4.87], [7.8, 7.38], [6.71, 8.47],
            [3.06, 11.46], [4.76, 8.08], [3.71, 3.93]], ivory, 2.28);
    }
}

function garland(tile: WallTile) {
    tile(rectangle(-4, 7.64, 8, 2.28), '#475c34', 1.35);
    tile(rectangle(-1.76, 9.79, 3.52, 1.29), '#475c34', 1.35);
    for (const side of [-1, 1]) {
        const relief: WallTile = (shape, color, level) => tile(shape.map(([x, y]) => [x * side, y]), color, level);
        const tendril: PlaceTile = shape => relief(shape, light, 2.01);
        scroll(tendril, 1.21, 8.36, .52, -.36, side);
        relief([[1.42, 7.94], [2.09, 8.36], [3.13, 7.87], [2.81, 8.45],
            [2.23, 8.64], [1.91, 8.46]], '#708448', 1.75);
        for (let i = -1; i < 3; i++) {
            const x = 3.31 + .21 * i;
            relief([[3.17, 8.1], [x - .23, 9.22], [x, 9.85], [x + .17, 9.32]], green, 1.9);
        }
        relief(disc(3.14, 8.22, .37), dark, 1.84);
        relief(disc(3.14, 8.18, .26), light, 2.04);
        for (let i = 0; i < 9; i++) {
            const x = 2.57 - .29 * i;
            const y = 10.27 - .23 * x * x;
            const r = .31 - .03 * x;
            relief(disc(x, y, r + .17), dark, 1.69);
            for (const j of [-1, 1]) {
                const center: Point = [x + .12 * j, y + .21 * j];
                relief(disc(...center, r), i % 2 ? green : '#6e824c', 2.14);
                relief(disc(center[0] - .02, center[1] - .06, r * .5), '#8b9663', 2.22);
            }
        }
        relief([[-.65, 9.66], [-.41, 9.58], [.69, 10.65], [.44, 10.78]], '#b6a878', 2.3);
    }
}
