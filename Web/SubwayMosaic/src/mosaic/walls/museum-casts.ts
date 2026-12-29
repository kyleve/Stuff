import { curve, random, type Point, type Polygon } from '../../rendering/geometry.ts';
import { firedNumber } from './eighth-marker.ts';
import { museumWalls } from './museum-catalog.ts';
import { castRim, eroded, skeleton } from './bronze.ts';
import { indSquare as pitch, type WallContext, type WallTile } from './geometry.ts';

// The name is 28 wall squares wide. Two views from opposite ends of
// the platform show how far the casts extend beyond the strip of glass.
// https://www.nycsubway.org/perl/show?40895
// https://www.nycsubway.org/perl/show?130233
// https://www.nycsubway.org/perl/show?797
export function museumCasts(context: WallContext) {
    const { bounds, sign, crop } = context;
    const bottom = bounds.y + bounds.height;
    // Even the highest part of the tail clears a second exit strip.
    // Pull the paddle to the left of the entire design on short names.
    const left = Math.min(bounds.x, sign.x + sign.width / 2 - 14 * pitch);
    const y = Math.max(sign.y, bottom - 9 * pitch);
    const right = bounds.x + bounds.width;
    for (const offset of [-7, -21, -35]) {
        const center = left + offset * pitch;
        if (center > crop.x - 2 * pitch) {
            firedNumber(context, context.badge || museumWalls.museumBand.badge, center, sign.y + 2 * pitch, 'indMuseumNumber');
        }
    }
    if (crop.y + crop.height > y + 3 * pitch) {
        tail(relief(context, left, y, 226));
        if (crop.x < left - 8 * pitch) swimmer(relief(context, left, y, 408));
    }
    if (crop.x + crop.width > right + 3 * pitch) {
        skull(relief(context, right, sign.y, 112));
        if (crop.x + crop.width > right + 15 * pitch) body(relief(context, right, sign.y, 797));
    }
}

const matrix = '#42382e', hollow = '#261e18', rim = '#655540', green = '#494a3b';
const patina = { recess: hollow, bronze: '#514334', polished: '#726047', unit: .034 };

function relief(context: WallContext, x: number, y: number, seed: number) {
    const roll = random(seed);
    const shape = (points: Polygon) => eroded(points, patina.unit).map(([u, v]): Point => [x + u * pitch, y + v * pitch]);
    const tile: WallTile = (points, color, z) => context.tile(shape(points), color, z, 'bronze');
    function slab(points: Polygon) {
        const edge = shape(points);
        castRim(context, edge);
        context.tile(edge, matrix, .25, 'bronze');
    }
    return { ...skeleton(tile, roll, patina), slab, tile, roll };
}

type Relief = ReturnType<typeof relief>;

function tail({ slab, ridge, spine, bone, roll }: Relief) {
    // Fan the knuckles into five rows of tapered finger bones.
    slab([[-8.62, 3.75], [-8.38, 3.41], [-7.17, 3.26], [-6.05, 3.53], [-5.1, 4], [-4.48, 4.89],
        [-4.28, 5.72], [-4.57, 8.6], [-4.11, 9.51], [-3.2, 9.98], [-1.45, 10.02], [.05, 9.85],
        [2.36, 9.4], [4.78, 9.56], [7.22, 9.99], [9.87, 10.08], [12.32, 10.7], [13.7, 10.8],
        [15.48, 10.25], [16.1, 10.23], [16.57, 10.53], [16.8, 11.42], [16.6, 12.64], [15.47, 13.42],
        [14, 13.71], [11.55, 13.55], [6.15, 13.35], [3.67, 13.77], [1.19, 13.13], [-1.87, 13.07],
        [-3.74, 12.97], [-5.09, 15.49], [-5.96, 16.16], [-7.08, 16.1], [-8.26, 15.5], [-8.83, 13.1],
        [-9.15, 11.77], [-9.23, 8.02], [-8.22, 6.36]]);
    for (let i = 0; i < 5; i++) {
        const x = -7.8 + i * .46;
        const y = 6.9 + i * .22;
        const end = -8.4 + .98 * i;
        const top = 3.8 + .14 * i ** 2;
        const count = 7 - Math.abs(i - 2);
        for (let j = 0; j < count; j++) {
            const u = j / count;
            const a = x + (end - x) * u;
            const b = y + (top - y) * u;
            ridge([[a, b], [a + .81 * (end - x) / count, b + .81 * (top - y) / count]],
                .33 - u * .21, .87 + .37 * roll(), j % 3 ? rim : green);
        }
        bone([[x, y + .2], [-7.3 + .18 * i, 8.64], [-6.64, 9.21]], .3);
        bone([[-7.6 + .29 * i, 12.12], [-7.71 + .42 * i, 13.19], [x + .45, 14.67 - .08 * i]], .22);
    }
    bone(curve(-6.64, 9.16, -6.1, 9.7, -6.51, 10.6, -5.48, 11.1), .62);
    for (let i = 0; i < 29; i++) {
        const u = i / 28, x = -3 + u * 18.65;
        const y = 11.7 + .54 * Math.sin(6.2 * u) + .73 * u;
        ridge([[x, y], [x + .28, y - .77], [x + .4, y - (x > 11 ? .76 : 1.28) + .46 * roll()]], .224 - u * .11, .76);
        if (x > 5 && i < 28) ridge([[x, y], [x + .77, y + .76]], .13, .86, i % 4 ? rim : green);
    }
    spine(curve(-9.2, 11.23, -6.6, 11.43, 1.1, 12.37, 5.92, 12.3), .88, .62);
    spine(curve(5.92, 12.3, 11.36, 10.88, 11.41, 13.26, 16.14, 12.38), .62, .29);
    ridge([[-3.73, 10], [-3.74, 12.94]], .046, .18, hollow);
}

