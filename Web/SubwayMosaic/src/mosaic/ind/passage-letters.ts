import { curve, rectangle, type Polygon } from '../../rendering/geometry.ts';
import { churchLetter } from './church-letters.ts';
import type { PassageSetting } from './frames.ts';
import { compactLetter } from './compact-letters.ts';
import { gridLetter } from '../ind.ts';
import { ordinalKeys } from '../design.ts';
import { letterCuts } from '../ind-cuts.ts';
import { stairGlyph } from '../ind-stairs.ts';

// 33rd Street has a narrow double bend in the 3 and a three-piece-high
// RD above a single rule. The full-height lettering takes six rows.
// https://commons.wikimedia.org/wiki/File:33rd_Street_Directional_Mosaic.jpg
function street(key: string) {
    const { box, face, glyph, turn } = letterCuts();
    switch (key) {
        case '3':
            turn(1, [.4, .55, .91, 1.27], [1.18, .17, 1.54, 1.06], [2.1, 0, 2.05, .97],
                [3.04, .28, 2.62, 1.12], [3.48, .78, 2.77, 1.33], [3.67, 1.41, 2.78, 1.48],
                [3.48, 2.17, 2.79, 1.8], [2.9, 2.74, 2.37, 1.94], [2.25, 3, 2.19, 2.04]);
            turn(1, [2.25, 3, 2.9, 2.74], [2.84, 3.56, 3.6, 2.98], [3.03, 3.95, 3.96, 3.68],
                [3, 4.41, 3.96, 4.69], [2.62, 4.87, 3.35, 5.43], [2.3, 5, 2.59, 5.93],
                [1.87, 5.05, 1.75, 6], [1.34, 4.91, .86, 5.82], [.7, 4.51, .08, 5.25]);
            return glyph(4);
        case 'RD':
            box(0, 0, 1, 3);
            box(1, 0, .78, 1);
            turn(1, [1.78, 0, 1.78, 1], [2.55, .36, 1.94, 1.1], [2.95, 1, 2.05, 1.24],
                [2.96, 1.71, 2.02, 1.42], [2.61, 2.33, 1.84, 1.58], [1.91, 2.64, 1.72, 1.68]);
            face.push([[1, 1.68], [1.72, 1.68], [1.91, 2.64], [1, 2.64]],
                [[1.91, 2.64], [2.61, 2.33], [3, 3], [2.03, 3]]);
            box(4, 0, 1, 3);
            for (const y of [0, 2]) box(5, y, .78, 1);
            turn(1, [5.78, 0, 5.78, 1], [6.54, .4, 6, 1.23], [7, 1.14, 6.08, 1.44],
                [6.95, 1.91, 6.04, 1.7], [6.55, 2.55, 5.97, 1.86], [5.78, 3, 5.78, 2]);
            box(0, 4, 7, 1);
            return glyph(7);
        case 'T':
            box(0, 0, 5, 1);
            box(2, 1, 1, 5);
            return glyph(5);
        case 'S':
            turn(1, [3.24, .58, 2.76, 1.38], [2.42, .21, 2.24, 1.12], [1.53, 0, 1.59, 1],
                [.71, .24, 1.22, 1.15], [.11, .93, 1, 1.41], [.03, 1.64, 1.04, 1.65],
                [.3, 2.42, 1.32, 2], [.91, 2.96, 1.7, 2.22], [1.69, 3.37, 2.43, 2.49],
                [2.51, 3.64, 3.04, 2.87], [2.88, 4.15, 3.66, 3.37], [2.85, 4.57, 3.94, 4.43],
                [2.52, 4.9, 3.5, 5.4], [1.88, 5, 2.5, 5.93], [1.16, 4.92, 1.48, 6],
                [.42, 4.56, .01, 5.57]);
            return glyph(4);
        case ' ': return glyph(3);
        default: return compactLetter(key, 6) ?? stairGlyph(key);
    }
}

