import type { Glyph } from '../../rendering/geometry.ts';
import { classicGlyph, letterCourses } from '../classic.ts';

// The condensed C and O have straight sides. The diagonals of
// the M only meet halfway down the twelve-course capital.
// https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg
export function circleGlyph(key: string, seed: number): Glyph {
    const { face, outline, course, curve } = letterCourses(key, 4 / 3, seed);
    const upright = (x: number, end = 16, y = 0) => course([[x, y, x + 2.65, y], [x, end, x + 2.65, end]], true);
    const bar = (y: number, w: number) => course([[2.65, y, 2.65, y + 2.65], [w, y, w, y + 2.65]], true);
    let width;
    switch (key) {
        case ' ':
            width = 6.6;
            break;
        case 'I':
            upright(0);
            width = 2.65;
            break;
        case 'L':
        case 'E':
            upright(0);
            bar(13.35, 9.96);
            if (key === 'E') {
                bar(0, 9.96);
                bar(6.73, 6.34);
            }
            width = 9.96;
            break;
        case 'C':
            curve([10.39, 2.8, 8.24, 4.47],
                [[9.1, -1.6, 7.43, 1.3], [0, -1.46, 2.68, 1.78], [0, 6.62, 2.68, 6.63]]);
            upright(0, 9.38, 6.62);
            curve([0, 9.38, 2.68, 9.38],
                [[0, 17.34, 2.68, 14.3], [8.13, 17.71, 7.24, 14.66], [10.67, 12.81, 8.25, 11.6]]);
            width = 10.67;
            break;
        case 'O':
            curve([0, 6.43, 2.65, 6.43],
                [[0, 2.35, 2.65, 4.12], [1.96, -.18, 3.66, 2.5], [5.27, -.18, 5.27, 2.5]],
                [[8.58, -.18, 6.88, 2.5], [10.54, 2.35, 7.89, 4.12], [10.54, 6.43, 7.89, 6.43]]);
            upright(0, 9.69, 6.43);
            upright(7.89, 9.69, 6.43);
            curve([10.54, 9.69, 7.89, 9.69],
                [[10.54, 13.65, 7.89, 11.88], [8.58, 16.16, 6.88, 13.5], [5.27, 16.16, 5.27, 13.5]],
                [[1.96, 16.16, 3.66, 13.5], [0, 13.65, 2.65, 11.88], [0, 9.69, 2.65, 9.69]]);
            width = 10.54;
            break;
        case 'U':
            upright(0, 10.66);
            upright(7.99, 10.66);
            curve([10.64, 10.66, 7.99, 10.66],
                [[10.64, 17.96, 7.99, 14.33], [0, 17.96, 2.65, 14.33], [0, 10.66, 2.65, 10.66]]);
            width = 10.64;
            break;
        case 'M':
            upright(0);
            upright(7.26);
            course([[2.65, 0, 2.65, 4.83], [4.96, 5.24, 4.96, 8.08], [7.26, 0, 7.26, 4.83]], true);
            width = 9.91;
            break;
        case 'B':
        case 'P':
        case 'R':
            upright(0);
            curve([2.65, 0, 2.65, 2.29],
                [[6.54, 0, 5.27, 2.29], [8.76, .62, 6.07, 3.02], [8.76, 3.92, 6.07, 3.92]],
                [[8.76, 7.19, 6.07, 5.31], [6.4, 8.23, 5.13, 5.82], [2.65, 8.23, 2.65, 5.82]]);
            if (key === 'B') {
                curve([2.65, 5.82, 2.65, 8.23],
                    [[6.66, 5.82, 5.05, 8.23], [10.18, 6.85, 7.56, 9.15], [10.18, 10.98, 7.56, 10.98]],
                    [[10.18, 15.12, 7.56, 12.98], [6.57, 16, 4.98, 13.61], [2.65, 16, 2.65, 13.61]]);
            } else if (key === 'R') {
                curve([3.5, 8.17, 6.25, 7.17],
                    [[6.87, 8.17, 8.94, 7.67], [4.5, 16, 8.07, 13.36], [9.79, 16, 9.79, 13.36]]);
            }
            width = key === 'B' ? 10.18 : key === 'P' ? 8.76 : 9.79;
            break;
        case 'S':
            curve([9.52, 1.95, 7.91, 4.08],
                [[6.46, -1.45, 5.91, 1.87], [.55, -.55, 3.24, 2.21], [.55, 4.15, 3.24, 4.15]],
                [[.55, 8.81, 3.24, 6.48], [7.54, 8.63, 10.18, 6.47], [7.54, 11.53, 10.18, 11.53]],
                [[7.54, 14.52, 10.18, 16.95], [3.42, 13.71, 3.35, 17.53], [1.95, 11.15, 0, 12.96]]);
            width = 10.18;
            break;
        default: return classicGlyph(key, true, seed);
    }
    return { face, outline, width };
}
