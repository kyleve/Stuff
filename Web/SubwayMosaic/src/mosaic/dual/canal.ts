import { glassTile, random, rectangle, type Material, type PlaceTile } from '../../rendering/geometry.ts';
import type { CanalTablet, Design } from '../design.ts';
import { placeLine } from '../lines.ts';
import { inscription, sideBand } from './canal-inlay.ts';
import { canalLine } from './canal-letters.ts';

// Seven glass courses meet each white square on the platform.
// Keep the end panels and their inscriptions at the original scale.
// https://www.nycsubway.org/perl/show?1662
const pitch = 9 / 7;
const wing = 31.5;
const cap = 11;

function rowsOfGlass(
    left: number, top: number, width: number, rows: number, color: Material,
    roll: () => number, tile: PlaceTile,
) {
    for (let y = top; y < top + rows; y++) {
        let x = left;
        while (x < left + width) {
            const length = x === left && y % 2 ? .9 : 1.29 + .68 * roll();
            const end = x + length + .77 > left + width ? left + width : x + length;
            tile(rectangle(x, y, end - x, 1), color);
            x = end;
        }
    }
}

function surroundName(start: number, width: number, height: number, roll: () => number, tile: PlaceTile) {
    rowsOfGlass(start, 4, width, height - 8, 'field', roll, tile);
    for (const flip of [false, true]) {
        const row: PlaceTile = (shape, material) =>
            tile(shape.map(([x, y]) => [x + start, flip ? height - y : y]), material);
        rowsOfGlass(0, 0, width, 1, 'outer', roll, row);
        rowsOfGlass(0, 1, width, 3, 'rim', roll, row);
        for (const sign of [-1, 1]) {
            const half: PlaceTile = (shape, material) =>
                row(shape.map(([x, y]) => [sign > 0 ? width - x : x, y]), material);
            for (let i = 0; i < 4; i++) half(rectangle(1 + i % 2, 2 + Math.floor(i / 2), 1, 1), 'trim');
            half(rectangle(3, 3, 1, 1), 'rim');
            for (let i = 0; i < 4; i++) {
                const x = 9.25 + i * (width / 2 - 13.31) / 3;
                half([[x, 1.6], [x + .84, 2.45], [x, 3.3], [x - .84, 2.45]], 'trim');
            }
        }
        const mid = width / 2;
        for (let y = 1; y <= 4; y++) {
            for (let x = -2; x < 2; x++) row(rectangle(mid + x, y, 1, 1), 'rim');
        }
        for (let i = -1; i <= 1; i++) {
            for (let j = -1; j <= 1; j++) {
                const x = mid + .75 * (i - j), y = 3 + .75 * (i + j);
                row([[x, y - .75], [x + .75, y], [x, y + .75], [x - .75, y]], i || j ? 'trim' : 'outer');
            }
        }
    }
}

function endPanel(left: boolean, braid: boolean, rows: number, roll: () => number, tile: PlaceTile) {
    const start = 6.75;
    rowsOfGlass(0, 0, wing, 1, 'outer', roll, tile);
    rowsOfGlass(0, rows - 1, wing, 1, 'outer', roll, tile);
    rowsOfGlass(start, 1, 18, 1, 'accent', roll, tile);
    rowsOfGlass(start, 2, 18, rows - 4, 'trim', roll, tile);
    rowsOfGlass(start, rows - 2, 18, 1, 'accent', roll, tile);
    for (const side of [false, true]) {
        const apply: PlaceTile = (shape, material) => tile(shape.map(([x, y]) => [side ? wing - x : x, y]), material);
        rowsOfGlass(0, 1, 5, rows - 2, braid ? 'outer' : 'rim', roll, apply);
        for (let y = 1; y < rows - 1; y++) {
            apply(rectangle(5, y, .85, 1), 'rim');
            apply(rectangle(5.85, y, .9, 1), 'accent');
        }
        sideBand(rows, braid, apply);
    }
    inscription(left, (shape, material) =>
        tile(shape.map(([x, y]) => [start + x, rows / 2 + y - 12]), material));
}

export function canalTablet(frame: CanalTablet, design: Design, place: PlaceTile) {
    const first = canalLine(design.text);
    const second = design.line2 ? canalLine(design.line2) : undefined;
    const subtitle = !!second && design.layout === 'subtitle';
    const scale = cap / 16, small = subtitle ? 7 / 16 : scale;
    const run = Math.max(first.width * scale, second ? second.width * small : 0);
    const width = 7 * Math.ceil(Math.max(49, run + 16) / 7);
    const rows = second ? 42 : 28;
    const span = width + 2 * wing;
    const center = span / 2;
    const roll = random(6179);
    const glass = { glass: glassTile(pitch, .074) };
    const tile: PlaceTile = (shape, material) => place(shape.map(([x, y]) => [x * pitch, y * pitch]), material, 0, glass);
    surroundName(wing, width, rows, roll, tile);
    endPanel(true, frame === 'canalBraid', rows, roll, tile);
    endPanel(false, frame === 'canalBraid', rows, roll, (shape, material) =>
        tile(shape.map(([x, y]) => [x + wing + width, y]), material));
    placeLine(first, center, subtitle ? 15 : 14, scale, tile);
    if (second) placeLine(second, center, 28, small, tile);
    return { width: span * pitch, height: rows * pitch, inset: 0 };
}