function swimmer({ slab, ridge, spine, bone, roll }: Relief) {
    slab([[-9.02, 8.04], [-13.26, 5.4], [-18.08, 5.2], [-22.71, 4.16], [-26.52, 4.56],
        [-27.92, 6.34], [-28.52, 5.96], [-28.72, .51], [-29.5, -1.85], [-31.31, -1.34],
        [-32.05, .63], [-32.71, 6.1], [-34.03, 6.78], [-35.92, 5.27], [-41.3, 4.82],
        [-48.94, 2.72], [-51.5, 2.61], [-52.2, 3.02], [-52.8, 4.94], [-51.89, 6.23],
        [-44.5, 10.6], [-41.07, 11.96], [-36.43, 12.43], [-33.46, 12.21],
        [-33.04, 16.26], [-32.43, 18.78], [-30.77, 18.91], [-28.74, 17.79], [-27.63, 12.49],
        [-22.51, 12.31], [-18.33, 12.97], [-16.14, 12.53], [-14.26, 11.96], [-9.02, 11.89]]);
    for (let i = 0; i < 19; i++) {
        const x = -27.81 + i * .91;
        const depth = Math.sin(i / 19 * Math.PI);
        const top = 6.35 - .7 * depth + 1.95 * Math.max(0, i - 12) / 6;
        ridge(curve(x, 8.58, x + .4, 7.53, x + .4, top + .62, x + 1.14, top + .52 * roll()),
            .27 + roll() * .15, .87);
        ridge(curve(x, 9.07, x + .01, 10.21, x + 1, 10.57, x + 1.98, 11.28 + depth * .51), .32, 1.1);
    }
    spine(curve(-37.1, 8.18, -31.4, 7.55, -27.64, 8.28, -24.08, 8.62), 1.15, 1.4);
    spine(curve(-24.08, 8.62, -17.5, 8.73, -16.45, 10.71, -9.31, 11.22), 1.4, .88);
    for (const [start, tip] of [[6.79, .1], [11.46, 17.84]]) {
        bone([[-32.15, 9.01], [-30.67, start], [-30.4, start + (tip - start) * .36]], 1.19);
        for (let j = 0; j < 5; j++) {
            const x = -31.84 + .69 * j;
            spine(curve(-30.45, start + (tip - start) * .35, x, start + (tip - start) * .5, x, tip, -29.97, tip),
                .37, .09);
        }
    }
    bone(curve(-51.34, 3.33, -47.8, 3.31, -44.31, 7.39, -36.82, 6.26), 1.07);
    bone(curve(-51.42, 4.81, -47.67, 7.91, -44.62, 9.23, -36.42, 11.08), .82);
    ridge(curve(-51.39, 4.07, -47.32, 6.9, -42.04, 8.96, -36.4, 9.66), .52, .35, hollow);
    for (let i = 0; i < 32; i++) {
        const x = -51.2 + i * .38, y = 3.73 + i * .14;
        ridge([[x, y], [x + .11, y + .57 + .18 * roll()]], .14, 1.3, rim);
    }
}

