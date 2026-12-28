import type { Point } from '../../rendering/geometry.ts';
import { ordinalKeys } from '../design.ts';
import { letterCuts } from '../ind-cuts.ts';
import { stairGlyph } from '../ind-stairs.ts';
import { compactLetter } from './compact-letters.ts';

// Meet at the peak with two small trapezoids. The crossbar also
// stops at the inside edges of the legs so the brush can reach it.
function apex(width: number, rows: 4 | 6) {
    const { face, glyph, turn } = letterCuts();
    const top = rows === 4 ? 1 : 0;
    const half = width / 2;
    const cap = rows === 4 ? .45 : .38;
    const eye = rows === 4 ? 1.08 : 1.84;
    const outside = (y: number) => cap + (half - cap) * y / rows;
    const inside = (y: number) => (half - 1.08) * (y - eye) / (rows - eye);
    const bar = rows - 2;
    for (const side of [-1, 1]) {
        const x = (d: number) => half + side * d;
        const center = (y: number): Point => [half, y + top];
        const outer = (y: number): Point => [x(outside(y)), y + top];
        const inner = (y: number): Point => [x(inside(y)), y + top];
        if (rows === 4) {
            face.push([center(0), outer(0), outer(.71), center(eye)]);
            turn(1, [...outer(.71), ...center(eye)], [...outer(1.61), ...inner(2)],
                [...outer(2.57), ...inner(3)], [...outer(4), ...inner(4)]);
        } else {
            face.push([center(0), outer(0), outer(.85), center(1.08)]);
            turn(1, [...outer(.85), ...center(1.08)], [...outer(1.54), ...center(eye)],
                [...outer(2.53), ...inner(2.91)], [...outer(3.57), ...inner(4)],
                [...outer(4.58), ...inner(5)], [...outer(5.53), ...inner(6)]);
            face.push([outer(5.53), outer(6), inner(6)]);
        }
        face.push([center(bar), inner(bar), inner(bar + 1), center(bar + 1)]);
    }
    return glyph(width);
}

// On both the 65 St landing and the Nassau Av crossover AND is four
// pieces high. Each stroke is still one piece wide. Scaling a normal
// capital would narrow the stems and put a grout joint inside each one.
// https://commons.wikimedia.org/wiki/File:Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-2.jpg
// https://commons.wikimedia.org/wiki/File:Long_Island_City_%26_Jamaica_Directional_Tile.JPG
function conjunction(key: string, narrow: boolean) {
    const { box, glyph, turn, face } = letterCuts();
    switch (key) {
        case 'A': return apex(narrow ? 4 : 4.5, 4);
        case 'N':
            box(0, 1, 1, 4);
            box(2, 1, 1, 4);
            face.push([[1, 1], [1.4, 1.8], [1, 2]]);
            turn(1, [1.4, 1.8, 1, 2], [1.8, 2.6, 1, 3], [2, 3, 1.2, 3.4], [2, 4, 1.6, 4.2]);
            face.push([[2, 4], [2, 5], [1.6, 4.2]]);
            return glyph(3);
        case 'D':
            box(0, 1, 1, 4);
            for (const y of [1, 4]) box(1, y, .63, 1);
            turn(1, [1.63, 1, 1.63, 2], [2.35, 1.29, 1.86, 2.21],
                [3, 2.15, 2, 2.63], [3, 3, 2, 3], [3, 3.77, 2, 3.37],
                [2.35, 4.71, 1.86, 3.79], [1.63, 5, 1.63, 4]);
            return glyph(3);
    }
    throw new Error('Expected the four-row letters of AND');
}

