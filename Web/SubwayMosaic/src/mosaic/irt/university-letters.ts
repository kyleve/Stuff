import type { Glyph } from '../../rendering/geometry.ts';
import { classicGlyph, letterCourses } from '../classic.ts';

// The two rows on Broadway use wide, nearly circular capitals.
// Joint lines follow the bowls. Only the far tip of the middle bar
// projects beyond the upright of E.
// https://commons.wikimedia.org/wiki/File:116th_Street–Columbia_University_station_name_mosaic_tablet_in_April_2024.jpg
export function universityGlyph(key: string, seed: number): Glyph {
    const { face, outline, curve, course } = letterCourses(key, 4 / 3, seed);
    const upright = (x: number, end = 16) => course([[x, 0, x + 2.63, 0], [x, end, x + 2.63, end]], true);
    const bar = (y: number, end: number) => course([[2.63, y, 2.63, y + 2.6], [end, y, end, y + 2.6]], true);
    let width;
    switch (key) {
        case ' ':
            width = 7.54;
            break;
        case 'C':
            curve([13.14, 2.22, 11.24, 4.08],
                [[8.89, -2.56, 8.67, 1.17], [0, -.08, 2.61, 2.16], [0, 8, 2.61, 8]],
                [[0, 16.18, 2.61, 13.87], [9.37, 18.73, 8.74, 14.9], [13.34, 13.47, 11.33, 11.75]]);
            width = 13.34;
            break;
        case 'O':
            curve([0, 8, 2.64, 8],
                [[0, 3.48, 2.64, 4.9], [3.21, -.15, 4.64, 2.42], [7.11, -.15, 7.11, 2.42]],
                [[11.02, -.15, 9.58, 2.42], [14.25, 3.49, 11.61, 4.9], [14.25, 8, 11.61, 8]],
                [[14.25, 12.52, 11.61, 11.1], [11.02, 16.16, 9.58, 13.58], [7.11, 16.16, 7.11, 13.58]],
                [[3.21, 16.16, 4.64, 13.58], [0, 12.52, 2.64, 11.1], [0, 8, 2.64, 8]]);
            width = 14.25;
            break;
        case 'L':
        case 'E':
            upright(0);
            bar(13.4, 11.41);
            if (key === 'E') {
                bar(0, 11.41);
                bar(6.7, 6.51);
            }
            width = 11.41;
            break;
        case 'U':
            upright(0, 9.78);
            upright(10.43, 9.78);
            curve([13.06, 9.78, 10.43, 9.78],
                [[13.06, 18.24, 10.43, 14.81], [0, 18.24, 2.63, 14.81], [0, 9.78, 2.63, 9.78]]);
            width = 13.06;
            break;
        case 'M':
            upright(0);
            upright(11.21);
            course([[2.63, 0, 2.63, 6.36], [6.92, 9.17, 6.92, 15.75], [11.21, 0, 11.21, 6.36]], true);
            width = 13.84;
            break;
        case 'B':
        case 'R':
            upright(0);
            curve([2.63, 0, 2.63, 2.57],
                [[7.74, 0, 7.62, 2.57], [12.24, -.48, 9.59, 2.24], [12.24, 4.7, 9.59, 4.7]],
                [[12.24, 9.63, 9.59, 6.74], [7.74, 9.32, 7.62, 6.74], [2.63, 9.32, 2.63, 6.74]]);
            if (key === 'B') {
                curve([2.63, 6.74, 2.63, 9.32],
                    [[8.64, 6.74, 7.79, 9.32], [13.35, 6.51, 10.72, 8.96], [13.35, 11.31, 10.72, 11.31]],
                    [[13.35, 16.43, 10.72, 13.68], [8.51, 16, 7.79, 13.44], [2.63, 16, 2.63, 13.44]]);
                width = 13.35;
            } else {
                curve([5.66, 9.32, 8.89, 8.73],
                    [[10.19, 9.32, 12.51, 9.52], [7.58, 15.42, 10.22, 12.66], [13.37, 16, 13.7, 13.38]]);
                width = 13.7;
            }
            break;
        case 'I':
            upright(0);
            width = 2.63;
            break;
        case 'A':
            course([[0, 16, 2.88, 16], [5.62, 3.39, 8.6, 3.39], [7.13, 0, 8.6, 0]], true);
            course([[8.6, 0, 10.08, 0], [8.6, 3.39, 11.59, 3.39], [14.33, 16, 17.21, 16]], true);
            course([[5.87, 9.39, 4.7, 12.01], [11.32, 9.39, 12.5, 12.01]], true);
            width = 17.21;
            break;
        case 'N':
            upright(0);
            upright(10.42);
            course([[2.63, 0, 2.63, 4.91], [10.42, 11.09, 10.42, 16]], true);
            width = 13.05;
            break;
        case 'V':
            course([[0, 0, 2.93, 0], [4.38, 12, 7.43, 12], [5.83, 16, 7.43, 16]], true);
            course([[7.43, 16, 8.94, 16], [7.43, 12, 10.43, 12], [11.97, 0, 14.88, 0]], true);
            width = 14.88;
            break;
        case 'S':
            curve([12.82, 1.94, 11.13, 3.96],
                [[8.03, -1.85, 7.76, 1.46], [.62, -.4, 3.29, 2.39], [.62, 4.24, 3.29, 4.24]],
                [[.62, 10.32, 3.29, 7.71], [10.78, 7.95, 13.46, 5.49], [10.78, 11.46, 13.46, 11.46]],
                [[10.78, 14.08, 13.46, 16.64], [5.27, 14.4, 5.29, 18.04], [1.82, 11.13, 0, 13.05]]);
            width = 13.46;
            break;
        case 'T':
            course([[0, 0, 0, 2.57], [12.91, 0, 12.91, 2.57]], true);
            course([[5.12, 2.57, 7.75, 2.57], [5.12, 16, 7.75, 16]], true);
            width = 12.91;
            break;
        case 'Y':
            course([[0, 0, 3.15, 0], [5.95, 9.12, 7.27, 6.3]], true);
            course([[7.27, 6.3, 8.58, 9.12], [11.43, 0, 14.56, 0]], true);
            face.push([[5.95, 9.12], [7.27, 6.3], [8.58, 9.12]]);
            course([[5.95, 9.12, 8.58, 9.12], [5.95, 16, 8.58, 16]], true);
            width = 14.56;
            break;
        default: return classicGlyph(key, true, seed);
    }
    return { face, outline, width };
}
