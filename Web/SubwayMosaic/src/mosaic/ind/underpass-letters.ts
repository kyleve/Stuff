import type { Point } from '../../rendering/geometry.ts';
import { letterCuts } from '../ind-cuts.ts';
import { apex } from './short-letters.ts';

// At the Spring Street underpass the rounded letters narrow slightly.
// Count the short straight sections between the two fans of wedges.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_19_-_Uptown_Trains.jpg
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_28_-_Downtown_Trains.jpg
export function underpassCapital(key: string) {
    const { box, glyph, stroke, turn, face } = letterCuts();
    switch (key) {
        case 'A': return apex(4.7, 6);
        case 'T':
            box(0, 0, 3.84, 1);
            box(1.42, 1, 1, 5);
            return glyph(3.84);
        case 'O': case 'U': case 'D': {
            if (key === 'D') {
                box(0, 0, 1, 6);
                for (const y of [0, 5]) box(1, y, 1, 1);
            } else box(0, key === 'U' ? 0 : 1.68, 1, key === 'U' ? 4.32 : 2.64);
            box(2.78, key === 'U' ? 0 : 1.68, 1, key === 'U' ? 4.32 : 2.64);
            for (const side of [-1, 1]) {
                if (key === 'U' && side === -1) continue;
                const half = key === 'D';
                const center = half ? 2 : 1.89;
                const at = (t: number, inset: number): Point => {
                    const angle = t * Math.PI * (half ? .5 : 1);
                    return [center + (3.78 - center - inset) * Math.cos(angle),
                        3 + side * (1.32 + (1.68 - inset) * Math.sin(angle))];
                };
                stroke(half ? 4 : 9, 1, t => [at(t, 0), at(t, 1)]);
            }
            return glyph(3.78);
        }
        case 'P': case 'R':
            box(0, 0, 1, 6);
            for (const y of [0, 3]) box(1, y, 1.22, 1);
            turn(1, [2.22, 0, 2.22, 1], [3.02, .22, 2.57, 1.11], [3.62, 1.04, 2.79, 1.62],
                [3.78, 2, 2.78, 2], [3.62, 2.92, 2.78, 2.42],
                [3, 3.73, 2.57, 2.87], [2.22, 4, 2.22, 3]);
            if (key === 'P') return glyph(3.78);
            turn(1, [1.38, 4, 2.22, 4], [1.94, 4.84, 2.89, 4.25],
                [2.49, 5.56, 3.5, 5.07], [2.89, 6, 4.11, 6]);
            return glyph(4.11);
        case 'N':
            for (const x of [0, 2.76]) box(x, 0, 1, 6);
            face.push([[1, 0], [1.4, .88], [1, 1.08]]);
            turn(1, [1.4, .88, 1, 1.08], [1.83, 1.8, 1, 2.17], [2.3, 2.81, 1.46, 3.19],
                [2.76, 3.83, 1.93, 4.2], [2.76, 4.92, 2.36, 5.12]);
            face.push([[2.36, 5.12], [2.76, 4.92], [2.76, 6]]);
            return glyph(3.76);
        case 'S':
            turn(1, [3.17, .67, 2.43, 1.46], [2.33, .12, 2.07, 1.07],
                [1.36, 0, 1.55, 1], [.51, .41, 1.27, 1.14], [.15, 1.14, 1.16, 1.41],
                [.28, 2.03, 1.35, 1.89], [.84, 2.82, 1.98, 2.54],
                [1.47, 3.43, 2.62, 3.16], [2.08, 4.06, 3.15, 3.94],
                [2.22, 4.53, 3.2, 4.86], [2.04, 4.88, 2.81, 5.61],
                [1.64, 5, 1.91, 6], [1.09, 4.89, .9, 5.84], [.61, 4.52, .02, 5.33]);
            return glyph(3.2);
    }
}

export function underpassGap(pair: string) {
    switch (pair) {
        case 'UP': case 'IN': return .95;
        case 'DO': return .71;
        case 'TO': return .23;
        case 'RA': case 'NT': return .36;
        case 'WN': return .26;
        case 'OW': return .3;
        case 'TR': return .42;
        case 'PT': case 'AI': case 'NS': return .5;
    }
}
