import { curve, rectangle, type Point, type Polygon } from '../rendering/geometry.ts';
import { indGlyph } from './ind.ts';

// Fifth Avenue / 53 Street uses a narrow i tile and a broad A tile.
// Measure the ink and the side bearings separately, in a 50-unit cap.
// https://commons.wikimedia.org/wiki/File:5th_Avenue_-_53rd_Street_Station_002.jpg
function glyph(width: number, ...face: Polygon[]) {
    return { width, face };
}

function ring(from = 0, to = 360, x = 17.5) {
    const outer: Polygon = [], inner: Polygon = [];
    for (let i = 0; i <= 40; i++) {
        const a = (from + (to - from) * i / 40) * Math.PI / 180;
        const u = Math.cos(a), v = Math.sin(a);
        outer.push([x + 17.5 * u, 32 + 18.5 * v]);
        inner.push([x + 9.2 * u, 32 + 10.9 * v]);
    }
    return [...outer, ...inner.reverse()];
}

function shoulder(x = 0): Polygon {
    return [
        ...curve(x + 6, 22, x + 13, 9, x + 33, 11, x + 33, 28),
        [x + 33, 50], [x + 24, 50],
        ...curve(x + 24, 29, x + 24, 19, x + 9, 19, x + 9, 31),
    ];
}

const ess: Polygon = [
    ...curve(39, 9, 29, -6, 1, -3, 1, 14),
    ...curve(1, 14, 1, 32, 31, 26, 31, 36),
    ...curve(31, 36, 31, 44, 14, 45, 8, 35),
    ...curve(0, 41, 11, 57, 41, 53, 41, 35),
    ...curve(41, 35, 41, 17, 11, 22, 11, 14),
    ...curve(11, 14, 11, 6, 26, 6, 32, 15),
];

