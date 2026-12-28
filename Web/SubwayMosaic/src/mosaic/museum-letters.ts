import { rectangle, type PlaceTile, type Point } from '../rendering/geometry.ts';
import type { Design } from './design.ts';
import { inlay, letterCuts } from './ind-cuts.ts';
import { stairLine } from './ind-stairs.ts';
import { diagonalCuts, indGlyph, type Cut } from './ind.ts';
import { surround } from './surround.ts';

// At 81 St both lines use two-piece stems and an eleven-piece capital.
// The turns are fans cut across the stroke, including the bowls of the 8.
// https://commons.wikimedia.org/wiki/File:81st_Street-Museum_of_Natural_History_station_mosaic,_New_York_City,_November_2024.jpg
function capital(key: string, previous: string) {
    const { face, box, stroke, glyph } = letterCuts();

    function diagonal(start: Cut, end: Cut) {
        const { steps, cut } = diagonalCuts(start, end);
        stroke(steps, 2, t => {
            const [x, y, u, v] = cut(t);
            return [[x, y], [u, v]];
        });
    }

    function arc(cx: number, cy: number, rx: number, ry: number, from: number, to: number) {
        const steps = Math.round((rx + ry + .4) * Math.PI * Math.abs(to - from) / 360);
        const cut = (t: number): [Point, Point] => {
            const a = (from + (to - from) * t) * Math.PI / 180;
            const point = (inset: number): Point => [cx + (rx - inset) * Math.cos(a), cy + (ry - inset) * Math.sin(a)];
            return [point(0), point(2)];
        };
        stroke(steps, 2, cut);
        return [cut(0), cut(1)];
    }

    if (key.length === 2) {
        const suffix = stairLine(key);
        for (const { x, glyph } of suffix.letters) {
            for (const shape of glyph.face) face.push(shape.map(([u, v]) => [(x + u) * 9 / suffix.width, v * .9]));
        }
        box(0, 6.4, 9, 1.6);
        return glyph(9);
    }

    switch (key) {
        case '8':
            arc(4, 2.75, 3.25, 2.75, 0, 360);
            arc(4, 7.55, 4, 3.45, 0, 360);
            return glyph(8);
        case '1': case 'I':
            box(0, 0, 2, 11);
            return glyph(2);
        case 'S': {
            // Join the fans at their tangent. The upper bowl is tighter
            // than the lower one and the cut ends face opposite corners.
            const [, [a, b]] = arc(3.45, 2.82, 2.9, 2.82, -41, -228);
            const [[c, d]] = arc(3.55, 7.68, 3.45, 3.32, -48, 139);
            const between = ([x, y]: Point, [u, v]: Point, t: number): Point =>
                [x + t * (u - x), y + t * (v - y)];
            stroke(4, 2, t => [between(a, d, t), between(b, c, t)]);
            return glyph(7);
        }
        case 'T':
            box(0, 0, 8, 2);
            box(3, 2, 2, 9);
            return glyph(8);
        case 'M':
            box(0, 0, 2, 11);
            box(8, 0, 2, 11);
            for (const side of [-1, 1]) {
                const x = 5 + side * 3;
                diagonal([x, 0, x, 4.3], [5, 7.25, 5 + side * .67, 11]);
            }
            face.push([[4.33, 11], [5, 7.25], [5.67, 11]]);
            return glyph(10);
        case 'U': {
            const w = previous === 'T' ? 8 : 7;
            box(0, 0, 2, 7.5);
            box(w - 2, 0, 2, 7.5);
            arc(w / 2, 7.5, w / 2, 3.5, 0, 180);
            return glyph(w);
        }
        case 'E': case 'F': case 'L': {
            const w = key === 'L' ? 8 : 7;
            box(0, 0, 2, 11);
            if (key !== 'L') {
                box(2, 0, w - 2, 2);
                box(2, 4, 4, 2);
            }
            if (key !== 'F') box(2, 9, w - 2, 2);
            return glyph(w);
        }
        case '0': case 'O':
            arc(3.5, 3.5, 3.5, 3.5, 180, 360);
            box(0, 3.5, 2, 4);
            box(5, 3.5, 2, 4);
            arc(3.5, 7.5, 3.5, 3.5, 0, 180);
            return glyph(7);
        case 'N':
            box(0, 0, 2, 11);
            box(6, 0, 2, 11);
            diagonal([2, 0, 2, 4.1], [6, 6.9, 6, 11]);
            return glyph(8);
        case 'A': case 'V': {
            const flip = (y: number) => key === 'V' ? 11 - y : y;
            for (const s of [-1, 1]) {
                diagonal([5 + s * .62, flip(0), 5, flip(3.6)], [5 + s * 5, flip(11), 5 + s * 2.74, flip(11)]);
            }
            face.push([[4.38, flip(0)], [5.62, flip(0)], [5, flip(3.6)]]);
            if (key === 'A') box(3.48, 6.7, 3.04, 2);
            return glyph(10);
        }
        case 'P': case 'R':
            box(0, 0, 2, 11);
            box(2, 0, 2.5, 2);
            box(2, 5, 2.5, 2);
            arc(4.5, 3.5, 3.5, 3.5, -90, 90);
            if (key === 'R') diagonal([2.3, 7, 4.8, 7], [5.7, 11, 8.15, 11]);
            return glyph(8);
        case 'H':
            box(0, 0, 2, 11);
            box(5, 0, 2, 11);
            box(2, 4, 3, 2);
            return glyph(7);
        case 'Y':
            diagonal([0, 0, 2.36, 0], [3.5, 5.7, 4.5, 3.86]);
            diagonal([9, 0, 6.64, 0], [5.5, 5.7, 4.5, 3.86]);
            face.push([[3.5, 5.7], [4.5, 3.86], [5.5, 5.7]]);
            box(3.5, 5.7, 2, 5.3);
            return glyph(9);
        case '.':
            box(0, 9, 2, 2);
            return glyph(2);
        case '-': case '·':
            box(0, 5, 3, 1.55);
            return glyph(3);
        case ' ':
            return glyph(previous.length === 2 ? 4 : previous === 'L' ? 5 : 8);
        default: {
            // Continue the alphabet with the IND forms at this cap height.
            const other = indGlyph(key, 0, 'tablet');
            for (const shape of other.face) face.push(shape.map(([x, y]) => [x * 11 / 16, y * 11 / 16]));
            return glyph(other.width * 11 / 16);
        }
    }
}

