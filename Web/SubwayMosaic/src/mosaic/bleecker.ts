import { rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';

const { PI, cos, sin } = Math;

// https://commons.wikimedia.org/wiki/File:Bleecker_Street_IRT_001.JPG
// The faience tablet steps out from the wall in three courses. Preserve
// the end mouldings on long names by repeating the scrolls across the top
// and bottom and extending the straight section of the oval between them.
export function bleecker(width: number, height: number, place: PlaceTile) {
    const sy = height / 116;
    const sx = Math.min(sy, width / 204);
    const half = width / (2 * sx);
    const extra = half - 102;
    const tile: PlaceTile = (shape, material, level) => place(shape.map(([x, y]) => [
        Math.max(0, Math.min(width, width / 2 + sx * x)),
        Math.max(0, Math.min(height, height / 2 + sy * y)),
    ]), material, level);

    for (const side of [-1, 1]) {
        const end: PlaceTile = (shape, material, level) =>
            tile(shape.map(([x, y]) => [side * (x + extra), y]), material, level);
        tile(rectangle(0, -45, side * (90 + extra), 76), 'outer');
        end(rectangle(90, 0, 12, 31), 'outer');
        for (const [x, y, rows, depth] of [[60, -58, 3, 13], [90, -45, 10, 45], [60, 31, 6, 27]]) {
            const w = (102 - x) / Math.round((102 - x) / 9);
            const h = depth / rows;
            for (let j = 0; j < rows; j++) {
                let start = x;
                while (start < 102 - 1e-6) {
                    const stop = Math.min(102, start + (start === x && j % 2 ? w / 2 : w));
                    end(rectangle(start, y + j * h, stop - start, h), 'porcelain');
                    start = stop;
                }
            }
        }
        for (const [d, color] of [[0, 'trim'], [1.6, 'rim'], [3, 'outer'], [4, 'trim']] as const) {
            end(rectangle(60 + d, -45 + d, 30 - d * 2, 30 - d * 2), color, 1);
        }
        rosette(end, 75, -30, 10, 8);
        scroll(end, 86, -10, 4, 0.6, -1);
        scroll(end, 91, 11, 9, -PI / 2);
        scroll(end, 81, 27, 3.5, 0.5);
        scroll(end, 87, 24, 3.8, 0.2);
        scroll(end, 96, 26, 4, PI / 2);
        end([[66, 30], [74, 27], [80, 23], [84, 19], [90, 19], [94, 21], [87, 21], [82, 24], [77, 28]], 'rim', 1);
        end([[82, -13], [84, -7], [86, -3], [91, 0], [91, 3], [85, 0], [82, -4]], 'rim', 1);
        end([[80, 6], [88, 2], [94, 2], [86, 5], [82, 10], [78, 10]], 'rim', 1);

        const count = Math.round((40 + extra) / 40);
        const span = (40 + extra) / count;
        for (const vertical of [-1, 1]) {
            for (let i = 0; i < count; i++) {
                const corner: PlaceTile = (shape, material, level) => tile(shape.map(([x, y]) =>
                    [side * (20 + span * (i + x / 40)), vertical * (58 - y)]), material, level);
                corner(rectangle(0, 0, 40, 30), 'outer');
                scroll(corner, 14, 5, 4, -1.9, -1);
                scroll(corner, 5, 11, 3.8, 1.3);
                scroll(corner, 23, 5, 3.5, 1.1, -1);
                scroll(corner, 31, 10, 9, -PI / 2);
                scroll(corner, 37, 20, 3, PI / 2, -1);
                rosette(corner, 31, 10, 4, 6);
                corner([[0, 3], [10, 10], [19, 14], [27, 16], [21, 16], [18, 19],
                    [16, 16], [10, 15], [6, 17], [6, 13], [0, 11]], 'trim', 1);
                corner([[0, 4], [9, 10], [21, 15], [11, 13], [6, 11], [0, 6]], 'rim', 2);
                corner([[0, 3], [6, 6], [17, 8], [23, 12], [26, 17], [20, 13], [15, 11], [10, 10], [6, 8]], 'rim', 1);
            }
        }
    }
    tile(rectangle(-20, -58, 40, 116), 'field');

    // Both courses of blue ceramic and the fluted rim meet at the same
    // vertices. Offset the central joint by half a slab on the lower course.
    const straight = Math.max(0, Math.round(extra / 2));
    const steps = 48 + straight;
    for (const vertical of [-1, 1]) {
        function arc(i: number, depth: number): Point {
            const angle = Math.max(0, Math.abs(i) - straight) * PI / 96;
            const u = sin(angle), v = cos(angle);
            const extension = straight ? extra * Math.min(1, Math.abs(i) / straight) : extra * u;
            return [
                Math.sign(i) * (extension + (70 + depth) * u * (1 + 0.2 * v * v)),
                vertical * (34 + depth * 0.83) * v * (1 + 0.2 * u * u),
            ];
        }
        const curve = (from: number, to: number, d: number) =>
            Array.from({ length: to - from + 1 }, (_, i) => arc(from + i, d));
        const columns = Math.round((70 + extra) / 31) * 2 + (vertical < 0 ? 2 : 1);
        let start = -steps;
        for (let col = 1; col <= columns; col++) {
            let end = start + 1;
            const x = (70 + extra) * (2 * col / columns - 1);
            while (end < steps && arc(end, 0)[0] < x - 1e-6) end++;
            const face = curve(start, end, 0);
            if (end < steps) face.push([arc(end, 0)[0], 0]);
            if (col > 1) face.push([face[0][0], 0]);
            tile(face, 'field');
            start = end;
        }
        const blocks = 2 * Math.round(steps / 12);
        for (let k = 0; k < blocks; k++) {
            const a = Math.round(steps * (2 * k / blocks - 1));
            const b = Math.round(steps * (2 * (k + 1) / blocks - 1));
            for (const [lo, hi, color, level] of [
                [0, 1, 'outer', 0], [1, 3, 'rim', 1], [3, 4, 'trim', 1],
                [4, 10.8, 'trim', 2], [10.8, 12, 'outer', 1],
            ] as const) {
                tile([...curve(a, b, hi), ...curve(a, b, lo).reverse()], color, level);
            }
            for (let j = 0; j < 4; j++) {
                const i = a + (j + 0.5) * (b - a) / 4;
                tile([arc(i - 0.3, 11), arc(i - 0.3, 6.5), arc(i, 5.5),
                    arc(i + 0.3, 6.5), arc(i + 0.3, 11)], 'rim', 2);
            }
        }
        // The central palmettes overlap the moulding but stop at the field.
        const crest: PlaceTile = (shape, material, level) =>
            tile(shape.map(([x, y]) => [x, vertical * (58 - y)]), material, level);
        for (const side of [-1, 1]) {
            scroll(crest, 13 * side, 7, 6, side < 0 ? 0 : PI, side);
            scroll(crest, 16 * side, 14, 3.5, side < 0 ? 0 : PI, -side);
            crest([[0, 4], [10 * side, 1.5], [16 * side, 1], [19 * side, 3],
                [14 * side, 3], [10 * side, 4], [6 * side, 6]], 'accent', 2);
            crest([[3 * side, 20], [11 * side, 12], [8 * side, 8], [0, 14]], 'rim', 1);
        }
        for (let i = -3; i <= 3; i++) {
            const x = 1.25 * i;
            const y = 1.4 + 0.4 * i * i;
            crest([[x - 0.5, 22], [2 * x - 1, 7 + y], [2.8 * x - 1.7, y + 2], [2.8 * x, y],
                [2.8 * x + 1.7, y + 2], [2 * x + 1, 7 + y], [x + 0.5, 22]], i % 2 ? 'trim' : 'rim', 2);
        }
        rosette(crest, 0, 20, 3, 6);
    }
}

export function rosette(tile: PlaceTile, x: number, y: number, radius: number, petals: number) {
    const point = (angle: number, r: number): Point => [x + radius * r * cos(angle), y + radius * r * sin(angle)];
    for (let i = 0; i < petals; i++) {
        const theta = (i * 2 + 1) * PI / petals;
        const blade = [[0, 0.1], [-0.95, 0.68], [-0.73, 0.95], [0, 1], [0.74, 0.95], [0.95, 0.68]];
        tile(blade.map(([a, r]) => point(theta + a * PI / petals, r)), 'rim', 1);
        tile([point(theta, 0.17), point(theta - 0.09, 0.75), point(theta, 0.87)], 'accent', 2);
    }
    tile(Array.from({ length: 12 }, (_, i) => point(i * PI / 6, 0.19)), 'accent', 2);
}

// A tapered ribbon, cast in one piece. Keeping the two contours together
// avoids a grout joint at every turn of the spiral.
export function scroll(tile: PlaceTile, x: number, y: number, radius: number, angle: number, turn = 1) {
    const edge = (side: number): Polygon => Array.from({ length: 37 }, (_, i) => {
        const theta = angle + turn * (i - 36) * PI / 12;
        const r = radius * (0.15 + 0.79 * i / 36 + side * (0.06 + 0.04 * sin(i * PI / 36)));
        return [x + r * cos(theta), y + r * sin(theta)];
    });
    tile([...edge(-1), ...edge(1).reverse()], 'rim', 1);
}