function letter(ch: string) {
    switch (ch) {
        case ' ': return glyph(5);
        case 'F': return glyph(35, [[0, 0], [35, 0], [35, 9], [9, 9], [9, 20], [29, 20], [29, 28], [9, 28], [9, 50], [0, 50]]);
        case 'A': return glyph(46,
            [[0, 50], [17.5, 0], [27, 0], [9.5, 50]], [[19, 0], [28.5, 0], [46, 50], [36.5, 50]], rectangle(10, 33, 26, 8));
        case 'S': return glyph(41, ess);
        case '/': return glyph(34, [[0, 50], [25, 0], [34, 0], [9, 50]]);
        case '5': return glyph(39, [
            [7, 0], [37, 0], [37, 8], [14, 8], [12, 17],
            ...curve(12, 17, 24, 10, 39, 16, 39, 32),
            ...curve(39, 32, 39, 55, 4, 58, 0, 36), [10, 35],
            ...curve(10, 35, 12, 46, 29, 45, 29, 32),
            ...curve(29, 32, 29, 22, 17, 19, 10, 27), [2, 26],
        ]);
        case '3': return glyph(38, [
            ...curve(1, 13, 3, -5, 36, -6, 36, 12),
            ...curve(36, 12, 36, 19, 33, 21, 29, 23),
            ...curve(29, 23, 35, 25, 38, 28, 38, 35),
            ...curve(38, 35, 38, 55, 1, 56, 0, 35), [10, 34],
            ...curve(10, 34, 11, 45, 28, 46, 28, 35),
            ...curve(28, 35, 28, 29, 23, 27, 15, 27), [15, 20],
            ...curve(15, 20, 23, 20, 26, 18, 26, 13),
            ...curve(26, 13, 26, 5, 12, 5, 10, 15),
        ]);
        case 'a': return glyph(33, [
            ...curve(1, 24, 3, 10, 32, 9, 32, 26), [32, 45], [33, 50], [24, 50], [23, 46],
            ...curve(23, 46, 17, 54, 0, 52, 0, 40),
            // Return through the same stroke into the counter. Crossing
            // the bowl from the top fills part of the hole in small prints.
            ...curve(9, 39, 9, 46, 25, 45, 23, 32),
            ...curve(23, 32, 18, 35, 9, 34, 9, 39),
            ...curve(0, 40, 0, 25, 23, 32, 23, 25),
            ...curve(23, 25, 23, 19, 11, 19, 10, 25),
        ]);
        case 'b': case 'p': return glyph(36, ring(0, 360, 18.5), rectangle(0, ch === 'b' ? 0 : 14, 9, ch === 'b' ? 50 : 47));
        case 'q': case 'd': return glyph(36, ring(), rectangle(27, ch === 'd' ? 0 : 14, 9, ch === 'd' ? 50 : 47));
        case 'c': return glyph(35, ring(21, 339));
        case 'e': return glyph(35, ring(34, 365), rectangle(5, 29.7, 30, 5.8));
        case 'f': return glyph(23, [
            [5, 50], ...curve(5, 13, 5, 2, 11, -1, 23, 0), [23, 8],
            ...curve(23, 8, 16, 7, 14, 9, 14, 14), [14, 50],
        ], rectangle(0, 14, 22, 7));
        case 'g': return glyph(36, ring(), [
            [27, 14], [36, 14], ...curve(36, 44, 36, 67, 5, 67, 2, 53),
            ...curve(11, 53, 16, 59, 27, 56, 27, 46),
        ]);
        case 'h': return glyph(33, rectangle(0, 0, 9, 50), shoulder());
        case 'i': return glyph(10, rectangle(0, 0, 10, 9), rectangle(.25, 14, 9.5, 36));
        case 'j': return glyph(15, rectangle(5, 0, 10, 9), [
            [5, 14], [15, 14], ...curve(15, 49, 15, 59, 10, 62, 0, 61), ...curve(0, 54, 5, 54, 5, 53, 5, 48),
        ]);
        case 'k': return glyph(35, rectangle(0, 0, 9, 50), [[7, 30], [22, 14], [34, 14], [20, 28], [35, 50], [24, 50], [14, 34], [7, 41]]);
        case 'l': return glyph(9, rectangle(0, 0, 9, 50));
        case 'm': return glyph(57, rectangle(0, 14, 9, 36), shoulder(), shoulder(24));
        case 'n': return glyph(33, rectangle(0, 14, 9, 36), shoulder());
        case 'o': return glyph(35, ring());
        case 'r': return glyph(22, rectangle(0, 14, 9, 36), [
            ...curve(6, 23, 10, 17, 13, 13, 22, 14), ...curve(22, 23, 14, 22, 9, 26, 9, 34),
        ]);
        case 's': return glyph(32, ess.map(([x, y]) => [x * .78, 14 + y * .72]));
        case 't': return glyph(22, rectangle(0, 14, 22, 7), [
            [5, 2], [14, 2], ...curve(14, 37, 14, 42, 15, 43, 22, 42), ...curve(22, 50, 8, 51, 5, 48, 5, 39),
        ]);
        case 'u': return glyph(33, rectangle(24, 14, 9, 36), shoulder().map(([x, y]) => [33 - x, 64 - y]));
        case 'v': return glyph(34, [[0, 14], [9, 14], [17, 38], [25, 14], [34, 14], [22, 50], [12, 50]]);
        case 'w': return glyph(52, [
            [0, 14], [10, 14], [16, 38], [22, 14], [30, 14], [36, 38], [42, 14], [52, 14],
            [41, 50], [31, 50], [26, 29], [21, 50], [11, 50],
        ]);
        case 'x': return glyph(35, [[0, 14], [11, 14], [35, 50], [24, 50]], [[24, 14], [35, 14], [11, 50], [0, 50]]);
        case 'y': return glyph(35, [
            [0, 14], [10, 14], [18, 39], [25, 14], [35, 14],
            ...curve(22, 50, 19, 60, 15, 62, 4, 61), ...curve(4, 54, 9, 54, 12, 54, 13, 49),
        ]);
        case 'z': return glyph(32, [[1, 14], [31, 14], [31, 21], [12, 43], [32, 43], [32, 50], [0, 50], [0, 43], [19, 21], [1, 21]]);
        default: {
            const { width, face } = indGlyph(ch, 0, 'print');
            const scale = 50 / 16;
            return glyph(width * scale, ...face.map(poly => poly.map(([x, y]): Point => [scale * x, scale * y])));
        }
    }
}

export function ribbonLine(text: string) {
    let width = 0;
    // Inputs and shared links retain the same capital letters as all
    // other designs. Only the glazed ribbon uses mixed case.
    const letters = Array.from(text, (key, i) => {
        const ch = i && /[A-Z0-9]/.test(text[i - 1]) ? key.toLowerCase() : key;
        const shape = letter(ch);
        const bearing = 'ivA/'.includes(ch) ? 2 : 4;
        const advance = shape.width + 2 * bearing;
        const x = width;
        width += advance;
        return { key, x, width: advance, face: shape.face, bearing };
    });
    return { letters, width };
}