function gap(left: string, right: string) {
    if (!left || left === ' ' || right === ' ') return 0;
    if (right === '.' && left === 'T') return -1;
    if (left === '-' || left === '·' || left + right === '81') return 3;
    if (left + right === 'AT') return -2.25;
    if (left + right === 'RA') return .82;
    if (left + right === 'RY') return -1;
    if (['MU', 'US', 'SE', 'UM', 'OF', 'UR', 'HI', 'IS', 'OR'].includes(left + right) || right === '.') return 2;
    return 1;
}

export function museumLine(text: string) {
    const keys = text.match(/(?<=\d)(?:ST|ND|RD|TH)\b|./g) ?? [];
    let width = 0;
    const letters = keys.map((key, i) => {
        const previous = keys[i - 1] ?? '';
        const x = width + gap(previous, key);
        const glyph = capital(key, previous);
        width = x + glyph.width;
        return { key, x, glyph };
    });
    return { letters, width };
}

export function museumTablet(design: Design, pitch: number, tile: PlaceTile) {
    const first = museumLine(design.text);
    const second = design.line2 && museumLine(design.line2);
    const lower = design.layout === 'subtitle' ? .75 : 1;
    // Two lines of glass, including a single row of black squares
    // around the edge, fit in seven courses of white wall tile.
    const rows = second ? 30 : 16;
    const unit = (second ? 7 : 4) * pitch / (rows + 8);
    const cols = Math.ceil(Math.max(first.width, second ? second.width * lower : 0)) + 11;
    const inset = 4 * unit;
    const width = Math.round((cols + 8) * unit / pitch) * pitch - 2 * inset;
    const height = rows * unit;
    const step = width / cols;
    surround(width, height, 0, inset, inset, 'outer', tile);
    for (let j = 0; j < rows; j++) {
        for (let i = 0; i < cols; i++) tile(rectangle(i * step, j * unit, step, unit), 'field');
    }
    const draw = inlay(cols, 1, (shape, color) => tile(shape.map(([x, y]) => [x * step, y * unit]), color));
    draw(first, second ? 2 : 2.5);
    if (second) draw(second, 16 + 5.5 * (1 - lower), lower);
    return { width, height, inset, glass: { pitch: unit, variation: .22 } };
}
