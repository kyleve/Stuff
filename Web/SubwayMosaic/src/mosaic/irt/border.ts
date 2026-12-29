import { rectangle, type Material, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { bells, vine } from './foliage.ts';

export function squares(
    x: number, y: number, width: number, height: number, material: Material, tile: PlaceTile,
    across = Math.round(width), down = Math.round(height),
) {
    const w = width / across, h = height / down;
    for (let i = 0; i < across; i++) {
        for (let j = 0; j < down; j++) tile(rectangle(x + i * w, y + j * h, w, h), material);
    }
}

// Close the mitres with four triangular fragments. Along the runs
// full squares alternate sides, each paired with a half piece.
function rail(length: number, tile: PlaceTile) {
    const n = Math.round(length);
    const dx = length / n;
    for (let i = 0; i < n; i++) {
        const split = i % 2 === 0 ? 1 : .5;
        tile(rectangle(i * dx, 0, dx, split), 'rim');
        tile(rectangle(i * dx, split, dx, 1.5 - split), 'rim');
    }
}

function mitre(x: number, y: number, tile: PlaceTile) {
    const box = rectangle(x, y, 1.5, 1.5);
    for (const [i, point] of box.entries()) tile([point, box[(i + 1) % 4], [x + .75, y + .75]], 'rim');
}

// Four cuts meet at the center of the lozenge. The outer ring turns
// at each tip and the ochre background shows through on both sides.
function lozenge(tile: (points: Point[]) => void) {
    for (const sx of [-1, 1]) {
        for (const sy of [-1, 1]) {
            const piece = (shape: Point[]) => tile(shape.map(([x, y]) => [x * sx, y * sy]));
            piece([[0, 0], [1.09, .42], [0, .94]]);
            piece([[0, 0], [2.28, 0], [1.09, .42]]);
            piece([[1.09, .42], [2.28, 0], [3.68, 0], [2.09, .84]]);
            piece([[3.68, 0], [4.75, 0], [2.36, 1], [2.09, .84]]);
            piece([[1.09, .42], [2.09, .84], [2.36, 1], [1.27, 1.46], [.41, .78]]);
            piece([[0, .94], [.41, .78], [1.27, 1.46], [0, 2]]);
        }
    }
}

export interface VinePattern {
    ground: Material;
    vine: Material;
    tip: Material;
    check: Material;
    sash?: Material;
    diamond: Material;
    setting: Material;
    inlay?: Material;
    interval: number;
}

function lozenges(left: number, y: number, width: number, tile: PlaceTile, pattern: VinePattern) {
    const count = Math.max(1, Math.round((width - 4) / pattern.interval));
    const step = (width - 4) / count;
    for (let i = 0; i <= count; i++) {
        const x = left + i * step;
        for (let j = 0; j < 4; j++) {
            for (let k = 0; k < 4; k++) {
                const border = !j || j === 3 || !k || k === 3;
                tile(rectangle(x + j, y + k, 1, 1), border ? 'trim' : pattern.diamond);
            }
        }
        if (i === count) break;
        squares(x + 4, y, step - 4, 4, pattern.setting, tile);
        if (pattern.inlay) squares(x + 5.5, y + 1, step - 7, 2, pattern.inlay, tile);
        lozenge(shape => tile(shape.map(([u, v]) => [x + 4 + (u / 9.5 + .5) * (step - 4), y + 2 + v]), pattern.diamond));
    }
}

// Work out from the rectangle containing the letters. The vine,
// checker and diamonds have different pitches and end independently.
export function vineBorder(width: number, height: number, tile: PlaceTile, pattern: VinePattern) {
    const at = (x: number, y: number): PlaceTile => (shape, color) =>
        tile(shape.map(([u, v]) => [x + u, y + v]), color);
    const down = (x: number, y: number): PlaceTile => (shape, color) =>
        tile(shape.map(([u, v]) => [x + v, y + u]), color);
    for (const y of [-1.5, height]) {
        rail(width, at(0, y));
        for (const x of [-1.5, width]) mitre(x, y, tile);
    }
    const ornament = (x: number, y: number): PlaceTile => (shape, color) =>
        tile(shape.map(([u, v]) => [x + u, y + v]), color === 'trim' ? pattern.vine : color);
    squares(-1.5, -5.5, width + 3, 4, pattern.ground, tile);
    vine(width + 3, ornament(-1.5, -5.5), pattern.tip);
    const checks = Math.round(width + 3);
    for (let i = 0; i < checks; i++) {
        const pitch = (width + 3) / checks;
        for (let j = 0; j < 2; j++) {
            tile(rectangle(-1.5 + i * pitch, height + 1.5 + j, pitch, 1), (i + j) % 2 ? 'trim' : pattern.check);
        }
    }
    for (const x of [-1.5, width]) rail(height, down(x, 0));
    for (const x of [-5.5, width + 1.5]) {
        squares(x, -5.5, 4, height + 9, pattern.ground, tile);
        bells(height + 9, ornament(x + 2, -5.5), pattern.tip, pattern.sash);
    }
    squares(-5.5, height + 3.5, width + 11, 1, 'rim', tile);
    lozenges(-5.5, height + 4.5, width + 11, tile, pattern);
    for (const y of [-7, height + 8.5]) {
        rail(width + 11, at(-5.5, y));
        for (const x of [-7, width + 5.5]) mitre(x, y, tile);
    }
    for (const x of [-7, width + 5.5]) rail(height + 14, down(x, -5.5));
}
