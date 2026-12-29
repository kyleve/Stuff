import { letterCuts } from '../ind-cuts.ts';

// The M stops above the baseline, the T spans five pieces and the
// narrow bowls of BROOKLYN turn on clipped corners at this staircase.
// https://www.nycsubway.org/perl/show?130079
// https://www.nycsubway.org/perl/show?130080
export function steinwayCapital(key: string) {
    const { box, turn, face, glyph } = letterCuts();
    switch (key) {
        case 'M':
            for (const side of [-1, 1]) {
                const x = (u: number) => 2.5 + u * side;
                box(side < 0 ? 0 : 4, 0, 1, 6);
                face.push([[x(1.5), 0], [x(.99), .89], [x(1.5), 1.07]]);
                turn(1, [x(.99), .89, x(1.5), 1.07], [x(.49), 1.78, x(1.5), 1.96],
                    [2.5, 2.65, x(.98), 2.83], [2.5, 3.64, x(.45), 3.71]);
                face.push([[2.5, 3.64], [x(.45), 3.71], [2.5, 4.47]]);
            }
            return glyph(5);
        case 'T':
            box(0, 0, 5, 1);
            box(2, 1, 1, 5);
            return glyph(5);
        case 'R':
            box(0, 0, 1, 6);
            for (const y of [0, 3]) box(1, y, 1.45, 1);
            turn(1, [2.45, 0, 2.45, 1], [3.38, .37, 2.84, 1.25], [3.95, 1.15, 3, 1.67],
                [4, 2, 3, 2], [3.88, 2.93, 2.96, 2.46], [3.23, 3.69, 2.76, 2.78], [2.45, 4, 2.45, 3]);
            turn(1, [1.35, 4, 2.45, 4], [2.09, 5, 3.24, 4.96], [2.8, 6, 4, 6]);
            return glyph(4);
        case 'C': case 'O': case '0':
            box(0, 1.35, 1, 3.3);
            if (key !== 'C') box(3, 1.35, 1, 3.3);
            for (const side of [-1, 1]) {
                const y = (v: number) => 3 + v * side;
                box(1.23, side < 0 ? 0 : 5, 1.54, 1);
                for (const edge of [-1, 1]) {
                    const x = (u: number) => 2 + u * edge;
                    turn(1, [x(.77), y(3), x(.77), y(2)], [x(1.45), y(2.82), x(.92), y(1.87)],
                        [x(2), y(2.14), x(1), y(1.65)]);
                    if (edge < 0 || key !== 'C') face.push([[x(2), y(2.14)], [x(2), y(1.65)], [x(1), y(1.65)]]);
                }
            }
            return glyph(4);
        case 'K':
            box(0, 0, 1, 6);
            turn(1, [2.78, 0, 4, 0], [2.21, .95, 3.42, .96],
                [1.63, 1.91, 2.84, 1.92], [1, 2.93, 2.32, 2.77], [1, 4.64, 1.6, 3.75]);
            turn(1, [2.32, 2.77, 1.6, 3.75], [2.85, 3.81, 1.98, 4.51],
                [3.43, 4.91, 2.37, 5.26], [4, 6, 2.76, 6]);
            return glyph(4);
    }
}

export function steinwayGap(pair: string, stacked: boolean) {
    switch (pair) {
        case 'MA': return stacked ? 0 : 1;
        case 'AT': return -1.5;
        case 'TA': case 'LY': return -1;
        case 'AN': case 'TT': case 'KL': case 'JA': case 'AM': case 'CA': return 0;
        case 'HA': return .5;
        default: return 1;
    }
}