// A repeated six-course alphabet. The lower bowl of the B takes an
// extra row. The R has a diagonal leg that swings out under the O.
// https://commons.wikimedia.org/wiki/File:Brooklyn_Directional_Tile.JPG
function capital(key: string, narrow: boolean) {
    const { box, glyph, turn, face } = letterCuts();
    switch (key) {
        case 'A': return apex(narrow ? 4 : 5, 6);
        case 'B':
            box(0, 0, 1, 6);
            for (const y of [0, 2, 5]) box(1, y, 1.42, 1);
            turn(1, [2.42, 0, 2.42, 1], [3.11, .08, 2.65, 1.05], [3.65, .49, 2.89, 1.28],
                [3.88, 1.15, 2.93, 1.52], [3.75, 1.88, 2.8, 1.86], [3.28, 2.34, 2.42, 2]);
            face.push([[2.42, 2], [3.28, 2.34], [3.15, 2.98], [2.42, 3]]);
            turn(1, [3.28, 2.34, 3.15, 2.98], [3.89, 2.92, 3, 3.44], [4, 3.94, 3, 3.94],
                [3.91, 5.09, 3, 4.5], [3.22, 5.83, 2.79, 4.87], [2.42, 6, 2.42, 5]);
            face.push([[2.42, 3], [3.15, 2.98], [3, 3.44]]);
            return glyph(4);
        case 'R':
            box(0, 0, 1, 6);
            for (const y of [0, 3]) box(1, y, 1.39, 1);
            turn(1, [2.39, 0, 2.39, 1], [3.31, .29, 2.69, 1.22],
                [3.94, 1.11, 3, 1.59], [4, 2, 3, 2], [3.9, 2.93, 3, 2.43],
                [3.28, 3.74, 2.69, 2.76], [2.39, 4, 2.39, 3]);
            turn(1, [1.53, 4, 2.39, 4], [2.22, 4.65, 3.28, 3.74],
                [3.01, 5.42, 4.08, 4.77], [3.61, 6, 5, 6]);
            return glyph(5);
        case 'M':
            box(0, 0, 1, 6);
            box(4, 0, 1, 6);
            for (const side of [-1, 1]) {
                const x = (d: number) => 2.5 + side * d;
                face.push([[x(1.5), 0], [x(1.12), .97], [x(1.5), 1.1]]);
                turn(1, [x(1.12), .97, x(1.5), 1.1], [x(.75), 1.94, x(1.5), 2.29],
                    [x(.38), 2.92, x(1.13), 3.2], [2.5, 3.9, x(.75), 4.18], [2.5, 5, x(.38), 5.08]);
                face.push([[2.5, 5], [x(.38), 5.08], [2.5, 6]]);
            }
            return glyph(5);
        case 'N':
            for (const x of [0, 3]) box(x, 0, 1, 6);
            face.push([[1, 0], [1.43, .83], [1, 1.07]]);
            turn(1, [1.43, .83, 1, 1.07], [1.94, 1.81, 1, 2.15],
                [2.48, 2.85, 1.52, 3.15], [3, 3.85, 2.06, 4.19], [3, 4.93, 2.57, 5.17]);
            face.push([[2.57, 5.17], [3, 4.93], [3, 6]]);
            return glyph(4);
        case 'O': case '0':
            for (const x of [0, 3]) box(x, 1.5, 1, 3);
            for (const side of [-1, 1]) {
                const arc = (a: number, inset: number): Point => [
                    2 + Math.cos(a) * (2 - inset), 3 + side * (1.5 + (1.5 - inset) * Math.sin(a)),
                ];
                for (let i = 0; i < 10; i++) {
                    const a = i * Math.PI / 10, b = (i + 1) * Math.PI / 10;
                    face.push([arc(a, 0), arc(b, 0), arc(b, 1), arc(a, 1)]);
                }
            }
            return glyph(4);
        case 'H':
            for (const x of [0, 3]) box(x, 0, 1, 6);
            box(1, 2, 2, 1);
            return glyph(4);
        case 'L':
            box(0, 0, 1, 6);
            box(1, 5, 3, 1);
            return glyph(4);
        case 'K':
            box(0, 0, 1, 6);
            turn(1, [2.71, 0, 4.04, 0], [2.09, .96, 3.41, .99],
                [1.52, 1.82, 2.69, 1.97], [1, 2.55, 2.12, 2.92], [1, 4.18, 1.48, 3.63]);
            turn(1, [2.12, 2.92, 1.48, 3.63], [2.78, 3.82, 2.03, 4.28],
                [3.31, 4.47, 2.62, 5.04], [4.5, 6, 3.35, 6]);
            return glyph(4.5);
        case 'Y':
            for (const side of [-1, 1]) {
                const x = (d: number) => 2.5 + side * d;
                turn(1, [x(2.5), 0, x(1.39), 0], [x(1.93), .98, x(.92), .85],
                    [x(1.23), 2.06, x(.41), 1.68], [x(.5), 3.12, 2.5, 2.28]);
            }
            face.push([[2, 3.12], [2.5, 2.28], [3, 3.12]]);
            box(2, 3.12, 1, 2.88);
            return glyph(5);
        case 'J':
            box(3, 0, 1, 4);
            turn(1, [4, 4, 3, 4], [3.8, 5, 2.88, 4.42], [3.02, 5.75, 2.49, 4.85],
                [2, 6, 2, 5], [.91, 5.76, 1.55, 4.84], [.21, 5.06, 1.14, 4.52], [0, 4, 1, 4]);
            return glyph(4);
        default: return compactLetter(key, 6) ?? stairGlyph(key);
    }
}

function space(a: string, b: string) {
    switch (a + b) {
        case 'LY': case 'TA': case 'AY': return -1;
        case 'AT': case 'AW': case 'WA': return -.5;
        case 'JA': return -.25;
        case 'RO': case 'YN': case 'TY': return 0;
        case 'OC': case 'KA': case 'MA': case 'AN': case 'HA': case 'TT': case 'KL': case 'AM': case 'AI': case 'CA': return .5;
        default: return 1;
    }
}

export function transferLine(text: string, narrow = false) {
    const letters = [];
    let width = 0;
    let previous = '';
    for (const word of text.split(' ')) {
        const small = word === 'AND';
        if (previous) {
            const gap = small || previous === 'AND' ? 2 : 3;
            letters.push({ key: ' ', x: width, glyph: { width: gap, face: [] } });
            width += gap;
        }
        const keys = ordinalKeys(word);
        for (const [i, key] of keys.entries()) {
            const glyph = small ? conjunction(key, narrow) : capital(key, narrow);
            if (i) width += small ? key === 'N' ? .5 : 1 : space(keys[i - 1], key);
            letters.push({ key, x: width, glyph });
            width += glyph.width;
        }
        previous = word;
    }
    return { width, letters };
}
