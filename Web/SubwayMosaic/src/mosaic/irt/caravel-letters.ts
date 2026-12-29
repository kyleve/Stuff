import { rectangle, type Glyph } from '../../rendering/geometry.ts';
import { letterCourses } from '../classic.ts';

// The cast tablet has a short, low M, a wide S and thick, rounded
// stems. The horizontal slab joint runs between the two lines.
// https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg
export function castCapital(ch: string): Glyph | undefined {
    const { face, outline, curve } = letterCourses(ch, 1, 0, true);
    const letter = (width: number) => ({ face, outline, width });
    function stem(x: number, w: number, foot = true, top = true) {
        face.push(rectangle(x, 0, w, 16));
        for (const [y, d] of [[0, 1], [16, -1]]) {
            if (d === 1 ? !top : !foot) continue;
            face.push([[x - .81, y], [x + w + .86, y], [x + w + .86, y + .41 * d],
                [x + w, y + 1.21 * d], [x, y + 1.21 * d], [x - .81, y + .41 * d]]);
        }
    }
    function bowl(y: number, h: number, right: number) {
        curve([2.61, y, 2.61, y + 1.44],
            [[6.77, y, 5.53, y + 1.44], [right, y - .36, right - 3.02, y + 1.26],
                [right, y + h / 2, right - 3.02, y + h / 2]],
            [[right, y + h, right - 3.09, y + h - 1.53], [8.61, y + h, 6.11, y + h - 1.46],
                [2.61, y + h, 2.61, y + h - 1.46]]);
    }
    switch (ch) {
        case 'C':
            curve([11.73, 1.08, 10.95, 3.35],
                [[4.1, -2.21, 6.79, -.69], [.11, 2.35, 3.26, 2.57], [.11, 8.21, 3.26, 7.89]],
                [[.11, 13.8, 3.26, 13.14], [4.43, 18.38, 6.71, 16.65], [11.56, 14.88, 11.05, 12.89]]);
            face.push([[9.41, 2.16], [12.25, .06], [11.64, 4.46], [11.04, 4.42]]);
            face.push([[10.18, 13.76], [11.39, 12.14], [11.85, 12.18], [11.5, 14.89]]);
            return letter(12.25);
        case 'O':
            for (const side of [1, -1]) {
                const x = 6.87 + side * 6.84, u = 6.87 + side * 3.79;
                curve([6.87, -.19, 6.87, 1.25],
                    [[6.87 + side * 4.73, -.19, 6.87 + side * 2.91, 1.25], [x, 3.73, u, 4.12], [x, 8, u, 8]],
                    [[x, 12.27, u, 11.88], [6.87 + side * 4.73, 16.19, 6.87 + side * 2.91, 14.75], [6.87, 16.19, 6.87, 14.75]]);
            }
            return letter(13.72);
        case 'I':
            stem(.81, 2.79);
            return letter(4.46);
        case 'L':
        case 'E':
            stem(.81, 2.86, false, ch === 'L');
            face.push([[0, 16], [1.26, 14.31], [8.79, 14.31], [10.95, 12.12], [11.47, 12.12], [10.58, 16]]);
            if (ch === 'E') {
                face.push([[0, 0], [10.33, 0], [10.82, 3.2], [10.28, 3.2], [8.65, 1.49], [1.56, 1.49]]);
                face.push([[3.05, 7.26], [8.12, 7.26], [9.12, 6.58], [9.06, 9.65], [8.08, 8.76], [3.05, 8.76]]);
            }
            return letter(11.47);
        case 'U':
            face.push([[0, 0], [4.68, 0], [3.71, 1.23], [3.71, 9.99], [.83, 9.99], [.83, 1.27]]);
            face.push([[9.55, 0], [13.54, 0], [12.58, 1.26], [12.58, 9.99], [10.58, 9.99], [10.58, 1.26]]);
            curve([.83, 9.99, 3.71, 9.99],
                [[.83, 18.39, 3.71, 15.96], [12.58, 18.11, 10.58, 15.97], [12.58, 9.99, 10.58, 9.99]]);
            return letter(13.54);
        case 'M':
            stem(.81, 1.86);
            stem(12.94, 2.78);
            face.push([[1.23, 0], [3.72, 0], [8.75, 9.1], [12.98, 0], [14.47, 1.36],
                [8.31, 14.17], [7.76, 14.17], [1.36, 3.01]]);
            return letter(16.58);
        case 'B':
            stem(.81, 2.84);
            bowl(0, 7.89, 11.42);
            bowl(6.79, 9.21, 12.16);
            return letter(12.16);
        case 'R':
            stem(.81, 2.84);
            bowl(0, 8.42, 11.61);
            curve([5.46, 8.21, 8.87, 7.69],
                [[7.77, 8.93, 10.89, 8.91], [7.73, 13.2, 11.36, 13.71], [9.22, 16, 12.51, 16]]);
            return letter(12.51);
        case 'S':
            curve([11.15, .97, 10.31, 3.48],
                [[6.68, -1.18, 7.57, .57], [.3, -.27, 3.31, 1.02], [.3, 4.42, 3.31, 3.71]],
                [[.3, 10.15, 3.31, 7.15], [9.54, 8.26, 12.06, 5.08], [9.54, 12.08, 12.06, 11.55]],
                [[9.54, 15.39, 12.06, 15.93], [3.53, 15.66, 6.99, 17.47], [.94, 12.24, .31, 14.84]]);
            face.push([[8.87, 2.05], [11.73, .15], [10.99, 4.31], [10.51, 4.33]]);
            face.push([[.24, 11.52], [.83, 11.52], [2.11, 13.58], [.3, 14.93]]);
            return letter(12.06);
        default:
            return undefined;
    }
}
