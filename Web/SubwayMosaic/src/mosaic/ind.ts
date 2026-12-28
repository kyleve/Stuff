import type { Glyph, Point } from '../rendering/geometry.ts';
import { steinwayLetter } from './ind/steinway.ts';
import { queensLetter } from './ind/queens.ts';
import { brickLetter } from './ind/brick.ts';
import { avenueLetter } from './ind/avenue-letters.ts';
import type { NameFace } from './ind/frames.ts';
import { letterTools } from './ind/letter-tools.ts';

export { indPitch } from './ind/letter-tools.ts';

export function gridLetter(key: string, height: number) {
    const { face, width } = indGlyph(key, 0, 'print');
    const span = Math.max(1, Math.round(width * height / 16));
    const shapes = face.map(shape => shape.map(([x, y]): Point => [span * x / width, height * y / 16]));
    return { width: span, face: shapes };
}

type Face = 'standard' | NameFace | 'print';

export function indGlyph(ch: string, seed: number, family: Face = 'standard'): Glyph {
    const queens = family === 'queens' || family === 'steinway';
    const face = queens ? 'tablet' : family;
    const midtown = face === 'midtown';
    const eighth = face === 'eighth' || face === 'harlem' || midtown || face === 'fourteenth';
    const brick = face === 'brick' || face === 'tightBrick';
    const concourse = face === 'concourse' || brick;
    const tools = letterTools(seed, face === 'print' ? 'print' : concourse ? 'outlined' : 'glass');
    if (family === 'steinway') {
        const specific = steinwayLetter(ch, tools);
        if (specific) return specific;
    }
    if (queens) {
        const specific = queensLetter(ch, tools);
        if (specific) return specific;
    }
    if (brick) {
        const specific = brickLetter(ch, face, tools);
        if (specific) return specific;
    }
    if (eighth) {
        const specific = avenueLetter(ch, face, tools);
        if (specific) return specific;
    }
    const { pieces, surround, finish, block, band, stroke, diagonal, arc, bend } = tools;

    // The A and V join over a narrow, flat-ended cap. Building both slopes
    // one course at a time lets their joints meet on the central seam.
    function chevron(up: boolean) {
        for (const side of [-1, 1]) {
            const x = (offset: number) => 6.5 + side * offset;
            const y = (height: number) => up ? height : 15 - height;
            band(14, t => {
                const outer = t * 15;
                const inner = outer + (1 - t) * (2.1 - t);
                return [x(0.65 + 0.39 * outer), y(outer), x(Math.max(0, 0.39 * (inner - 6.2))), y(inner)];
            });
        }
        pieces.push([[5.85, up ? 0 : 15], [7.15, up ? 0 : 15], [6.5, up ? 2.1 : 12.9]]);
    }

    function bowl(top: number, bottom: number, x = 6) {
        const r = (bottom - top) / 2;
        block(3, top, x - 3, 3);
        arc(x, top + r, r, -90, 90);
        block(3, bottom - 3, x - 3, 3);
    }

    function roundLetter() {
        arc(6, 6, 6, 180, 360);
        block(0, 6, 3, 3);
        block(9, 6, 3, 3);
        arc(6, 9, 6, 0, 180);
    }

    // A raised suffix has its own two-tile strokes. Shrinking normal capitals
    // would also shrink their joints and leave a fine grid only on these letters.
    function suffix() {
        if (ch === 'ST') {
            bend(5, [5.9, 0.7, 4.9, 2.4], [3, -0.8, 3.1, 1.6], [0, 0.4, 2, 1.8], [0, 2.3, 2, 2.3], 2);
            bend(6, [0, 2.3, 2, 2.3], [0, 5.2, 2, 3], [4, 4.4, 6, 2.7], [4, 5.7, 6, 5.7], 2);
            bend(5, [4, 5.7, 6, 5.7], [4, 6.4, 6, 7.6], [2.8, 6.4, 3, 8.8], [1, 5.5, 0, 7.2], 2);
            block(7, 0, 6, 2);
            block(9, 2, 2, 6);
        } else if (ch === 'TH') {
            block(0, 0, 6, 2);
            block(2, 2, 2, 6);
            block(7, 0, 2, 8);
            block(9, 3, 2, 2);
            block(11, 0, 2, 8);
        } else {
            if (ch === 'ND') {
                block(0, 0, 2, 8);
                block(4, 0, 2, 8);
                diagonal([0, 0, 2, 0], [4, 8, 6, 8], 2);
            } else {
                block(0, 0, 2, 8);
                block(2, 0, 1, 2);
                block(2, 4, 1, 2);
                arc(3, 3, 3, -90, 90, 2);
                diagonal([2, 5.8, 4.4, 5.5], [4, 8, 6.4, 8], 2);
            }
            block(7, 0, 2, 8);
            block(9, 0, 1, 2);
            block(9, 6, 1, 2);
            arc(10, 3, 3, -90, 0, 2);
            block(11, 3, 2, 2);
            arc(10, 5, 3, 0, 90, 2);
        }
        // The 46 St underline starts one square inside the T and sits
        // close to the suffix. Preserve the older cuts in saved designs.
        if (midtown && ch === 'TH') block(1, 9, 12, 2);
        else if (midtown && ch === 'RD') block(0, 10, 13, 2);
        else if (concourse || eighth) block(0, 9, 13, 2);
        else if (face === 'tablet') block(1, 9, 12, 2);
        else if (face !== 'unruled') block(0, 10, 13, 2);
        return finish(13);
    }

    switch (ch) {
        case 'ST': case 'ND': case 'RD': case 'TH':
            return suffix();
        case 'A':
            chevron(true);
            block(4, 10, 5, 3);
            return finish(13);
        case 'B':
            block(0, 0, 3, 15);
            bowl(0, 9, 5);
            bowl(6, 15);
            return finish(11);
        case 'C': case 'G':
            arc(6, 6, 6, 180, 335);
            block(0, 6, 3, 3);
            if (ch === 'C') {
                arc(6, 9, 6, 25, 180);
            } else {
                arc(6, 9, 6, 0, 180);
                block(6, 6, 6, 3);
            }
            return finish(12);
        case 'D':
            block(0, 0, 3, 15);
            block(3, 0, 3, 3);
            arc(6, 6, 6, -90, 0);
            block(9, 6, 3, 3);
            arc(6, 9, 6, 0, 90);
            block(3, 12, 3, 3);
            return finish(12);
        case 'E': case 'F':
            block(0, 0, 3, 15);
            block(3, 0, 7, 3);
            block(3, 6, 5, 3);
            if (ch === 'E') block(3, 12, 7, 3);
            return finish(10);
        case 'H':
            block(0, 0, 3, 15);
            block(3, 6, 6, 3);
            block(9, 0, 3, 15);
            return finish(12);
        case 'I':
            block(0, 0, 3, 15);
            return finish(3);
        case 'J':
            block(7, 0, 3, 10);
            arc(5, 10, 5, 0, 165);
            return finish(10);
        case 'K':
            block(0, 0, 3, 15);
            diagonal([8, 0, 12, 0], [3, 6, 3, 10.5]);
            diagonal([4, 8, 6.6, 6], [8.4, 15, 12.3, 15]);
            return finish(12);
        case 'L':
            block(0, 0, 3, 15);
            block(3, 12, 7, 3);
            return finish(10);
        case 'M':
            diagonal([0, 0, 3, 0], [7.5, 13, 7.5, 7.3]);
            diagonal([15, 0, 12, 0], [7.5, 13, 7.5, 7.3]);
            block(0, 0, 3, 15);
            block(12, 0, 3, 15);
            return finish(15);
        case 'N':
            diagonal([2, 4, 3, 0], [9, 15, 10, 11]);
            block(0, 0, 3, 15);
            block(9, 0, 3, 15);
            return finish(12);
        case 'O': case 'Q':
            roundLetter();
            if (ch === 'Q') diagonal([5, 10, 8.6, 10], [9, 16, 12.6, 16]);
            return finish(12);
        case 'P': case 'R':
            block(0, 0, 3, 15);
            if (ch === 'R') diagonal([4, 9, 7.5, 9], [8, 15, 11.5, 15]);
            bowl(0, 10);
            return finish(ch === 'P' ? 11 : 12);
        case 'S':
            if (concourse || eighth) {
                // The S at 170 St has a small upper eye. Its individually
                // cut wedges turn into a straight diagonal across the waist.
                stroke(
                    [8.7, 1.9, 6.55, 3.77], [8.06, 1.19, 6.18, 3.38], [7.34, .64, 5.85, 3.09],
                    [6.38, .22, 5.48, 2.92], [5.5, .03, 5.16, 2.8], [4.58, 0, 4.78, 2.8],
                    [3.71, .21, 4.54, 2.92], [2.9, .56, 4.34, 3.04], [2.21, 1.18, 4.2, 3.19],
                    [1.59, 2, 4.11, 3.37], [1.25, 2.78, 4.09, 3.55], [1.22, 3.67, 4.19, 3.84],
                    [1.41, 4.51, 4.39, 4.05], [1.79, 5.33, 4.7, 4.37], [2.45, 6.06, 5.19, 4.72],
                    [3.3, 6.72, 5.89, 5.16], [4.13, 7.29, 6.72, 5.76], [4.99, 7.89, 7.57, 6.39],
                    [5.62, 8.38, 8.33, 7.06], [6.13, 8.93, 8.98, 7.97], [6.36, 9.5, 9.33, 8.97],
                    [6.48, 10.13, 9.44, 10.12], [6.4, 10.62, 9.32, 11.18], [6.22, 11.08, 8.98, 12.14],
                    [5.91, 11.47, 8.44, 13.03], [5.56, 11.79, 7.71, 13.79], [5.11, 11.99, 6.84, 14.39],
                    [4.61, 12.06, 4.84, 15], [4.21, 12.04, 3.79, 14.95], [3.86, 11.92, 2.86, 14.66],
                    [3.54, 11.72, 1.96, 14.12], [3.21, 11.36, 1.21, 13.38], [2.97, 10.84, .61, 12.54],
                    [2.67, 10.19, .05, 11.56],
                );
                return finish(10);
            }
            bend(9, [10, 1.6, 8.5, 4.1], [5.1, -1.5, 5.9, 2.3], [0.5, 0.3, 3.5, 2.8], [0.5, 4.2, 3.5, 4.2]);
            bend(10, [0.5, 4.2, 3.5, 4.2], [0.5, 9.2, 3.5, 5.7], [8, 9.1, 11, 5.8], [8, 10.6, 11, 10.6]);
            bend(10, [8, 10.6, 11, 10.6], [8, 12.2, 11, 14.5], [5.9, 12.8, 5.9, 17.1], [1.7, 9.8, 0, 12.4]);
            return finish(11);
        case 'T':
            block(0, 0, 11, 3);
            block(4, 3, 3, 12);
            return finish(11);
        case 'U':
            block(0, 0, 3, 9);
            block(9, 0, 3, 9);
            arc(6, 9, 6, 0, 180);
            return finish(12);
        case 'V':
            chevron(false);
            return finish(13);
        case 'W':
            for (const direction of [-1, 1]) {
                const x = (offset: number) => 8 + direction * offset;
                diagonal([x(8), 0, x(5.1), 0], [x(4.5), 15, x(4), 7.7]);
                diagonal([x(0.5), 0, 8, 7.3], [x(4), 7.7, x(3.5), 15]);
                block(x(4) - 0.5, 12, 1, 3);
                pieces.push([[x(4.5), 12], [x(3.5), 12], [x(4), 7.7]]);
            }
            block(7.5, 0, 1, 3);
            pieces.push([[7.5, 3], [8.5, 3], [8, 7.3]]);
            return finish(16);
        case 'X':
            diagonal([8.4, 0, 12, 0], [0, 15, 3.6, 15]);
            diagonal([0, 0, 3.6, 0], [8.4, 15, 12, 15]);
            return finish(12);
        case 'Y':
            diagonal([0, 0, 3.5, 0], [5, 9, 8, 9]);
            diagonal([13, 0, 9.5, 0], [8, 9, 5, 9]);
            block(5, 9, 3, 6);
            return finish(13);
        case 'Z':
            block(0, 0, 11, 3);
            block(0, 12, 11, 3);
            diagonal([7.3, 3, 11, 3], [0, 12, 3.7, 12]);
            return finish(11);
        case '0':
            roundLetter();
            return finish(12);
        case '1':
            if (concourse || eighth) {
                block(0, 0, 3, 15);
                return finish(3);
            }
            if (face === 'tablet' || face === 'unruled') {
                // The narrow 1 at 169 St has just a nick at its top left.
                block(1, 0, 3, 15);
                pieces.push([[0, .8], [1, 0], [1, 3.3], [0, 3.3]]);
                return finish(5);
            }
            block(3, 0, 3, 15);
            diagonal([0, 2.4, 1.6, 4.6], [3, 0, 3, 3.6]);
            return finish(6);
        case '2':
            bend(10, [0, 2, 1.9, 4.4], [4.8, -1.8, 4.6, 2.1], [10, 0.4, 7, 3], [10, 4.3, 7, 4.3]);
            bend(10, [10, 4.3, 7, 4.3], [10, 8.8, 7, 6.1], [3, 8.9, 0, 6.5], [3, 11.5, 0, 11.5]);
            block(0, 11, 3, 1);
            if (midtown) band(10, t => [10 * t, 12, 9.4 * t, 15]);
            else if (concourse || eighth) band(10, t => [11 * t, 12, 9.8 * t, 15]);
            else block(0, 12, 10, 3);
            return finish(concourse || (eighth && !midtown) ? 11 : 10);
        case '3':
            bend(8, [0.7, 1.6, 2.4, 4], [4.8, -1.3, 4.4, 2.5], [9.5, 0, 6.5, 2.8], [9.5, 4.5, 6.5, 4.5]);
            arc(5, 4.5, 4.5, 0, 90);
            arc(5, 10.5, 4.5, -90, 0);
            bend(9, [9.5, 10.5, 6.5, 10.5], [9.5, 15.2, 6.5, 12.4], [4.1, 16.6, 4.3, 12.2], [0, 13, 1.9, 10.6]);
            return finish(10);
        case '4':
            block(8, 0, 3, 9);
            diagonal([8, 0, 8, 4.8], [0, 9, 4.2, 9]);
            block(0, 9, 13, 3);
            block(8, 12, 3, 3);
            return finish(13);
        case '5':
            if (concourse || eighth || face === 'tablet' || face === 'unruled') {
                // 75 Av has a clipped top bar above a nearly circular bowl.
                band(9, t => [1 + 9 * t, 0, 1 + 8.2 * t, 3]);
                block(1, 3, 3, 3);
                pieces.push([[1, 6], [4, 6], [3.4, 8.8], [1, 7]]);
                arc(5, 10, 5, -143, 139);
                return finish(10);
            }
            block(1, 0, 9, 3);
            block(1, 3, 3, 5);
            block(4, 5, 1, 3);
            arc(5, 10, 5, -90, 90);
            bend(5, [5, 15, 5, 12], [3, 15, 4, 12], [1.3, 14.2, 3, 11.8], [0, 13, 2, 10.7]);
            return finish(10);
        case '6': case '9':
            arc(5.5, 10, 5, -145, 180);
            bend(6, [0.5, 10, 3.5, 10], [0, 7, 3, 7], [0.2, 5, 3, 5.5], [1, 3.6, 3.7, 4.9]);
            bend(10, [1, 3.6, 3.7, 4.9], [2.7, -0.3, 4.4, 2.8], [7.8, -1.2, 6.2, 2], [11, 2.1, 9, 4.4]);
            if (ch === '9') {
                for (const poly of [...pieces, ...surround]) for (const point of poly) {
                    point[0] = 11 - point[0];
                    point[1] = 15 - point[1];
                }
            }
            return finish(11);
        case '7':
            block(0, 0, concourse ? 10 : 11, 3);
            if (concourse) {
                stroke(
                    [6.43, 3, 10, 3], [6.05, 3.6, 9.11, 4.37], [5.83, 4.44, 8.57, 5.26],
                    [5.22, 5.39, 7.91, 6.27], [4.62, 6.35, 7.33, 7.29], [4.06, 7.29, 6.73, 8.27],
                    [3.47, 8.27, 6.19, 9.18], [2.89, 9.23, 5.66, 10.15], [2.36, 10.23, 5.24, 11.05],
                    [2.09, 11.08, 5.02, 11.82], [2, 12.13, 5, 12.43], [2, 13.13, 5, 13.13],
                    [2, 14.04, 5, 14.04], [2, 15, 5, 15],
                );
            } else if (face === 'standard') diagonal([7.6, 3, 11, 3], [1.4, 15, 4.8, 15]);
            else bend(14, [7.2, 3, 11, 2.4], [4.5, 6.6, 7.7, 6.4], [2.7, 11.2, 5.7, 11.1], [2.7, 15, 5.7, 15]);
            return finish(11);
        case '8':
            if (concourse || eighth) {
                // On the 182–183 Sts tablet the lower bowl is one piece
                // wider on each side and both loops meet at a broad waist.
                for (const [y, rx, ry] of [[4.2, 4.5, 4.2], [10.2, 5.5, 4.8]]) {
                    band(Math.round(2 * Math.PI * (rx - 1.5)), t => {
                        const u = Math.cos(2 * Math.PI * t), v = Math.sin(2 * Math.PI * t);
                        return [5.5 + rx * u, y + ry * v, 5.5 + (rx - 3) * u, y + (ry - 3) * v];
                    });
                }
                return finish(11);
            }
            if (face === 'print') {
                // The 8 on the 48 St caption has two open, flattened
                // counters. Simply shrinking three-tile strokes closes them.
                for (const [y, rx, ry] of [[3.95, 4.55, 3.95], [10.75, 5, 4.25]]) {
                    band(19, t => {
                        const a = 2 * Math.PI * t;
                        const u = Math.cos(a), v = Math.sin(a);
                        return [5 + rx * u, y + ry * v, 5 + (rx - 2.4) * u, y + (ry - 2.45) * v];
                    });
                }
                return finish(10);
            }
            arc(5, 4.5, 4.5, 0, 360);
            arc(5, 10, 5, 0, 360);
            return finish(10);
        case '&':
            arc(5.4, 4.1, 4.1, 140, 385);
            bend(7, [9.12, 5.83, 6.4, 4.56], [8.1, 8, 5.8, 5.9], [3, 8.8, 0, 6.4], [3, 10.5, 0, 10.5]);
            bend(12, [3, 10.5, 0, 10.5], [3, 13.4, 0, 17], [9.3, 12, 11, 16.6], [10.3, 7.6, 13.2, 8.3]);
            diagonal([2.25, 6.74, 4.56, 4.81], [10, 15, 14.1, 15]);
            return finish(14);
        case '!':
            block(0, 0, 3, 10);
            block(0, 12, 3, 3);
            return finish(3);
        case '/':
            diagonal([6, 0, 9, 0], [0, 15, 3, 15]);
            return finish(9);
        case '-':
            if (concourse || eighth) {
                block(0, 6, 5, 3);
                return finish(5);
            }
            block(0, 7, 6, 2);
            return finish(6);
        case "'":
            diagonal([1, 0, 3, 0], [0, 4, 2, 4], 2);
            return finish(3);
        case ',':
            diagonal([1, 13, 3, 13], [0, 17, 2, 17], 2);
            return finish(3);
        case '·':
            block(0, 7, 2, 2);
            return finish(2);
        case '.':
            block(0, 13, 2, 2);
            return finish(2);
        default:
            return finish(5);
    }
}
