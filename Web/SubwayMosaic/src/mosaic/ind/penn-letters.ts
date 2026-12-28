import { pairedCuts } from '../ind-cuts.ts';
import { compactLetter } from './compact-letters.ts';

// Penn shares the two sizes of the Amsterdam Avenue alphabet. Its
// raised TH is heavier and the smaller N still takes two full rows
// of glass across the diagonal.
// https://commons.wikimedia.org/wiki/File:34th_Street_Penn_Station_Mosaic_Tile_007.jpg
export function pennCapital(key: string, height: 9 | 12) {
    const { box, diagonal, arc, glyph, join, face, turn } = pairedCuts();
    if (key === 'S') {
        const tall = height === 12;
        const [, upper] = tall ? arc(4.67, 3, 3.64, 3, -37, -223) : arc(3.77, 2.44, 3.05, 2.44, -42, -232);
        const [lower] = tall ? arc(3.58, 8.73, 4.23, 3.27, -47, 145) : arc(2.8, 6.2, 3.8, 2.8, -53, 139);
        join(tall ? 5 : 4, upper, lower);
        return glyph(tall ? 8 : 6.5);
    }
    if (key === 'N') {
        box(0, 0, 2, height);
        box(5, 0, 2, height);
        diagonal([2, 0, 2, 4], [5, height - 4, 5, height]);
        return glyph(7);
    }
    if (height === 12) {
        switch (key) {
            case '3':
                // The upper and lower runs share the cut at the waist.
                // Two overlapping semicircles would bury a paintable piece.
                // https://commons.wikimedia.org/wiki/File:34th_Street_Penn_Station_Mosaic_Tile.jpg
                turn(2, [.76, 1.06, 1.86, 2.59], [1.54, .58, 2.44, 2.29], [2.51, .22, 2.96, 2.08],
                    [3.53, .04, 3.48, 1.94], [4.48, 0, 4.06, 1.92], [5.49, .23, 4.65, 1.97],
                    [6.46, .58, 5.09, 2.13], [7.26, 1.27, 5.36, 2.36], [7.68, 2.1, 5.55, 2.74],
                    [7.8, 3.13, 5.57, 3.24], [7.47, 4.08, 5.38, 3.65],
                    [6.92, 4.91, 5.12, 3.98], [6.1, 5.66, 4.78, 4.18]);
                face.push(
                    [[3.46, 4.54], [4.1, 4.45], [4.42, 5.3], [3.53, 5.47]],
                    [[4.1, 4.45], [4.78, 4.18], [5.44, 4.92], [4.42, 5.3]],
                    [[4.42, 5.3], [5.44, 4.92], [6.1, 5.66], [5.65, 6.04]],
                    [[3.53, 5.47], [4.42, 5.3], [4.41, 6.09], [3.59, 5.95]],
                    [[4.42, 5.3], [5.65, 6.04], [5.2, 6.42], [4.41, 6.09]],
                );
                turn(2, [6.1, 5.66, 5.2, 6.42], [6.92, 4.91, 5.87, 6.88], [7.65, 5.86, 6.22, 7.38],
                    [8.09, 6.83, 6.37, 7.93], [8.31, 7.8, 6.43, 8.53], [8.29, 8.88, 6.21, 9.02],
                    [7.94, 9.79, 5.98, 9.36], [7.31, 10.58, 5.6, 9.64], [6.49, 11.23, 5.23, 9.83],
                    [5.61, 11.65, 4.81, 9.96], [4.74, 11.85, 4.36, 10.03], [3.78, 12, 3.79, 10.04],
                    [2.77, 11.9, 3.12, 9.96], [1.84, 11.61, 2.45, 9.77], [.94, 11.25, 1.75, 9.46],
                    [.06, 10.5, 1.21, 8.91]);
                return glyph(9);
            case '4':
                face.push([[6.87, 0], [8, 0], [8, 1.12], [6, 1.12]]);
                box(6, 1.12, 2, 10.88);
                box(0, 8, 6, 2);
                box(8, 8, 2, 2);
                diagonal([0, 8, 2.55, 8], [6, 1.12, 6, 3.92]);
                return glyph(10);
            case 'TH':
                box(0, 0, 6, 2);
                box(2, 2, 2, 4);
                box(7, 0, 2, 6);
                box(9, 2, 2, 2);
                box(11, 0, 2, 6);
                box(1, 7, 12, 2);
                return glyph(13);
            case 'R':
                box(0, 0, 2, 12);
                box(2, 0, 2, 2);
                box(2, 5, 2, 2);
                // The leg starts with a wedge against the outside of
                // the bowl. Its last course ends flush on the baseline.
                turn(2, [4, 0, 4, 2], [5.01, .1, 4.37, 2.08], [5.84, .59, 4.68, 2.36],
                    [6.48, 1.27, 4.9, 2.74], [6.88, 2.34, 5, 3.06], [7, 3.46, 5, 3.54],
                    [6.91, 4.55, 4.96, 4.16], [6.55, 5.52, 4.8, 4.49], [5.95, 6.17, 4.56, 4.78],
                    [5.25, 6.73, 4.33, 4.94], [4.61, 6.94, 4.14, 5], [4, 7, 4, 5]);
                face.push([[3.18, 7], [4, 7], [4.61, 6.94], [3.48, 7.48]],
                    [[3.48, 7.48], [4.61, 6.94], [5.25, 6.73]]);
                turn(2, [3.48, 7.48, 5.25, 6.73], [3.92, 8.38, 5.74, 7.61], [4.37, 9.27, 6.18, 8.5],
                    [4.86, 10.13, 6.62, 9.37], [5.29, 11, 7.06, 10.24], [5.77, 12, 7.51, 11.15]);
                face.push([[5.77, 12], [7.51, 11.15], [8, 12]]);
                return glyph(8);
        }
    } else {
        switch (key) {
            case 'A':
                // The crossbar consists of two short rows trimmed to
                // the inside edges of the sloping stems.
                face.push([[3.5, 0], [4.5, 0], [4.75, .64], [3.87, .96]],
                    [[3.5, 0], [3.87, .96], [3.2, .73]]);
                turn(1, [3.2, .73, 3.87, .96], [2.84, 1.72, 3.7, 2.05], [2.47, 2.64, 3.34, 2.98], [2.1, 3.57, 3.05, 3.86]);
                turn(1, [4.75, .64, 3.87, .96], [5.1, 1.57, 4.05, 1.94], [5.5, 2.55, 4.52, 2.91], [5.9, 3.57, 4.95, 3.86]);
                face.push([[3.87, .96], [4.05, 1.94], [3.7, 2.05]],
                    [[3.7, 2.05], [4.05, 1.94], [4.52, 2.91], [3.34, 2.98]],
                    [[3.34, 2.98], [4.52, 2.91], [4, 4.15], [3.05, 3.86]],
                    [[4.52, 2.91], [4.95, 3.86], [4, 4.15]]);
                for (const side of [-1, 1]) {
                    const x = (offset: number) => 4 + side * offset;
                    turn(2, [x(1.9), 3.57, 4, 4.15], [x(2.25), 4.48, x(.36), 5.08],
                        [x(2.61), 5.36, x(.72), 6], [x(2.97), 6.31, x(1.08), 7],
                        [x(3.35), 7.25, x(1.46), 8], [x(3.72), 8.19, x(1.83), 9]);
                    face.push([[x(3.72), 8.19], [x(4), 9], [x(1.83), 9]],
                        [[4, 6], [x(.72), 6], [x(1.08), 7], [4, 7]],
                        [[4, 7], [x(1.08), 7], [x(1.46), 8], [4, 8]]);
                }
                return glyph(8);
            case 'O':
                arc(3.5, 3.5, 3.5, 3.5, 180, 360);
                for (const x of [0, 5]) box(x, 3.5, 2, 2);
                arc(3.5, 5.5, 3.5, 3.5, 0, 180);
                return glyph(7);
            case 'E':
                box(0, 0, 2, 9);
                for (const y of [0, 7]) box(2, y, 5, 2);
                box(2, 3, 3, 2);
                return glyph(7);
            case 'T':
                box(0, 0, 8, 2);
                box(3, 2, 2, 7);
                return glyph(8);
        }
    }
    if (key === ' ') return glyph(height === 12 ? 8 : 6.5);
    return compactLetter(key, height);
}

export function pennGap(a: string, b: string, height: number) {
    if (!a || a === ' ' || b === ' ' || a === 'S' && b === 'T') return 0;
    if (a + b === 'AT' || a + b === 'TA') return -1;
    return height === 12 || a + b === 'TI' ? 1 : 2;
}
