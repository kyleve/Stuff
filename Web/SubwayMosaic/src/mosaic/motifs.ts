import { beaver, stockade } from './plaques.ts';
import type { Motif } from './design.ts';
import { rectangle, type Material, type PlaceTile, type Point } from '../rendering/geometry.ts';
import { placeLine, typeset } from './lines.ts';

const { PI, cos, sin } = Math;

// Bend the courses with the subject. A row can narrow all the way to a
// single point at a petal tip or the root of a wing. Cut triangles there.
function patch(
    place: PlaceTile,
    columns: number,
    rows: number,
    surface: (u: number, v: number) => Point,
    color: Material | ((column: number, row: number) => Material),
) {
    const row = (j: number) => Array.from({ length: columns + 1 }, (_, i) => surface(i / columns, j / rows));
    let top = row(0);
    for (let j = 0; j < rows; j++) {
        const bottom = row(j + 1);
        for (let i = 0; i < columns; i++) {
            const corners = [top[i], top[i + 1], bottom[i + 1], bottom[i]];
            place(corners.filter(([x, y], k) => {
                const [u, v] = corners[(k + 1) % 4];
                return Math.abs(u - x) + Math.abs(v - y) > 1e-6;
            }), typeof color === 'string' ? color : color(i, j));
        }
        top = bottom;
    }
}

function disc(place: PlaceTile, x: number, y: number, radius: number, color: Material, inner = 0) {
    for (let r = inner; r < radius; r++) {
        patch(place, Math.round(2 * PI * (r + 1)), 1, (u, v) => {
            const d = Math.min(r + v, radius);
            return [x + d * cos(2 * PI * u), y + d * sin(2 * PI * u)];
        }, color);
    }
}

function monarch(place: PlaceTile) {
    for (const side of [-1, 1]) {
        const tile: PlaceTile = (shape, color) => place(shape.map(([x, y]) =>
            [side * x * 0.79 + y * 0.23, y * 0.79 - side * x * 0.23 + 1.5]), color);

        // Each pair of edge points bounds a panel between two dark veins.
        function wing(edge: Point[], root: number, fore: boolean) {
            const rows = fore ? 14 : 10;
            for (let k = 1; k < edge.length; k++) {
                const [x, y] = edge[k - 1];
                const [a, b] = edge[k];
                const panel = (u: number, v: number): Point => {
                    const reach = v * (1 + 0.035 * sin(PI * u));
                    return [0.4 + (x - 0.4 + (a - x) * u) * reach, root + (y - root + (b - y) * u) * reach];
                };
                // A single dark wedge avoids squeezing five slivers into the root.
                tile([panel(0, 0), panel(0, 0.23), panel(1, 0.23)], 'ink');
                patch(tile, 5, rows, (u, v) => panel(u, 0.23 + 0.77 * v), (i, j) => {
                    if (j === rows - 2 && i === 3) return 'ivory';
                    if (j === rows - 1 && i === 1 && k % 2) return 'ivory';
                    if (fore && k <= 4 && j === rows - 4 && i > 1) return 'ivory';
                    if (i === 0 || j >= rows - 2) return 'ink';
                    return j < 5 || i < 3 ? 'orange' : 'gold';
                });
            }
        }
        wing([[0.4, 7], [3.6, 10.5], [7.6, 10], [10.7, 7.5], [11.7, 4.3], [11.8, 0.6], [9, -2]], 0.65, false);
        wing([[0.5, -2.6], [5, -8.7], [11, -12.2], [16.2, -12.6], [16, -8.7],
            [14.8, -5.4], [12.8, -2.5], [10.4, 0.5], [6, 1.5], [0.45, 1.4]], -0.4, true);

        patch(tile, 1, 10, (u, v) => [u * (1.1 - Math.abs(v - 0.3)), -3.7 + v * 10.7], 'ink');
        patch(tile, 1, 6, (u, v) => [0.25 + v + 1.9 * v * v + 0.33 * u, -3 - 4.6 * v], 'ink');
        tile([[2.8, -7.4], [3.45, -8.1], [3.8, -7.45], [3.14, -7.1]], 'ink');
    }
}

function flower(place: PlaceTile) {
    for (let k = 0; k < 8; k++) {
        const angle = k * PI / 4;
        const blade = angle + PI / 8;
        patch(place, 5, 12, (u, v) => {
            const radius = 3 + 12 * v;
            const across = (u - 0.5) * 4.2 * sin(v * PI);
            return [radius * cos(blade) - across * sin(blade), radius * sin(blade) + across * cos(blade)];
        }, (i) => i === 2 ? 'gold' : 'leaf');
        patch(place, 8, 10, (u, v) => {
            const radius = 2 + 10 * v + 1.8 * sin(PI * u) * v;
            const theta = angle + (u - 0.5) * (0.48 + 0.24 * sin(PI * v));
            return [radius * cos(theta), radius * sin(theta)];
        }, (i, j) => {
            if (i === 0 || i === 7 || j === 9) return 'ink';
            if (j === 8) return 'ivory';
            if (j < 4 && (i === 3 || i === 4)) return 'gold';
            return i <= 2 ? 'orange' : 'coral';
        });
    }
    disc(place, 0, 0, 4, 'ink', 3);
    disc(place, 0, 0, 3, 'gold', 1.5);
    disc(place, 0, 0, 1.5, 'orange');
}

