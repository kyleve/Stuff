import type { Glyph } from '../../rendering/geometry.ts';
import type { IrtGlass } from '../design.ts';
import { classicGlyph, letterCourses } from '../classic.ts';

// On the Wall Street tablet, two courses follow the diagonals of
// the W. Its right stroke extends over the left foot of a narrow A.
// https://commons.wikimedia.org/wiki/File:Wall_Street_Mosaic_Tile_002.jpg
export function lexingtonGlyph(key: string, seed: number, style: Exclude<IrtGlass, 'columbusVine'>): Glyph {
    const spring = style !== 'wallVine';
    const { face, outline, course, curve } = letterCourses(key, 1, seed);
    let width;
    switch (key) {
        case ' ':
            width = spring ? 12.38 : 12.8;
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
        // The bowl of the R is shallower than the P. A hooked leg
        // curls away from it, ending short of the baseline.
        // https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_007.jpg
        case 'P':
        case 'R':
            course([[0, 0, 2.24, 0], [0, 16, 2.24, 16]], true);
            if (key === 'P') {
                curve([2.24, 0, 2.24, 2.28],
                    [[6.57, 0, 5.55, 2.28], [10.08, .07, 7.79, 2.28], [10.08, 4.67, 7.79, 4.67]],
                    [[10.08, 9.31, 7.79, 7.04], [6.36, 9.31, 6.04, 7.04], [2.24, 9.31, 2.24, 7.04]]);
                width = 10.08;
            } else {
                curve([2.24, 0, 2.24, 2.21],
                    [[6.16, 0, 5.69, 2.21], [9.85, -.09, 7.53, 2.24], [9.85, 4.32, 7.53, 4.32]],
                    [[9.85, 8.61, 7.53, 6.38], [6.21, 8.61, 5.84, 6.38], [2.24, 8.61, 2.24, 6.38]]);
                curve([3.98, 8.6, 6.73, 8.02],
                    [[7.87, 8.6, 9.78, 8.83], [6.16, 16, 8.02, 13.61], [10.79, 16, 10.79, 13.61]]);
                width = 10.79;
            }
            break;
        case 'I':
            course([[0, 0, 2.32, 0], [0, 16, 2.32, 16]], true);
            width = 2.32;
            break;
        case 'N':
            course([[0, 0, 2.29, 0], [0, 16, 2.29, 16]], true);
            course([[2.29, 0, 2.29, 4.83], [8.04, 11.17, 8.04, 16]], true);
            course([[8.04, 0, 10.34, 0], [8.04, 16, 10.34, 16]], true);
            width = 10.34;
            break;
        case 'G':
            curve([11.2, 3.17, 9.16, 4.35],
                [[8.72, -2.5, 7.74, .53], [0, -1.42, 2.3, 1.48], [0, 8, 2.3, 8]],
                [[0, 18.9, 2.3, 15.47], [11.56, 18.86, 8.54, 15.47], [11.56, 7.91, 9.12, 10.13]]);
            course([[6.08, 7.91, 6.08, 10.13], [11.56, 7.91, 9.12, 10.13]], true);
            width = 11.56;
            break;
        case 'S':
            if (spring) {
                curve([10.35, 2.06, 8.69, 3.57],
                    [[7.39, -1.76, 6.47, 1.06], [.92, -.1, 3.23, 2.21], [.92, 4.08, 3.23, 4.08]],
                    [[.92, 8.78, 3.23, 6.69], [9.03, 8.23, 11.46, 6.28], [9.03, 11.37, 11.46, 11.37]],
                    [[9.03, 14.46, 11.46, 16.22], [4.78, 14.99, 4.64, 18.34], [1.92, 11.23, 0, 12.65]]);
                width = 11.46;
                break;
            }
            curve([9.24, 1.83, 7.77, 3.61],
                [[6.32, -1.64, 5.7, 1.32], [.65, -.12, 3.01, 2.17], [.65, 4.05, 3.01, 4.05]],
                [[.65, 8.38, 3.01, 6.64], [7.16, 8.9, 9.68, 6.74], [7.16, 11.69, 9.68, 11.69]],
                [[7.16, 14.36, 9.68, 15.82], [3.44, 14.08, 4.04, 18.16], [1.54, 11.87, 0, 13.68]]);
            width = 9.68;
            break;
        case 'T': {
            width = spring ? 9.23 : 11.14;
            const center = width / 2;
            course([[0, 0, 0, 2.27], [width, 0, width, 2.27]], true);
            course([[center - 1.21, 2.27, center + 1.21, 2.27], [center - 1.21, 16, center + 1.21, 16]], true);
            break;
        }
        default: return classicGlyph(key, true, seed);
    }
    return { face, outline, width };
}
