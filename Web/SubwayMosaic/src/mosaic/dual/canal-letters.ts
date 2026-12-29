import { classicGlyph, letterCourses } from '../classic.ts';
import type { Glyph, Point } from '../../rendering/geometry.ts';

// The slim diagonals fold into triangular feet, and the T spreads
// at both ends of the crossbar. The period is a cut octagon.
// https://commons.wikimedia.org/wiki/File:Canal_Street_Mosaic_Tile.jpg
function canalGlyph(key: string, seed: number): Glyph {
    const { face, outline, course, curve } = letterCourses(key, 1.68, seed);
    const foot = (x: number, y = 16, d = -1) => {
        for (const s of [-1, 1]) {
            face.push([[x, y], [x + 3.1 * s, y], [x + 2 * s, y + d], [x, y + d]]);
            face.push([[x, y + d], [x + 2 * s, y + d], [x + s, y + d * 2], [x, y + d * 2]]);
        }
    };
    let width = 16;
    switch (key) {
        case ' ':
            width = 8;
            break;
        case 'C':
            curve([14.5, 2, 13.3, 3.23],
                [[10.24, -1.78, 10.4, .58], [0, -.67, 2.47, .15], [0, 8.14, 2.47, 8.14]],
                [[0, 18.24, 2.4, 15.53], [12.7, 18.83, 11.11, 16.6], [15.15, 12.19, 13.33, 11.24]]);
            course([[14.5, 2, 13.22, 3.23], [14.1, 4.19, 13.22, 3.47]]);
            width = 15.2;
            break;
        case 'A':
            course([[2.05, 14.44, 3.54, 14.44], [7.7, .93, 8.3, 2.7]]);
            course([[7.65, 1.02, 8.83, -.36], [12.39, 14.44, 15, 14.44]], true);
            course([[5.4, 8.99, 4.87, 10.33], [10.26, 8.99, 10.76, 10.33]]);
            foot(2.87);
            foot(13.82);
            width = 16.6;
            break;
        case 'N':
            course([[1.92, 1.13, 3.32, 1.13], [1.92, 14.8, 3.32, 14.8]]);
            course([[13.04, 1.7, 14.33, 1.7], [13.04, 14.6, 14.33, 16.36]]);
            course([[.36, 0, 3.66, 0], [2.66, 2.99, 4.89, 1.69], [12.83, 14.88, 14, 12.57],
                [14.31, 16.38, 14.31, 14.4]], true);
            foot(2.58);
            foot(13.71, 0, 1);
            width = 16.4;
            break;
        case 'L':
            course([[1.95, 1.37, 4.24, 1.37], [1.95, 14.78, 4.24, 14.78]], true);
            foot(3.1, 0, 1);
            foot(3.1);
            course([[4.59, 14.53, 5.11, 16], [10.88, 14.53, 11.63, 16], [12.4, 12.4, 13.64, 12.83]]);
            width = 13.6;
            break;
        case 'S':
            curve([10.1, 1.43, 8.89, 2.79],
                [[8.15, -.92, 6.82, .89], [.74, -.55, 3.02, 1.66], [.74, 3.99, 3.02, 3.92]],
                [[.74, 7.84, 3.02, 6.48], [8.23, 9.16, 10.36, 7.27], [8.23, 11.7, 10.36, 11.33]],
                [[8.23, 14.77, 10.31, 16.43], [3.3, 15.54, 2.81, 17.36], [1.38, 12.45, 0, 14.05]]);
            course([[9, 2.54, 10.16, 1.43], [9.55, 4.04, 10.84, 3.77]]);
            course([[0, 14.11, 1.67, 12.84], [.07, 11.21, 1.41, 11.26]]);
            width = 10.85;
            break;
        case 'T':
            course([[6.31, 1.29, 8.63, 1.29], [6.31, 14.38, 8.63, 14.38]], true);
            foot(7.47);
            course([[1.32, .21, 1.32, 1.55], [13.83, .21, 13.83, 1.55]]);
            for (const s of [-1, 1]) {
                const end = (x: number, y: number): Point => [7.5 + s * (7.5 - x), y];
                face.push([end(0, .85), end(.75, -.7), end(2.25, .22), end(2.25, 1.5), end(.44, 3.05)]);
            }
            width = 15;
            break;
        case '.': {
            const octagon = (i: number, r: number): Point => [
                1.62 + r * Math.cos((i + .5) * Math.PI / 4),
                14.15 + r * Math.sin((i + .5) * Math.PI / 4),
            ];
            for (let i = 0; i < 8; i++) {
                outline.push([octagon(i, 1.72), octagon(i + 1, 1.72), octagon(i + 1, 3.22), octagon(i, 3.22)]);
            }
            for (const i of [0, 2, 4, 6]) face.push([[1.62, 14.15], octagon(i, 1.72), octagon(i + 1, 1.72), octagon(i + 2, 1.72)]);
            width = 3.3;
            break;
        }
        default: return classicGlyph(key, false, seed);
    }
    return { width, face, outline };
}

export function canalLine(text: string) {
    let width = 0;
    const letters = Array.from(text, (key, i) => {
        const glyph = canalGlyph(key, 1931 + 43 * i);
        if (i) width += key === '.' ? .69 : text[i - 1] === ' ' || key === ' ' ? .42 : 1.63;
        const x = width;
        width += glyph.width;
        return { key, x, glyph };
    });
    return { width, letters };
}
