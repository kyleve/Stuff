import { glassTile, random, type Material, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import { patch } from './patch.ts';

// The seams of the square wall tiles give the scale from either
// side of the butterfly. Work in their units with the thorax at
// the origin, then turn the full assembly to face the upper left.
// https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_046.jpg
// https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_104.jpg
export function monarch(place: PlaceTile, scale: number) {
    const roll = random(81);
    const glass = { glass: glassTile(scale * .47, .052) };
    const lay: PlaceTile = (shape, material) => place(shape.map(([x, y]) => [
        3.21 * (.665 * x + .747 * y - .63),
        3.21 * (.665 * y - .747 * x - .86),
    ]), material, 0, glass);
    for (const side of [-1, 1]) {
        const wing: PlaceTile = (shape, color) => lay(shape.map(([x, y]) => [side * x, y]), color);
        hindwing(wing, roll);
        forewing(wing, roll);
        patch(wing, 1, 14, (u, v) => [.066 + .91 * v ** 1.59 + u * (.07 + .079 * v ** 7), -.67 - 1.38 * v],
            () => roll() < .19 ? 'slate' : 'ink');
    }
    body(lay);
}

// Follow the outer curve with two broken chains of pale glass.
// Inside that rim the dark ground shows between the orange cells.
function outline(tile: PlaceTile, points: Polygon, center: Point) {
    tile(points, 'ink');
    let step = 0;
    for (let i = 1; i < points.length; i++) {
        const [a, b] = points[i - 1], [c, d] = points[i];
        const count = Math.max(1, Math.round(Math.hypot(a - c, b - d) / .14));
        patch(tile, count, 3, (u, v) => {
            const x = a + (c - a) * u, y = b + (d - b) * u;
            const depth = .39 * v / Math.hypot(x - center[0], y - center[1]);
            return [x + depth * (center[0] - x), y + depth * (center[1] - y)];
        }, (k, row) => {
            if (row === 1 && (k + step) % 5 < 2) return (k + step) % 3 ? 'slate' : 'ivory';
            if (row === 2 && (k + step) % 4 === 1) return 'slate';
            return 'ink';
        });
        step += count;
    }
}

// A colored cell rounds over at its tip. Use fewer pieces across
// a fork so the narrow dark veins remain legible at preview scale.
function cell(
    tile: PlaceTile, start: [number, number, number, number], end: [number, number, number, number],
    color: (i: number, j: number) => Material, arch = .17, columns = 5,
) {
    const [a, b, c, d] = start, [e, f, g, h] = end;
    const length = Math.hypot(e - a, f - b);
    const rows = Math.max(2, Math.round(length / .154));
    patch(tile, columns, rows, (u, v) => {
        const reach = v + arch / length * (1 - (2 * u - 1) ** 2) * v ** 3;
        const x = a + (c - a) * u, y = b + (d - b) * u;
        return [x + reach * (e + (g - e) * u - x), y + reach * (f + (h - f) * u - y)];
    }, color);
}

function hindwing(tile: PlaceTile, roll: () => number) {
    outline(tile, [[2.65, 2.28], [2.79, 2.92], [2.74, 3.19], [2.48, 3.62], [2.24, 3.69],
        [1.89, 3.88], [1.58, 3.91], [1.21, 4.04], [.87, 3.99], [.49, 3.91], [.23, 3.66],
        [.15, 3.31], [.13, .46]], [1.26, 2.68]);
    const color = () => roll() < .21 ? 'orange' : 'gold';
    cell(tile, [.37, .47, .41, .7], [2.54, 2.83, 2.22, 3.35], color, .19);
    cell(tile, [.35, .69, .36, .89], [2.18, 3.39, 1.54, 3.58], color);
    cell(tile, [.32, .9, .32, 1.18], [1.49, 3.61, .91, 3.61], color);
    cell(tile, [.28, 1.12, .21, 1.4], [.84, 3.65, .31, 3.45], color, .12, 4);
    for (const [x, y, u, v] of [[1.78, 1.96, 2.4, 3.28], [1.54, 2.49, 1.94, 3.61],
        [.95, 1.87, 1.22, 3.69], [.83, 2.42, .54, 3.65]]) {
        patch(tile, 1, 8, (i, j) => [x + (u - x) * j + i * (.034 + .045 * j), y + (v - y) * j],
            (_, j) => j % 4 ? 'ink' : 'slate');
    }
}

function forewing(tile: PlaceTile, roll: () => number) {
    outline(tile, [[.19, -.05], [1.41, -.19], [2.46, -.16], [3.52, -.06], [4.51, .14],
        [5.21, .49], [5.65, .81], [5.73, 1.03], [5.62, 1.32], [5.31, 1.53], [4.73, 1.8],
        [3.63, 2.37], [3.12, 2.73], [2.75, 2.79], [2.56, 2.68], [.19, .33]], [3.45, 1.01]);
    const honey = () => roll() < .57 ? 'gold' : 'orange';
    cell(tile, [.31, .03, .34, .14], [3.51, .24, 3.23, .65], (i, j) =>
        i < 2 && j < 14 ? 'coral' : roll() < .22 ? 'gold' : 'orange', .34);
    cell(tile, [.41, .19, .48, .29], [3.68, .8, 3.68, 1.38], honey, .24);
    cell(tile, [.37, .26, .55, .41], [3.58, 1.44, 3.16, 1.92], honey);
    cell(tile, [.51, .48, .44, .54], [3.08, 1.97, 2.63, 2.35], honey, .21, 6);

    for (const [x, y, dx, dy] of [[3.54, .32, .24, .23], [4.04, .42, .25, .34],
        [4.1, 1.07, .41, .31], [3.77, .65, .18, .21]]) {
        patch(tile, 2, 2, (u, v) => [x + dx * (u - .22 * v), y + dy * (v + .2 * u)],
            (i, j) => i && j ? 'gold' : 'yellow');
    }
    for (const [x, y] of [[4.56, .61], [4.64, .93]]) {
        cell(tile, [x, y, x - .08, y + .18], [x + .52, y + .21, x + .39, y + .4], () => 'coral', .07, 2);
    }
    cell(tile, [4.34, 1.13, 4.29, 1.29], [4.53, 1.26, 4.49, 1.44], () => 'coral', .05, 2);
}

function body(tile: PlaceTile) {
    patch(tile, 6, 5, (u, v) => [(.37 + .24 * Math.sin(v * Math.PI)) * (u - .5), -.74 + v * .62],
        (i, j) => (i + j * 2) % 5 ? 'ink' : 'ivory');
    patch(tile, 8, 34, (u, v) => {
        const width = .38 * Math.sqrt(1 - v) + .049 * Math.sin(5 * Math.PI * v);
        return [(u * 2 - 1) * width, -.36 + 4.27 * v];
    }, (i, j) => {
        if (!i || i === 7) return 'ink';
        if (j === 23 || j === 26 || j === 29 || j === 31) return 'slate';
        if (j > 22) return 'ink';
        if (i === 4 && j > 1 && j < 9) return 'ivory';
        return i === 2 || i === 4 || i === 5 ? 'slate' : 'ink';
    });
}
