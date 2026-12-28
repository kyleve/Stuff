import type { Point } from '../../rendering/geometry.ts';
import { ordinalKeys } from '../design.ts';
import { letterCuts } from '../ind-cuts.ts';
import { stairGlyph } from '../ind-stairs.ts';
import { compactLetter } from './compact-letters.ts';
import type { Cut } from './letter-tools.ts';
import { apex, fourRowLetter } from './short-letters.ts';

// Allow two clear joints between the street and the eighteen-piece arrow.
export const inlineRoom = 20;

// Both rows use one-piece stems. In the five-course line the Q has
// a small spur below the baseline and the R turns a course earlier.
// https://www.flickr.com/photos/paul_lowry/54163796303/
// https://forgotten-ny.com/2024/03/ind-directional-sign/
export function inlineLetter(key: string, h: 5 | 6) {
    const { box, glyph, turn, face, stroke } = letterCuts();
    const mid = h / 2;
    switch (key) {
        case 'TH': case 'ND': {
            const rise = h - 2;
            box(0, rise + .5, 7, 1);
            if (key === 'TH') {
                box(0, 0, 3, 1);
                box(1, 1, 1, rise - 1);
                for (const x of [4, 6]) box(x, 0, 1, rise);
                box(5, rise / 2 - .5, 1, 1);
            } else {
                for (const ch of ['N', 'D'] as const) {
                    const offset = ch === 'D' ? 4 : 0;
                    for (const piece of fourRowLetter(ch).face) {
                        face.push(piece.map(([x, y]) => [x + offset, y * rise / 4]));
                    }
                }
            }
            return glyph(7);
        }
        case '2':
            if (h === 5) break;
            turn(1, [.27, .7, .96, 1.44], [1.25, .12, 1.51, 1.11], [2.22, 0, 2.15, 1.01],
                [3.19, .26, 2.68, 1.18], [3.71, .97, 2.89, 1.53], [3.93, 1.89, 2.92, 1.86],
                [3.68, 2.83, 2.76, 2.32], [3.13, 3.47, 2.32, 2.78], [2.26, 4.08, 1.57, 3.28],
                [1.63, 4.57, .82, 3.9], [1.32, 5, .28, 5]);
            box(.28, 5, 3.52, 1);
            return glyph(4);
        case '6': case '9': {
            if (h === 5) break;
            // The tail bends around the bowl, leaving the long side of
            // the figure curved even where it meets the second row.
            turn(1, [0, 3.59, 1, 3.65], [.035, 2.73, 1.04, 2.85], [.23, 1.7, 1.14, 2.29],
                [.68, .82, 1.53, 1.43], [1.5, .17, 1.96, 1.09], [2.63, .01, 2.48, 1.02], [3.68, .41, 3.11, 1.32]);
            turn(1, [0, 3.59, 1, 3.65], [.2, 4.73, 1.18, 4.49], [.89, 5.68, 1.56, 4.9], [2, 6, 2, 5]);
            stroke(7, 1, t => {
                const angle = (.5 - t) * Math.PI;
                const point = (r: number): Point => [2 + r * Math.cos(angle), 4 + r * Math.sin(angle)];
                return [point(2), point(1)];
            });
            turn(1, [2, 2, 2, 3], [1.45, 2.08, 1.52, 3.14], [1.14, 2.29, 1.2, 3.42], [1.04, 2.85, 1, 3.65]);
            if (key === '6') return glyph(4);
            return { width: 4, face: face.map(shape => shape.map(([x, y]): Point => [4 - x, 6 - y])) };
        }
        case 'S': {
            const start: Cut[] = [[3.78, .66, 3.1, 1.41], [2.99, .15, 2.56, 1.08],
                [2.01, 0, 2.08, 1], [1.09, .28, 1.73, 1.13], [.59, mid * .38, 1.52, mid * .52],
                [.55, mid * .65, 1.54, mid * .59], [.94, mid * .91, 1.87, mid * .76],
                [1.66, mid + .38, 2.34, mid - .38]];
            const end = start.map(([x, y, u, v]): Cut => [4 - u, h - v, 4 - x, h - y]).reverse();
            turn(1, ...start, ...end.slice(1));
            return glyph(4);
        }
        case 'O': case '0': case 'Q': {
            for (const x of [0, 3]) box(x, 2, 1, h - 4);
            for (const side of [-1, 1]) {
                const at = (angle: number, radius: number): Point => [
                    2 + radius * Math.cos(angle), mid + side * (mid - 2 + radius * Math.sin(angle)),
                ];
                stroke(9, 1, t => [at(t * Math.PI, 2), at(t * Math.PI, 1)]);
            }
            if (key === 'Q') face.push([[1.26, h - .15], [1.66, h - .03], [2.34, h - .03],
                [2.74, h - .15], [2.3, h + .58], [1.73, h + .58]]);
            return glyph(4);
        }
        case 'D':
            box(0, 0, 1, h);
            for (const y of [0, h - 1]) box(1, y, 1.25, 1);
            for (const side of [-1, 1]) {
                const y = (t: number) => mid + side * t;
                turn(1, [2.25, y(mid), 2.25, y(mid - 1)], [3.13, y(mid - .18), 2.63, y(mid - 1.12)],
                    [3.8, y(mid - .8), 2.94, y(mid - 1.44)], [4, y(mid - 1.61), 3, y(mid - 1.79)], [4, mid, 3, mid]);
            }
            return glyph(4);
        case 'R':
            box(0, 0, 1, h);
            for (const y of [0, h - 3]) box(1, y, 1.35, 1);
            turn(1, [2.35, 0, 2.35, 1], [3.28, .18, 2.74, 1.1],
                [3.86, .78, 3, 1.35], [4, h - 3.65, 3, h - 3.58],
                [3.59, h - 2.56, 2.78, h - 3.14], [2.35, h - 2, 2.35, h - 3]);
            turn(1, [1.38, h - 2, 2.35, h - 2], [2.27, h - 1, 3.41, h - 1.54], [3.14, h, 4.31, h]);
            return glyph(4.31);
        case 'E': case 'F':
            box(0, 0, 1, h);
            box(1, 0, 3, 1);
            box(1, mid - .5, 2, 1);
            if (key === 'E') box(1, h - 1, 3, 1);
            return glyph(4);
        case 'H':
            for (const x of [0, 3]) box(x, 0, 1, h);
            box(1, mid - .5, 2, 1);
            return glyph(4);
        case 'T':
            box(0, 0, 4, 1);
            box(1.5, 1, 1, h - 1);
            return glyph(4);
        case 'I': case '1': case 'L':
            box(0, 0, 1, h);
            if (key === 'L') box(1, h - 1, 3, 1);
            return glyph(key === 'L' ? 4 : 1);
        case 'A': return apex(5, h);
        case 'V':
            for (const side of [-1, 1]) {
                const x = (d: number) => 2.5 + side * d;
                stroke(h, 1, t => [[x(2.5 - 2.19 * t), h * t], [x(1.42 * (1 - t)), (h - 1.72) * t]]);
            }
            face.push([[2.19, h], [2.5, h - 1.72], [2.81, h]]);
            return glyph(5);
        case '.': box(0, h - 1, 1, 1); return glyph(1);
        case '-': box(0, mid - .5, 3, 1); return glyph(3);
    }
    const compact = compactLetter(key, h);
    if (compact) return compact;
    if (h === 6) return stairGlyph(key);
    const { width, face: cuts } = stairGlyph(key);
    return { width, face: cuts.map(piece => piece.map(([x, y]): Point => [x, h * y / 6])) };
}

function gap(a: string, b: string) {
    if (a === ' ' || b === ' ' || a === 'T' && b === '.') return 0;
    switch (a + b) {
        case 'AV': case 'LV': return -1;
        case 'RT': return .2;
        case 'ST': case 'VE': case '.-': case 'EE': case 'EN': case 'SI': case 'BL': return .5;
        case 'E.': return .75;
        case '92': case '2ND': return .5;
        default: return a === '-' ? 2.5 : 1;
    }
}

export function inlineLine(text: string, rows: 5 | 6) {
    let width = 0;
    const keys = ordinalKeys(text);
    const letters = keys.map((key, i) => {
        const previous = keys[i - 1];
        if (i) width += gap(previous, key);
        const x = width;
        const glyph = key === ' ' ? { width: previous === 'TH' ? 2 : 4, face: [] } : inlineLetter(key, rows);
        width += glyph.width;
        return { key, x, glyph };
    });
    return { width, letters };
}