// The upper and lower jaws are separate sections. The horizontal
// seam crosses the open mouth just below the upper row of teeth.
// https://commons.wikimedia.org/wiki/File:81_Street_wall_vc.jpg
function skull({ slab, tile, ridge, bone, roll }: Relief) {
    slab([[4.16, -2.41], [4.83, -3.17], [8.56, -4.4], [13.61, -5.96], [14.88, -5.8],
        [16.53, -4.76], [16.81, -3.75], [16.48, -1.51], [16.77, .76], [16.37, 3.38],
        [14.29, 5.94], [12.58, 6.7], [6.78, 7.02], [5.83, 6.39], [5.8, 5.16], [6.07, 2.06],
        [5.18, 1.41], [4.1, .01]]);
    tile([[4.8, -1.53], [8.61, -3.31], [13.71, -5.14], [15.76, -3.18], [15.97, -.89],
        [13.83, .85], [11.43, -.32], [9.44, .22], [6.61, .51], [4.72, -.45]], '#52463a', .7);
    for (const [x, y, w, h] of [[5.41, -1.27, 1.43, .91], [8.05, -1.89, 2.43, 1.58],
        [11.72, -3.1, 1.37, 2.22], [13.66, -3.66, 1.71, 1.96]]) {
        const socket: Polygon = [[x, y], [x + .52 * w, y - .46 * h], [x + w, y - .33 * h],
            [x + .92 * w, y + .44 * h], [x + .47 * w, y + .65 * h], [x + .09 * w, y + .44 * h]];
        tile(socket, hollow, .31);
        ridge(socket.slice(0, 3), .38, 1.06, rim);
        ridge(socket.slice(3), .31, 1.12, green);
    }
    // Short broken ridges cross the cheek between the two largest openings.
    for (let i = 0; i < 13; i++) {
        const x = 7.6 + i * .51, y = -.1 - 2.45 * roll();
        if (x < 10.4 && y < -.9) continue;
        ridge([[x, y], [x + .21, y - .45], [x + .13, y - .82]],
            .11 + .19 * roll(), 1.07, i % 3 ? green : hollow);
    }
    bone(curve(5.16, -2.56, 8.68, -3.15, 12.37, -5.28, 14.17, -5.39), .62);
    bone(curve(6.77, -.13, 7.46, -2.18, 9.43, -3.97, 12.97, -4.01), .44);
    bone(curve(11.23, -3.31, 10.72, -1.63, 12.78, -.4, 14.34, .97), .69);
    ridge(curve(13.09, -3.54, 12.32, -2.51, 13.06, -.48, 13.14, .48), .33, 1.31, rim);
    ridge(curve(4.51, -1.22, 6.08, -.28, 7.26, .96, 11.67, .02), .48, .47, hollow);
    ridge(curve(6.04, 5.62, 8.52, 5.55, 10.08, 5.21, 11.92, 3.48), .62, .33, hollow);

    for (let i = 0; i < 16; i++) {
        const x = 5.05 + i * .42;
        const y = -.82 + .92 * Math.sin(i / 6.8);
        const length = .37 + .67 * Math.sin(i / 5) + .21 * roll();
        const tooth = (u: number, v: number, h: number) => {
            tile([[u, v], [u + .36, v - .04], [u + .31, v + .56 * h], [u + .13, v + h]],
                i % 4 ? '#78664b' : green, 1.23);
            ridge([[u + .08, v], [u + .13, v + h * .61]], .073, 1.46, rim);
        };
        tooth(x, y, length);
        if (i > 2) tooth(x + .24, 5.7 - .009 * i * i, -.78 * length);
    }
    bone(curve(4.79, -1.27, 6.32, -.32, 7.62, .62, 11.82, -.25), .43);
    tile([[6.23, 5.92], [9.22, 4.99], [12.71, 2.54], [15.96, 1.71], [15.34, 4.34], [13.52, 5.52],
        [8.36, 6.46], [6.83, 6.52]], '#574533', .71);
    bone(curve(6.72, 5.95, 11.73, 5.92, 10.96, 2.82, 15.83, 1.76), .51);
    bone(curve(6.98, 6.19, 10.92, 5.86, 13.32, 5.36, 15.04, 3.96), .46);
    for (let i = 0; i < 9; i++) {
        const x = 7.6 + i * .83, y = 6.25 - .026 * i * i;
        ridge([[x, y], [x + .34, y - .64], [x + .42, y - .45]], .21, 1.19, i % 3 ? rim : green);
    }
    ridge([[12.23, 3.73], [14.87, 2.61], [14, 3.79], [12.8, 4.65]], .62, .43, hollow);
    ridge([[5.37, 1.42], [16.53, 1.41]], .073, .17, hollow);
}

