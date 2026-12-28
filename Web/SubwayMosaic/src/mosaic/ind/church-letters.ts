import { letterCuts } from '../ind-cuts.ts';

// In the E passage the U in PAULS is four pieces wide, the one
// in CHURCH only three. The final H loses the same column. Keep
// one whole stem on either side of the counters in both widths.
// https://www.nycsubway.org/perl/show?760
// https://www.nycsubway.org/perl/show?813
export function churchLetter(key: string, previous: string | undefined, next: string | undefined) {
    const { box, turn, glyph } = letterCuts();
    switch (key) {
        case ' ': return glyph(previous === 'T' ? 4 : 3);
        case 'T':
            box(0, 0, 3, 1);
            box(1, 1, 1, 5);
            return glyph(3);
        case 'P': case 'R':
            box(0, 0, 1, 6);
            for (const y of [0, 3]) box(1, y, 1.64, 1);
            turn(1, [2.64, 0, 2.64, 1], [3.54, .28, 2.9, 1.09], [4, 1.07, 3, 1.35],
                [4, 2, 3, 2], [4, 2.92, 3, 2.67], [3.52, 3.69, 2.89, 2.91], [2.64, 4, 2.64, 3]);
            if (key === 'R') {
                turn(1, [1.38, 4, 2.64, 4], [2.06, 5, 3.32, 5], [2.74, 6, 4, 6]);
            }
            return glyph(4);
        case 'U': {
            const w = next === 'R' ? 3 : 4;
            for (const x of [0, w - 1]) box(x, 0, 1, 4.64);
            turn(1, [0, 4.64, 1, 4.64], [.28, 5.52, 1.13, 4.9], [1.16, 6, 1.35, 5],
                [w - 1.16, 6, w - 1.35, 5], [w - .28, 5.52, w - 1.13, 4.9], [w, 4.64, w - 1, 4.64]);
            return glyph(w);
        }
        case 'L':
            box(0, 0, 1, 6);
            box(1, 5, 2, 1);
            return glyph(3);
        case 'C':
            box(0, 1.19, 1, 3.62);
            for (const lower of [false, true]) {
                const y = (v: number) => lower ? 6 - v : v;
                turn(1, [0, y(1.19), 1, y(1.35)], [.42, y(.31), 1.13, y(1.09)],
                    [1.22, y(0), 1.39, y(1)], [2, y(0), 2, y(1)], [2.78, y(0), 2.61, y(1)],
                    [3.58, y(.31), 2.87, y(1.09)], [4, y(1.19), 3, y(1.35)], [4, y(2), 3, y(2)]);
            }
            return glyph(4);
        case 'H': {
            const w = !next || next === ' ' ? 3 : 4;
            for (const x of [0, w - 1]) box(x, 0, 1, 6);
            box(1, 2.34, w - 2, 1);
            return glyph(w);
        }
    }
}
