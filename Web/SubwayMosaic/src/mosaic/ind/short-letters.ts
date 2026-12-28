import type { Point } from '../../rendering/geometry.ts';
import { letterCuts } from '../ind-cuts.ts';

// Meet at the peak with two small trapezoids. The crossbar also
// stops at the inside edges of the legs so the brush can reach it.
export function apex(width: number, rows: 4 | 5 | 6) {
    const { face, glyph, turn } = letterCuts();
    const half = width / 2;
    const cap = rows === 4 ? .45 : .38;
    const eye = rows === 4 ? 1.08 : rows === 5 ? 1.53 : 1.84;
    const outside = (y: number) => cap + (half - cap) * y / rows;
    const inside = (y: number) => (half - 1.08) * (y - eye) / (rows - eye);
    const bar = rows - 2;
    for (const side of [-1, 1]) {
        const x = (d: number) => half + side * d;
        const center = (y: number): Point => [half, y];
        const outer = (y: number): Point => [x(outside(y)), y];
        const inner = (y: number): Point => [x(inside(y)), y];
        if (rows === 4) {
            face.push([center(0), outer(0), outer(.71), center(eye)]);
            turn(1, [...outer(.71), ...center(eye)], [...outer(1.61), ...inner(2)],
                [...outer(2.57), ...inner(3)], [...outer(4), ...inner(4)]);
        } else if (rows === 5) {
            face.push([center(0), outer(0), outer(.79), center(1)]);
            turn(1, [...outer(.79), ...center(1)], [...outer(1.36), ...center(eye)],
                [...outer(2.08), ...inner(2.37)], [...outer(2.62), ...inner(3)],
                [...outer(3.61), ...inner(4)], [...outer(4.61), ...inner(5)]);
            face.push([outer(4.61), outer(5), inner(5)]);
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

// Both the small AND on a mezzanine sign and the ND at Woodhaven
// fit four courses. Keep the stems a full piece wide.
export function fourRowLetter(key: 'N' | 'D' | 'R') {
    const { box, glyph, turn, face } = letterCuts();
    box(0, 0, 1, 4);
    if (key === 'N') {
        box(2, 0, 1, 4);
        face.push([[1, 0], [1.4, .8], [1, 1]]);
        turn(1, [1.4, .8, 1, 1], [1.8, 1.6, 1, 2], [2, 2, 1.2, 2.4], [2, 3, 1.6, 3.2]);
        face.push([[2, 3], [2, 4], [1.6, 3.2]]);
    } else if (key === 'R') {
        for (const y of [0, 2]) box(1, y, .63, 1);
        turn(1, [1.63, 0, 1.63, 1], [2.54, .31, 1.9, 1.14], [2.89, 1.5, 2, 1.5],
            [2.52, 2.61, 1.88, 1.87], [1.63, 3, 1.63, 2]);
        face.push([[1.28, 3], [1.63, 3], [1.66, 3.52]]);
        turn(1, [1.66, 3.52, 1.63, 3], [2.01, 4, 2.52, 2.61]);
        face.push([[2.01, 4], [2.52, 2.61], [3, 4]]);
    } else {
        for (const y of [0, 3]) box(1, y, .63, 1);
        turn(1, [1.63, 0, 1.63, 1], [2.35, .29, 1.86, 1.21],
            [3, 1.15, 2, 1.63], [3, 2, 2, 2], [3, 2.77, 2, 2.37],
            [2.35, 3.71, 1.86, 2.79], [1.63, 4, 1.63, 3]);
    }
    return glyph(3);
}

function raisedS() {
    const { box, face, turn } = letterCuts();
    box(1.18, 0, 1.52, .56);
    box(0, 2, .99, 1);
    face.push([[.99, 2], [1.64, 2], [1.79, 2.44], [1.52, 3], [.99, 3]]);
    // Each pair goes from the outer edge of the upper turn
    // to the inside one, then changes sides at the waist.
    turn(1, [.25, 0, 1.18, 0], [.2, .46, 1.18, .56], [.36, 1.07, 1.32, .76],
        [1, 1.6, 2, 1.01], [1.53, 1.86, 2.35, 1.31], [1.64, 2, 2.62, 1.72],
        [1.79, 2.44, 2.82, 2.13], [1.52, 3, 2.64, 3]);
    return face;
}

// Raised street numbers at Court Square and 21 St leave an entire
// course blank above the rule. Both lines at Woodhaven leave half.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_21st_Street-Van_Alst_Mosaic.jpg
export function exitSuffix(key: 'ST' | 'ND' | 'RD' | 'TH', line: 'street' | 5 | 6) {
    const { box, glyph, face } = letterCuts();
    const rise = line === 6 ? 4 : 3;
    const width = key === 'ST' ? 6 : 7;
    box(0, line === 'street' ? 4 : rise + .5, width, 1);
    if (key === 'ST' || key === 'TH') {
        const t = key === 'ST' ? 3 : 0;
        box(t, 0, 3, 1);
        box(t + 1, 1, 1, rise - 1);
        if (key === 'ST') {
            for (const piece of raisedS()) face.push(piece.map(([x, y]) => [x, y * (rise / 3)]));
        } else {
            for (const x of [4, 6]) box(x, 0, 1, rise);
            box(5, rise / 2 - .5, 1, 1);
        }
    } else {
        for (const ch of [key === 'ND' ? 'N' : 'R', 'D'] as const) {
            const offset = ch === 'D' ? 4 : 0;
            for (const piece of fourRowLetter(ch).face) {
                face.push(piece.map(([x, y]) => [x + offset, y * rise / 4]));
            }
        }
    }
    return glyph(width);
}