function body({ slab, tile, bone, ridge, spine, roll }: Relief) {
    slab([[16.39, -3.95], [24.61, -3.32], [28.88, -3.68], [33.21, -3.54], [37.86, -4.08],
        [44.72, -3.58], [51.61, -3.33], [57.85, -1.8], [63.44, .43], [72.98, 6.66], [77.41, 10.77],
        [81.16, 16.36], [81.39, 17.31], [80.74, 17.45], [77.09, 13], [71.67, 8.88],
        [60.26, 3.66], [36.56, 2.08], [35.21, 2.62], [34.31, 2.61], [34.39, 6.96],
        [33.55, 9.83], [33.66, 15.81], [29.03, 15.88], [26.58, 11.48], [19.1, 11.61],
        [19, 2.76], [18.16, 2.69], [16.39, 1.64]]);
    // The far leg comes down to the granite in three pieces.
    slab([[40.76, 1.9], [43, 2.15], [45.07, 3.67], [44.72, 6.28], [43.79, 9.03], [41.14, 9.86],
        [40.68, 11.57], [38.43, 11.74], [37.19, 8.55], [37.47, 6.63]]);
    slab([[39.86, 11.24], [42.54, 12.68], [46.26, 13.69], [47.06, 16.57], [49.91, 14.66],
        [52.13, 14.83], [55.12, 16.61], [55.76, 18.16], [52.93, 19.19], [49.41, 19.71],
        [46.47, 18.77], [43.97, 18.05], [39.39, 15.21], [38.3, 13.07]]);
    bone(curve(42.41, 3.31, 40.46, 6.17, 39.72, 9.08, 39.74, 9.93), 1.55);
    bone(curve(39.64, 12.62, 41.39, 13.49, 43.68, 14.96, 45.46, 16.56), 1.43);
    bone(curve(40.12, 13.29, 42.22, 15.13, 44.61, 16.98, 46.18, 17.32), .56);
    for (const v of [0, 1.12, 2.24]) {
        bone([[46.41, 17.68], [49 + v, 17.9], [51.44 + v, 16.33 + .55 * v], [52 + v, 16.76 + .51 * v]], .56);
    }
    tile([[20.54, 3.47], [23.17, 2.09], [28.45, 2.33], [29.05, 4.01], [28.01, 6.74],
        [26.72, 8.38], [24.17, 7.32], [22.9, 5.53]], '#4c4133', .57);
    bone(curve(24.11, 2.42, 25.44, 4.31, 24.63, 5.04, 27.84, 7.11), 1.24);
    bone(curve(26.51, 6.81, 28.63, 6.47, 27.21, 3.22, 28.5, 1.46), 1.19);
    bone(curve(30.73, 1.39, 30.11, 4.02, 29.69, 7.94, 31.36, 14.34), 2.27);
    bone(curve(32.59, 1.98, 31.12, 5.66, 33.24, 11.08, 32.57, 14.58), .64);
    for (let i = 0; i < 19; i++) {
        const x = 19 + .71 * i;
        const y = -.87 - .52 * Math.sin(i / 6);
        const end = x + 1.58 - .15 * i;
        ridge(curve(x, y, x + .72, .23, end + .36, .49, end + .49 * roll(), 2.29 - .71 * roll()),
            .32 + roll() * .24, 1.06, i % 5 ? rim : green);
    }
    for (let i = 0; i < 27; i++) {
        const x = 16.9 + i * .76, y = -1.13 - .56 * Math.sin(i / 14);
        ridge([[x, y], [x + .21, y - .69], [x + .34 * roll(), y - .94 - .54 * roll()]],
            .41, .83, i % 4 ? green : rim);
    }
    spine(curve(16.74, -.7, 23.45, -.52, 27.57, -1.74, 35.56, -1.62), 1.18, 1.86);
    spine(curve(35.56, -1.62, 44.83, -1.86, 52.74, -.85, 60.76, 1.4), 1.86, 1.11);
    spine(curve(60.76, 1.4, 70.58, 6.34, 76.41, 10.5, 80.94, 16.81), 1.11, .31);
    bone(curve(20.98, 1.55, 23.1, .36, 24.19, .41, 26.38, .92), .78);
    bone(curve(22.21, 1.88, 21.29, 4.2, 20.87, 5.62, 24.56, 6.36), .92);
    bone(curve(24.16, 6.67, 22.61, 8.72, 22.39, 8.54, 21.71, 9.4), .71);
    bone(curve(24.76, 6.57, 24.17, 8.03, 23.16, 8.77, 22.22, 9.46), .47);
    for (const x of [21.53, 22.13]) {
        ridge([[x, 9.48], [x - .23, 9.87], [x - .07, 10.58], [x + .53, 10.89]], .36, 1.23, rim);
    }
    ridge([[19.07, 2.81], [34.28, 2.63]], .1, .2, hollow);
}
