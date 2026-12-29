import type { Glyph } from '../../rendering/geometry.ts';
import { classicGlyph, letterCourses } from '../classic.ts';

// On the Wall Street tablet, two courses follow the diagonals of
// the W. Its right stroke extends over the left foot of a narrow A.
// https://commons.wikimedia.org/wiki/File:Wall_Street_Mosaic_Tile_002.jpg
export function lexingtonGlyph(key: string, seed: number): Glyph {
    const { face, outline, course, curve } = letterCourses(key, 1, seed);
    let width;
    switch (key) {
        case ' ':
            width = 12.8;
            break;
        case 'W':
            // At the two feet and at the central point each strip
            // tapers to half its width. A joint runs down the middle.
            course([[0, 0, 2.52, 0], [2.68, 10.37, 5.2, 10.37], [4.13, 16, 5.2, 16]], true);
            course([[5.2, 16, 6.26, 16], [5.2, 10.37, 7.84, 10.37], [6.93, 5, 9.22, 5], [8.36, 0, 9.22, 0]], true);
            course([[9.22, 0, 10.21, 0], [9.22, 5, 11.57, 5], [10.68, 10.37, 13.19, 10.37], [12.07, 16, 13.19, 16]], true);
            course([[13.19, 16, 14.21, 16], [13.19, 10.37, 15.72, 10.37], [15.88, 0, 18.45, 0]], true);
            width = 18.45;
            break;
        case 'A':
            course([[0, 16, 2.48, 16], [2.59, 5.47, 4.96, 5.47], [3.98, 0, 4.96, 0]], true);
            course([[9.9, 16, 7.42, 16], [7.31, 5.47, 4.96, 5.47], [5.94, 0, 4.96, 0]], true);
            course([[3.8, 10.42, 3.24, 12.78], [6.11, 10.42, 6.72, 12.78]], true);
            width = 9.9;
            break;
        case 'L':
            course([[0, 0, 2.38, 0], [0, 16, 2.38, 16]], true);
            course([[2.38, 13.72, 2.38, 16], [9.13, 13.72, 9.13, 16]], true);
            width = 9.13;
            break;
        case 'S':
            curve([9.24, 1.83, 7.77, 3.61],
                [[6.32, -1.64, 5.7, 1.32], [.65, -.12, 3.01, 2.17], [.65, 4.05, 3.01, 4.05]],
                [[.65, 8.38, 3.01, 6.64], [7.16, 8.9, 9.68, 6.74], [7.16, 11.69, 9.68, 11.69]],
                [[7.16, 14.36, 9.68, 15.82], [3.44, 14.08, 4.04, 18.16], [1.54, 11.87, 0, 13.68]]);
            width = 9.68;
            break;
        case 'T':
            course([[0, 0, 0, 2.27], [11.14, 0, 11.14, 2.27]], true);
            course([[4.36, 2.27, 6.78, 2.27], [4.36, 16, 6.78, 16]], true);
            width = 11.14;
            break;
        default: return classicGlyph(key, true, seed);
    }
    return { face, outline, width };
}
