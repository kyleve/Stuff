import { brick, glassTile, rectangle, type Material, type PlaceTile, type Point } from '../rendering/geometry.ts';
import { squares } from './irt/border.ts';
import { broadwayFrame, broadwayPanel, panelWidth } from './irt/broadway-panel.ts';

export const bay = 90;
export const upright = bay / 20;
const top = 18;
export const broadwaySize = { width: 3 * bay, height: 168 };
const glass = { glass: glassTile(1, .059) };

// Each pendant straddles two columns of white glass. A fleur-de-lis
// sits in a dark lozenge above the worn, forked stem.
// https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_9263.JPG
export function pendant(center: number, tile: PlaceTile) {
    const at = (u: number, v: number): Point => [center + u, v];
    squares(center - 4.5, 2, 9, 23, 'accent', tile);
    squares(center - 3.5, 3, 7, 12, 'trim', tile);
    squares(center - 4.5, 16, 9, 11, 'rim', tile);
    squares(center - 2.25, 27, 4.5, 9, 'rim', tile, 5);
    for (let y = 0; y < 12; y++) {
        const width = 3.47 * (1 - Math.abs(6 - y) / 6);
        const next = 3.47 * (1 - Math.abs(5 - y) / 6);
        const n = Math.max(1, Math.round(width + next));
        for (let j = 0; j < n; j++) {
            const u = 2 * j / n - 1, v = u + 2 / n;
            const piece = [at(u * width, y + 3), at(u * next, y + 4)];
            if (next) piece.push(at(v * next, y + 4));
            if (width) piece.push(at(v * width, y + 3));
            tile(piece, 'field');
        }
    }
    for (const side of [-1, 1]) {
        const p = (x: number, y: number) => at(side * x, y);
        tile([p(0, 4.2), p(1.15, 6.8), p(0, 9.6)], 'accent');
        tile([p(0, 9.6), p(1.81, 8.22), p(2.41, 8.85), p(1.94, 10), p(1.26, 9.38)], 'accent');
        tile([p(0, 10.33), p(1.45, 11.4), p(0, 11.2)], 'ochre');
        tile([p(0, 11.2), p(.62, 11.33), p(0, 13)], 'accent');
        for (const y of [17, 22, 26]) {
            tile([p(0, y + 1), p(1.6, y - .8), p(2.42, y - .77), p(1.38, y + .79), p(0, y + 2.18)], 'outer');
            tile([p(0, y + 1.9), p(1.44, y + 3.2), p(.6, y + 4), p(0, y + 3.6)], 'field');
        }
        tile([p(1.4, 19), p(3.1, 17), p(4.09, 18.4), p(2.8, 20.03)], 'ochre');
        tile([p(0, 27.8), p(1.28, 28.6), p(1.78, 32.8), p(0, 30.62)], 'outer');
    }
    tile(rectangle(center - 1.21, 9.68, 2.42, .61), 'ochre', .12);
}

// The upright white tile stays inside the transparent panel export.
// The same upright bond continues beyond it in a wider wall crop.
export function whiteCourses(first: number, last: number, start: number, end: number, tile: PlaceTile) {
    for (let col = first; col < last; col++) {
        const odd = (col & 1) === 1;
        for (let row = Math.floor((start - 1) / 2) * 2 + (odd ? 1 : 0); row < end; row += 2) {
            const y = Math.max(start, row), height = Math.min(end, row + 2) - y;
            if (height <= 0) continue;
            const x = col * upright;
            const shape = height === 2 ? brick(x, y * upright, upright, 2 * upright, true)
                : rectangle(x, y * upright, upright, height * upright);
            tile(shape, 'porcelain');
        }
    }
}

const upper: Material[] = [
    'field', 'field', 'field', 'ivory', 'rim', 'rim', 'rim', 'rim', 'rim', 'rim', 'rim', 'rim',
    'ivory', 'field', 'field', 'field', 'field', 'field', 'ivory', 'trim', 'trim', 'trim',
];
const lower: Material[] = [
    'rim', 'rim', 'rim', 'rim', 'rim', 'ivory', 'field', 'field', 'field', 'field', 'field', 'field', 'field', 'field',
];

export function frieze(left: number, right: number, tile: PlaceTile) {
    for (let x = left; x < right; x++) {
        for (let i = 0; i < upper.length; i++) tile(rectangle(x, i, 1, 1), upper[i]);
        const start = broadwaySize.height - lower.length;
        for (let i = 0; i < lower.length; i++) tile(rectangle(x, start + i, 1, 1), lower[i]);
    }
}

export function ornament(middle: number, tile: PlaceTile) {
    const left = middle - panelWidth / 2;
    broadwayPanel((shape, material, elevation) => tile(shape.map(([x, y]) => [x + left, y + top]), material, elevation));
}

// The brickwork recedes between the posts. Bend the inner edges
// of the two stripes with the adjacent white courses. Leave the
// edges of the panel straight so it can also stand on its own.
// https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_Broadway_001.JPG
export function bayFace([x, y]: Point): Point {
    if (y <= 0 || y >= broadwaySize.height) return [x, y];
    const t = 2 * (x / bay - Math.floor(x / bay)) - 1;
    const bend = Math.min(1, y / 22, (broadwaySize.height - y) / 14);
    return [x, y + (72 - y) * .021 * bend * (1 - t * t)];
}

export function broadway(width: number, height: number, panel: boolean, place: PlaceTile) {
    const tile: PlaceTile = (shape, material, elevation) => place(panel ? shape.map(bayFace) : shape, material, elevation, glass);
    if (!panel) return broadwayFrame(width, height, tile);
    whiteCourses(0, 60, 4, 35, (shape, material) => place(shape.map(bayFace), material));
    frieze(0, width, tile);
    for (const side of [-1, 1]) pendant(width / 2 + bay * side, tile);
    ornament(width / 2, tile);
}
