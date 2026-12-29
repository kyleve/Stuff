import { rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { squares } from './border.ts';

// The blue tiles wrap three small squares out from the side of
// the name. Only the upper row continues above both emblems.
// https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_IRT_003.JPG
export function universitySurround(width: number, height: number, tile: PlaceTile, place: PlaceTile) {
    const p = 4.5;
    const blue = (x: number, y: number) => place(rectangle(x, y, p, p), 'outer', 0, { ceramicJoint: .115 });
    for (let x = 0; x < width; x += p) blue(x, 0);
    for (let x = 3 * p; x < width - 3 * p; x += p) blue(x, height - p);
    for (const side of [-1, 1]) {
        const left = side === -1;
        for (let i = 1; i <= 3; i++) blue(left ? 0 : width - p, i * p);
        for (let i = 0; i < 4; i++) blue(left ? i * p : width - (i + 1) * p, 4 * p);
        for (let y = 5 * p; y < height - p; y += p) blue(left ? 3 * p : width - 4 * p, y);
        const x = left ? p : width - 4 * p;
        const panel: PlaceTile = (shape, color) =>
            tile(shape.map(([u, v]) => [x + u * 13.5 / 14, p + v * 13.5 / 14]), color);
        squares(0, 0, 14, 14, 'trim', panel);
        for (const k of [0, 13.62]) {
            squares(0, k, 14, .38, 'rim', panel, 12, 1);
            squares(k, .38, .38, 13.24, 'rim', panel, 1, 12);
        }
        if (left) book(panel);
        else lamp(panel);
    }
}

// The pages bend towards the spine. Rows on the left and right
// meet in a chevron below the mortarboard and tassel.
// https://commons.wikimedia.org/wiki/File:116th_Street–Columbia_University_station_name_mosaic_tablet_in_April_2024.jpg
function book(tile: PlaceTile) {
    const turn = (i: number, r: number): Point => [
        7 + r * Math.cos(i * Math.PI / 16), 7 + r * Math.sin(i * Math.PI / 16),
    ];
    for (let i = 0; i < 32; i++) {
        tile([turn(i, 5.38), turn(i + 1, 5.38), turn(i + 1, 6.1), turn(i, 6.1)], 'rim');
    }
    for (const side of [-1, 1]) {
        const half: PlaceTile = (shape, color) => tile(shape.map(([x, y]) => [7 + x * side, y]), color);
        for (const flip of [-1, 1]) {
            const curl: PlaceTile = (shape, color) => half(shape.map(([x, y]) => [x, 7 + y * flip]), color);
            curl([[3.72, 6.5], [4.32, 5.49], [5.63, 5.54], [6.24, 6.47]], 'rim');
            curl([[5.54, 5.63], [5.49, 4.32], [6.5, 3.72], [6.47, 6.24]], 'rim');
            curl([[4.97, 5.27], [5.29, 4.9], [5.79, 5.29], [5.39, 5.86]], 'accent');
        }
        half([[0, 6.36], [4.57, 6.04], [4.57, 11.41], [3.03, 11.5],
            [1.67, 11.22], [0, 11.76]], 'umber');
        const point = (u: number, v: number): Point =>
            [.02 + .83 * u, 5.71 + v + .28 * Math.cos(.94 * u) - .14 * u * (1 - u / 5)];
        for (let j = 0; j < 5; j++) {
            for (let i = 0; i < 5; i++) {
                half([point(i, j), point(i + 1, j), point(i + 1, j + 1), point(i, j + 1)], 'accent');
            }
        }
        half([[0, 4.73], [0, 3.53], [2.91, 3.53], [3.97, 5.16], [2.09, 4.86]], 'ink');
    }
    squares(1.68, 3.14, 10.64, .66, 'ink', tile, 11, 1);
    tile(rectangle(6.52, 2.08, .96, 1.06), 'ink');
    tile(rectangle(11.8, 3.81, .36, 1.38), 'ink');
    for (let i = 0; i < 3; i++) {
        tile([[11.91, 4.97], [12.24, 4.97], [11.67 + i * .5, 8.19], [11.33 + i * .5, 7.99]], 'ink');
    }
}

// The round bowl is built from concentric arcs, with the smaller
// flame lifted clear of its rim. The handle curls back to a point.
// https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_Mosaic_Tile.jpg
function lamp(tile: PlaceTile) {
    const loop = (i: number, r: number): Point => [
        2.81 + r * Math.cos(i * Math.PI / 6), 5.45 + r * Math.sin(i * Math.PI / 6),
    ];
    tile([[5.73, 5.29], [4.68, 5.52], loop(10, 1.09), loop(10, 1.58)], 'rim');
    for (let i = 3; i < 10; i++) {
        tile([loop(i, 1.09), loop(i, 1.58), loop(i + 1, 1.58), loop(i + 1, 1.09)], 'rim');
    }
    tile([[2.85, 6.77], [12.99, 6.77], [12.3, 7.89], [11.09, 8.15], [4.58, 8.13]], 'umber');
    squares(6.06, 9.26, 2.98, 1.23, 'umber', tile, 4, 1);
    squares(5.4, 10.49, 4.3, .65, 'ochre', tile, 5, 1);
    squares(5.03, 11.14, 5.05, .54, 'rim', tile, 6, 1);
    const point = (i: number, j: number): Point => {
        const angle = Math.PI * i / 10;
        return [7.52 + Math.cos(angle) * (4.05 - j * .84), 6.78 + Math.sin(angle) * (2.87 - .81 * j)];
    };
    for (let i = 0; i < 10; i++) {
        for (let j = 0; j < 3; j++) {
            tile([point(i, j), point(i + 1, j), point(i + 1, j + 1), point(i, j + 1)], j ? 'accent' : 'ochre');
        }
    }
    squares(3.02, 6.43, 10.01, .36, 'rim', tile, 12, 1);
    tile([[11.97, 6.42], [11.03, 5.83], [10.88, 4.58], [11.21, 3.14], [11.91, 4.69]], 'ochre');
    tile([[11.97, 6.42], [11.62, 4.38], [12.34, 2.65], [12.96, 5.31], [12.51, 6.13]], 'accent');
}
