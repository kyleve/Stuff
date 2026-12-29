import type { Glyph } from '../../rendering/geometry.ts';
import { classicGlyph, letterCourses } from '../classic.ts';
import { serifLine } from './lettering.ts';

// The squared serifs are one cut high. Two courses turn together
// around the bowls, including the hook on the R and loop inside the Q.
// https://commons.wikimedia.org/wiki/File:Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg
function sheridanGlyph(key: string, seed: number): Glyph {
    const { face, outline, course, curve } = letterCourses(key, 1.4, seed);
    function bar(left: number, right: number, y: number) {
        course([[left, y, left, y + 1.4], [right, y, right, y + 1.4]]);
    }
    function stem(x: number) {
        course([[x + 1.29, 1.4, x + 3.71, 1.4], [x + 1.29, 14.6, x + 3.71, 14.6]], true);
        for (const y of [0, 14.6]) {
            course([[x, y, x + .39, y + 1.4], [x + 5, y, x + 4.61, y + 1.4]]);
        }
    }

    let width;
    switch (key) {
        case ' ':
            width = 7.1;
            break;
        case 'I':
            stem(0);
            width = 5;
            break;
        case 'H':
            stem(0);
            stem(10.2);
            bar(3.71, 11.49, 7.08);
            width = 15.2;
            break;
        case 'T':
            stem(4.95);
            bar(1.86, 13.04, 0);
            course([[0, 3.14, 1, 3.97], [1.86, 0, 2.36, 1.4]]);
            course([[13.04, 0, 12.54, 1.4], [14.9, 3.14, 13.9, 3.97]]);
            width = 14.9;
            break;
        case 'P':
        case 'R':
        case 'D': {
            stem(0);
            bar(3.71, 7.15, 0);
            const deep = key === 'D';
            const bottom = deep ? 16 : 8.73;
            const w = deep ? 13.92 : 12.11;
            const inside = w - 2.51;
            curve([7.15, 0, 7.15, 1.4],
                [[w - 2.22, 0, inside - 1.4, 1.4], [w, bottom * .19, inside, bottom * .23], [w, bottom / 2, inside, bottom / 2]],
                [[w, .81 * bottom, inside, bottom * .77], [w - 2.22, bottom, inside - 1.4, bottom - 1.4], [7.15, bottom, 7.15, bottom - 1.4]]);
            bar(3.71, 7.15, bottom - 1.4);
            if (key === 'R') {
                curve([5.95, 8.7, 8.38, 8.64],
                    [[8.21, 13.6, 10.28, 12.72], [9.05, 16.36, 10.93, 14.69], [11.67, 16.36, 11.84, 14.69]],
                    [[12.76, 16.36, 12.68, 14.69], [13.77, 15.29, 13.17, 14.05], [14.17, 14.41, 13.49, 13.64]]);
            }
            width = key === 'R' ? 14.2 : w;
            break;
        }
        case 'C':
            curve([14.97, 2.22, 13.64, 3.43],
                [[10.54, -1.78, 10.53, .65], [0, -.76, 2.72, .12], [0, 8.03, 2.72, 8.03]],
                [[0, 17.43, 2.72, 15.55], [11, 18.29, 11.51, 16.47], [15.19, 12.75, 13.95, 11.83]]);
            course([[13.68, 3.51, 14.97, 1.85], [14.8, 4.57, 15.31, .21]]);
            width = 15.31;
            break;
        case 'O':
        case 'Q':
            curve([7.33, -.1, 7.33, 1.32],
                [[11.47, -.1, 10.05, 1.32], [14.66, 3.35, 12.08, 4.2], [14.66, 8, 12.08, 8]],
                [[14.66, 12.65, 12.08, 11.8], [11.47, 16.1, 10.05, 14.68], [7.33, 16.1, 7.33, 14.68]],
                [[3.19, 16.1, 4.61, 14.68], [0, 12.65, 2.58, 11.8], [0, 8, 2.58, 8]],
                [[0, 3.35, 2.58, 4.2], [3.19, -.1, 4.61, 1.32], [7.33, -.1, 7.33, 1.32]]);
            if (key === 'Q') {
                curve([6.57, 15.4, 7.75, 15],
                    [[4.73, 13.44, 7.22, 14.26], [6.5, 11.97, 7.46, 13.85], [7.97, 11.97, 7.98, 13.85]],
                    [[10.98, 11.97, 9.52, 13.85], [11.85, 17.58, 12.01, 20], [15.25, 15.5, 16.09, 16.61]]);
            }
            width = key === 'Q' ? 15.08 : 14.66;
            break;
        case 'S':
            curve([10.37, 1.89, 9.32, 3.2],
                [[7.89, -1.41, 7.62, .55], [.8, -.64, 3.32, .69], [.8, 3.93, 3.32, 3.77]],
                [[.8, 8.03, 3.32, 6.04], [8.49, 9.39, 11.02, 7.44], [8.49, 11.98, 11.02, 11.66]],
                [[8.49, 15.38, 11.02, 16.94], [3.18, 15.73, 2.62, 17.83], [.97, 12.29, .26, 14.15]]);
            course([[9.28, 3.22, 10.39, 2.11], [10.3, 4.17, 10.96, .26]]);
            course([[.21, 14.36, 1.62, 13.1], [0, 16, .72, 10.91]]);
            width = 11.02;
            break;
        case 'E':
            stem(0);
            bar(3.71, 10.3, 0);
            bar(3.71, 7.75, 7.13);
            bar(3.71, 10.3, 14.6);
            course([[10.3, 0, 10.3, 1.4], [12.11, 2.57, 11.34, 3.67]]);
            course([[7.34, 5.86, 8.32, 5.4], [8.15, 9.73, 9.33, 9.3]]);
            course([[10.3, 16, 10.3, 14.6], [13.25, 13.29, 12.23, 12.31]]);
            width = 13.25;
            break;
        case 'A':
            course([[1.74, 14.93, 3.19, 14.93], [7.24, .88, 7.8, 2.54]]);
            course([[7.14, 1.19, 8.01, -.49], [12.11, 14.6, 14.63, 14.6]], true);
            bar(4.58, 10.76, 9.19);
            bar(0, 4.24, 14.6);
            bar(10.98, 15.95, 14.6);
            width = 15.95;
            break;
        case 'N':
            course([[1.58, 1.33, 2.9, 1.33], [1.58, 14.6, 2.9, 14.6]]);
            course([[11.93, 1.33, 13.24, 1.33], [11.93, 14.7, 13.24, 16.42]]);
            course([[0, 0, 3.89, 0], [2.94, 2.14, 4.87, 1.43], [12, 14.98, 13.18, 12.08],
                [13.29, 16.48, 13.29, 14.36]], true);
            bar(0, 4.53, 14.6);
            bar(10.32, 14.81, 0);
            width = 14.81;
            break;
        default: return classicGlyph(key, false, seed);
    }
    return { width, face, outline };
}

export function sheridanLine(text: string) {
    return serifLine(text, sheridanGlyph, 1.69);
}