// The grid continues through the Garden inscription. The O is a
// circle cut across the same five courses as M, without radial joints.
// https://commons.wikimedia.org/wiki/File:Madison_Square_Garden_Directional_Mosaic_Tile.jpg
function garden(key: string): { width: number; face: Polygon[] } {
    switch (key) {
        case 'M': return { width: 5, face: [[
            [0, 0], [1, 0], [2.5, 1.94], [4, 0], [5, 0], [5, 5],
            [4, 5], [4, 1.65], [2.5, 3.56], [1, 1.65], [1, 5], [0, 5],
        ]] };
        case 'A': return { width: 6, face: [
            [[1.33, 3], [2.52, 0], [3.48, 0], [4.67, 3], [3.55, 3], [3, 1.47], [2.45, 3]],
            [[.54, 5], [1.33, 3], [4.67, 3], [5.46, 5], [4.33, 5], [3.92, 4], [2.08, 4], [1.67, 5]],
        ] };
        case 'D': return { width: 4, face: [rectangle(0, 0, 1, 5), [
            [1, 0], ...curve(1.52, 0, 4.82, 0, 4.82, 5, 1.52, 5), [1, 5],
            [1, 4], ...curve(1.52, 4, 3.48, 4, 3.48, 1, 1.52, 1), [1, 1],
        ]] };
        case 'E': return { width: 4, face: [
            rectangle(0, 0, 1, 5), rectangle(1, 0, 3, 1), rectangle(1, 2, 2, 1), rectangle(1, 4, 3, 1),
        ] };
        case 'I': return { width: 1, face: [rectangle(0, 0, 1, 5)] };
        case 'N': return { width: 4, face: [[
            [0, 0], [1, 0], [3, 3.13], [3, 0], [4, 0], [4, 5],
            [3, 5], [1, 1.87], [1, 5], [0, 5],
        ]] };
        case 'G': case 'O': case 'Q': {
            const bowl: Polygon = [
                ...curve(.05, 2, .3, .82, 1.2, 0, 2.5, 0), ...curve(2.5, 0, 3.8, 0, 4.7, .82, 4.95, 2),
                ...curve(3.92, 2, 3.72, 1.4, 3.18, 1, 2.5, 1), ...curve(2.5, 1, 1.82, 1, 1.28, 1.4, 1.08, 2),
            ];
            const upper: Polygon = key === 'G' ? [
                ...curve(.05, 2, .3, .82, 1.2, 0, 2.5, 0), ...curve(2.5, 0, 3.31, 0, 4, .32, 4.52, 1),
                [3.75, 1.64], ...curve(3.75, 1.64, 2.96, .53, 1.45, .88, 1.08, 2),
            ] : bowl;
            const right: Polygon = key === 'G' ? [[3, 2.25], [5, 2.25], [4.95, 3], [3, 3]]
                : [[3.92, 2], [4.95, 2], [4.95, 3], [3.92, 3]];
            // The spur is part of the cut. Laying it over the O would
            // leave an extra diagonal joint right through the white glass.
            const lower: Polygon = key === 'Q' ? [
                ...curve(.05, 3, .3, 4.18, 1.2, 5, 2.5, 5),
                ...curve(2.5, 5, 3, 5, 3.43, 4.91, 3.87, 4.64),
                [4.17, 5], [5, 5], ...curve(4.43, 4.19, 4.72, 3.82, 4.88, 3.45, 4.95, 3),
                [3.92, 3], [3.82, 3.28], [3.58, 3], [2.52, 3], [3.22, 3.92],
                ...curve(3.22, 3.92, 2.25, 4.18, 1.34, 3.86, 1.08, 3),
            ] : bowl.map(([x, y]) => [x, 5 - y]);
            return { width: 5, face: [upper, lower, [[.05, 2], [1.08, 2], [1.08, 3], [.05, 3]], right] };
        }
        case 'R': return { width: 4, face: [rectangle(0, 0, 1, 5), [
            [1, 0], ...curve(2.34, 0, 4.34, 0, 4.34, 3, 2.34, 3),
            [1, 3], [1, 2], ...curve(2.34, 2, 3, 2, 3, 1, 2.34, 1), [1, 1],
        ], [[1.66, 3], [2.81, 2.96], [4, 5], [2.86, 5]]] };
        case 'S': return { width: 3, face: [[
            ...curve(2.95, .76, 2.03, -.78, -.72, .2, .24, 2.04),
            ...curve(.24, 2.04, .56, 2.63, 2.44, 3.37, 1.78, 3.88),
            ...curve(1.78, 3.88, 1.48, 4.17, 1.04, 3.86, .86, 3.52),
            [.01, 4.05], ...curve(.01, 4.05, .93, 5.87, 3.48, 4.79, 2.85, 3.04),
            ...curve(2.85, 3.04, 2.53, 2.31, .61, 1.62, 1.19, 1.09),
            ...curve(1.19, 1.09, 1.48, .82, 1.9, 1.08, 2.1, 1.44),
        ]] };
        case 'U': return { width: 4, face: [[
            [0, 0], ...curve(0, 3, 0, 5.66, 4, 5.66, 4, 3), [4, 0],
            [3, 0], ...curve(3, 3, 3, 4.33, 1, 4.33, 1, 3), [1, 0],
        ]] };
        case ' ': return { width: 4, face: [] };
        default: return compactLetter(key, 'grid') ?? gridLetter(key, 5);
    }
}

function gap(a: string, b: string, setting: PassageSetting) {
    const split = setting === 'garden';
    if (setting === 'church' && (a + b === 'PA' || a + b === 'AU')) return 0;
    if (!a || a === ' ' || b === ' ') return 0;
    if (!split && (b === '.' || a + b === 'ST')) return 0;
    if (split && ['MA', 'AD', 'GA', 'AR', 'UA'].includes(a + b)) return 0;
    return 1;
}

// Total clearance in columns, split between the two ends of each line.
export const gardenClearance = { upper: 12, shaft: 28 };

export function passageLine(text: string, setting: PassageSetting) {
    const split = setting === 'garden';
    const keys = ordinalKeys(text);
    let width = 0;
    const letters = keys.map((key, i) => {
        const x = width + gap(keys[i - 1], key, setting);
        const glyph = split ? garden(key)
            : setting === 'church' ? churchLetter(key, keys[i - 1], keys[i + 1]) ?? street(key)
                : street(key);
        width = x + glyph.width;
        return { key, x, glyph };
    });
    // The shaft needs room on both sides of the second line. Allow
    // the upper line to take more of the name when balancing the words.
    return { letters, width, target: (width + (split ? gardenClearance.shaft - gardenClearance.upper : 0)) / 2 };
}
