import { rectangle, type Glyph } from '../../rendering/geometry.ts';
import { classicGlyph, letterCourses } from '../classic.ts';

// The thin leg of the M ends in a small flared foot. Its diagonals
// meet three quarters of the way down, well above the lower serifs.
// https://commons.wikimedia.org/wiki/File:Montrose_Avenue_Mosaic_Tile_002.jpg
function glyph(key: string, seed: number): Glyph {
    const { face, outline, course, curve } = letterCourses(key, 1.14, seed);
    function foot(x: number, width: number) {
        course([[x - 1.06, 16, x, 14.89], [x + width + 1.06, 16, x + width, 14.89]]);
    }
    switch (key) {
        case 'M':
            course([[1, .32, 2.08, .32], [1, 14.89, 2.08, 14.89]]);
            foot(1, 1.08);
            course([[13, .34, 15.14, .34], [13, 14.89, 15.14, 14.89]], true);
            foot(13, 2.14);
            course([[0, 0, 3.29, 0], [2.11, 2.32, 4.5, 2.33], [7.81, 12.61, 8.54, 9.8]], true);
            course([[7.81, 12.61, 7.96, 9.8], [14.58, 0, 13.33, 0]]);
            course([[13.2, 0, 13.2, 1.1], [16.19, 0, 15.14, 1.1]]);
            return { width: 16.2, face, outline };
        case 'N':
            course([[1.21, .96, 2.34, .96], [1.21, 14.89, 2.34, 14.89]]);
            foot(1.21, 1.13);
            course([[11.79, 1, 12.92, 1], [11.79, 14.78, 12.92, 16.4]]);
            course([[10.74, 0, 11.78, 1], [14.04, 0, 12.92, 1]]);
            course([[0, 0, 3.61, 0], [2.53, 2.32, 5.18, 2.16], [12.92, 16.4, 12.91, 12.77]], true);
            return { width: 14.04, face, outline };
        case 'R':
            course([[1, 1.12, 3.17, 1.12], [1, 14.89, 3.17, 14.89]], true);
            foot(1, 2.17);
            course([[0, 0, 1, 1.12], [7, 0, 7, 1.12]]);
            curve([7, 0, 7, 1.12],
                [[10.13, 0, 8.83, 1.12], [11.71, 1.64, 9.52, 2.53], [11.71, 4.11, 9.52, 4.13]],
                [[11.71, 6.44, 9.52, 6.15], [10.16, 8.08, 8.6, 7], [6.87, 8.08, 6.87, 7]]);
            course([[3.17, 7, 3.17, 8.08], [6.87, 7, 6.87, 8.08]]);
            curve([5.51, 8.05, 7.83, 7.87],
                [[6.96, 11.97, 9.13, 11.96], [7.98, 16.26, 10.5, 14.93], [11.53, 16.26, 12.28, 14.93]],
                [[12.63, 16.26, 12.94, 14.93], [13.49, 16.11, 13.36, 14.83], [14.15, 15.59, 13.87, 14.61]]);
            return { width: 14.15, face, outline };
        case 'S':
            curve([10.45, 1.94, 9.38, 2.77],
                [[8.22, -1.39, 7.46, .39], [.61, -.65, 2.84, .4], [.61, 4.14, 2.84, 3.61]],
                [[.61, 7.95, 2.84, 6.31], [8.98, 9.9, 11.21, 7.49], [8.98, 12.46, 11.21, 11.71]],
                [[8.98, 15.81, 11.21, 17.17], [3.26, 15.93, 2.27, 17.43], [.83, 12.49, .38, 13.8]]);
            course([[9.26, 2.94, 10.46, .31], [10.58, 4.29, 10.85, 3.73]]);
            course([[.46, 12.05, 1.49, 13.04], [.18, 16.19, 1.22, 14.67]]);
            return { width: 11.3, face, outline };
        case 'A':
            course([[7.12, .05, 7.42, 2.15], [1.11, 14.91, 2.37, 14.91]]);
            course([[7.07, .11, 8.14, -.58], [7.41, 3.42, 9.45, 2.93], [11.07, 14.91, 13.44, 14.91]], true);
            course([[4.52, 9.94, 4.11, 10.99], [9.57, 9.94, 10.04, 10.99]]);
            foot(1.11, 1.26);
            foot(11.07, 2.37);
            return { width: 14.5, face, outline };
        case 'V':
            course([[1.26, 1.06, 3.61, 1.06], [7.15, 16.12, 8.31, 13.02]], true);
            course([[7.15, 16.12, 7.64, 12.29], [13.66, 1.06, 12.48, 1.06]]);
            course([[0, 0, 1.26, 1.06], [4.73, 0, 3.61, 1.06]]);
            course([[11.39, 0, 12.48, 1.06], [14.71, 0, 13.66, 1.06]]);
            return { width: 14.71, face, outline };
        case ' ':
            face.push([[1.71, 8.61], [3.58, 7.58], [4.03, 8.61]], [[3.58, 7.58], [5.39, 7.04], [5.81, 8.61], [4.03, 8.61]]);
            return { width: 7.5, face, outline };
        case '.':
            face.push(rectangle(0, 14.81, 1.29, 1.19));
            return { width: 1.29, face, outline };
        default: return classicGlyph(key, false, seed);
    }
}

// The A and V nest. At the next joint the flared tips of V and E
// almost touch. The single white stop sits beside the foot of E.
// https://commons.wikimedia.org/wiki/File:Montrose_Avenue_Mosaic_Tile_005.jpg
export function montroseLine(text: string) {
    let width = 0;
    const letters = Array.from(text, (key, i) => {
        const cut = glyph(key, 7319 + 1337 * i + key.charCodeAt(0));
        const pair = text.slice(i - 1, i + 1);
        if (i) width += pair === 'AV' ? -4.65 : pair === 'VE' ? .12 : pair === 'TR' ? 1.48 :
            key === '.' ? .73 : key === ' ' || text[i - 1] === ' ' ? .57 : 2.08;
        const x = width;
        width += cut.width;
        return { key, x, glyph: cut };
    });
    return { width, letters };
}