function whale(place: PlaceTile) {
    // The two halves of the fluke curl away from the tail stock.
    for (const side of [-1, 1]) {
        patch(place, 5, 10, (u, v) => [
            9.2 + side * 6.4 * v,
            -5.5 - (4 - side) * (1 - (1 - v) ** 3) - 0.7 * sin(2 * PI * v) + (1 - v) * 4.3 * u,
        ], i => i === 0 ? 'sky' : i < 4 ? 'ocean' : 'ink');
    }
    patch(place, 32, 11, (u, v) => {
        const top = -2.5 - 3.8 * sin(PI * 1.7 * u) - 5.3 * u ** 4;
        const depth = 12 * Math.pow(sin(PI * u), 0.65) * (1.3 - 0.75 * u) + u * 1.3;
        return [-15.5 + 25.5 * u ** 1.35, top + depth * v];
    }, (i, j) => {
        if (j === 0) return 'sky';
        if (j < 6 || i > 12 + j) return 'ocean';
        if (j === 6) return 'ink';
        return j === 9 ? 'sky' : 'ivory';
    });
    disc(place, -7, -2, 1, 'ink');
    place(rectangle(-7.5, -2.5, 0.5, 0.5), 'ivory');
    patch(place, 4, 10, (u, v) => [
        -4 + 10 * v ** 1.45, -0.6 + 11 * v + sin(PI * v) * (4.8 * u - 0.35),
    ], (i) => i === 0 ? 'sky' : i === 3 ? 'ink' : 'ocean');
    for (const side of [-1, 1]) {
        patch(place, 2, 11, (u, v) => {
            const theta = 2.3 * v;
            return [
                -8 + side * (4.8 * v * v + u * cos(theta)),
                -6.1 - (7 + side - u) * sin(theta),
            ];
        }, i => i ? 'sky' : 'ocean');
    }
}

function bridge(place: PlaceTile) {
    disc(place, 0, 0, 15.5, 'ink', 14.5);
    disc(place, 0, 0, 14.5, 'sky');
    disc(place, 0, -7, 4, 'gold');
    patch(place, 25, 8, (u, v) => {
        const x = (u - 0.5) * 25;
        return [x, 6 + (Math.sqrt(14.5 ** 2 - x * x) - 6) * v + sin(x * 1.2) * 0.48 * sin(v * PI)];
    }, (i, j) => (i + 3 * j) % 7 === 0 ? 'ivory' : j % 2 === 0 ? 'ocean' : 'sky');

    for (const side of [-1, 1]) {
        const tile: PlaceTile = (points, color) => place(points.map(([x, y]) => [side * x, y]), color);
        const cable = (x: number) => x <= 7 ? -1 - 7 * (x / 7) ** 2 : -8 + (x - 7) * 1.5;
        patch(tile, 18, 1, (u, v) => [14 * u, cable(14 * u) + 0.7 * v], 'ink');
        for (const x of [1, 3, 5, 10, 12, 14]) {
            const y = cable(x);
            patch(tile, 1, Math.ceil(4 - y), (u, v) => [x - 0.2 + u * 0.4, y + (4 - y) * v], 'ink');
        }
        // Pointed openings below the stone caps of the bridge towers.
        for (const direction of [-1, 1]) {
            patch(tile, 2, 17, (u, v) => {
                const y = -9 + v * 17;
                const gap = Math.min(1.25, Math.max(0, (y + 6) * 0.55));
                return [7 + direction * (gap + (2.6 - gap) * u), y];
            }, i => i === 0 ? 'ink' : 'orange');
        }
        for (let i = 0; i < 6; i++) tile(rectangle(4 + i, -9.5, 1, 1), 'ink');
    }
    patch(place, 27, 2, (u, v) => [-13.5 + 27 * u, 3.5 + 2.5 * v], (_, j) => j ? 'ink' : 'ivory');
}

function initials(text: string) {
    const name = text.trim().toUpperCase();
    // Keep the station number together, including the base of an ordinal.
    const number = name.match(/^\d{1,3}(?=(?:ST|ND|RD|TH)?\b)/);
    if (number) return number[0];
    const words = name.match(/[A-Z0-9]+(?:'[A-Z]+)*/g);
    if (!words) return name[0] || 'NY';
    if (words.length === 1 && words[0].length === 2) return words[0];
    return words.slice(0, 2).map(word => word[0]).join('');
}

function monogram(place: PlaceTile, text: string) {
    disc(place, 0, 0, 15.5, 'ink', 14.5);
    disc(place, 0, 0, 14.5, 'gold', 13);
    disc(place, 0, 0, 13, 'field');
    const line = typeset(initials(text), 'dual');
    placeLine(line, 0, 0, Math.min(1, 18 / line.width), place);
}

export function placeMotif(motif: Motif, cx: number, cy: number, size: number, place: PlaceTile, text = '') {
    const scale = size / 32;
    const local: PlaceTile = (points, material, elevation) =>
        place(points.map(([x, y]) => [cx + x * scale, cy + y * scale]), material, elevation);
    switch (motif) {
        case 'beaver': return beaver(local);
        case 'stockade': return stockade(local);
        case 'monarch': return monarch(local);
        case 'whale': return whale(local);
        case 'flower': return flower(local);
        case 'bridge': return bridge(local);
        case 'monogram': return monogram(local, text);
    }
}
