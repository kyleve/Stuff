import { typeset } from './lines.ts';
import type { Point, Polygon } from '../rendering/geometry.ts';

// Both edges of a brush stroke are drawn independently. The diagonal cuts
// at the tips and the changing weight around a bend survive at any zoom.
function curve(x: number, y: number, a: number, b: number, c: number, d: number, u: number, v: number): Polygon {
    return Array.from({ length: 17 }, (_, i): Point => {
        const t = i / 16, s = 1 - t;
        return [
            s ** 3 * x + 3 * s * t * (s * a + t * c) + t ** 3 * u,
            s ** 3 * y + 3 * s * t * (s * b + t * d) + t ** 3 * v,
        ];
    });
}

// The two blocks at 23 St have a shared joint. Both figures lean toward
// that joint. Keep the same paintable hook, foot, bowls and bar as the IRT
// glyphs so saved brush colors still address the corresponding strokes.
const two: Polygon[] = [
    [
        ...curve(2.5, 2.65, 6.1, -1.15, 12.65, -.75, 12.65, 4.1),
        ...curve(12.65, 4.1, 12.65, 8.8, 6.25, 9.8, 6.15, 12.35),
        ...curve(2.55, 12.35, 3.2, 7.95, 9.45, 6.85, 9.45, 4.55),
        ...curve(9.45, 4.55, 9.45, 2.1, 6.05, 2.3, 4.35, 4.7),
    ],
    [[2.55, 12.35], [12.35, 12.35], [11.55, 15.8], [2.25, 15.7], [2.28, 14.05]],
];

const three: Polygon[] = [
    [...curve(1.55, 1.85, 2.55, .5, 4, -.28, 5.55, -.28), ...curve(5.3, 2.84, 4.6, 2.84, 4, 3.1, 3.55, 3.65)],
    [...curve(5.55, -.28, 8.55, -.28, 9.95, 2.1, 9.95, 4), ...curve(6.76, 4, 6.76, 3.3, 6.11, 2.84, 5.3, 2.84)],
    [...curve(9.95, 4, 9.95, 5.1, 9.54, 6.4, 8.45, 7.45), [5.62, 7.12],
        ...curve(5.62, 5.55, 6.4, 5.28, 6.76, 4.74, 6.76, 4)],
    [...curve(8.45, 6.27, 10.7, 7.15, 11.42, 8.6, 11.42, 10.5),
        ...curve(7.83, 10.5, 7.83, 9.4, 7.2, 8.54, 5.62, 8.38), [5.62, 6.27]],
    [...curve(11.42, 10.5, 11.42, 13.85, 9.15, 16.35, 6.13, 16.35),
        ...curve(5.8, 13.1, 7.12, 13.1, 7.83, 12.2, 7.83, 10.5)],
    [...curve(6.13, 16.35, 4.3, 16.35, 2.23, 15.7, .96, 14.48),
        ...curve(2.65, 11.75, 3.75, 12.52, 4.83, 13.1, 5.8, 13.1)],
    [[5.62, 5.55], [5.78, 6.55], [5.62, 8.38], [4.25, 8.25], [4.76, 5.8]],
];

// Unlike the tiled alphabet, the 4 on the West 4 St column has a short
// foot, a low crossbar and a small triangular opening above the bar.
const four: Polygon[] = [
    [[0, 11.25], [8.8, -.32], [8.2, 6.45], [4.28, 11.25]],
    [[8.8, -.32], [11, -.32], [11.16, 16.55], [7.66, 16.55], [7.66, 6.45]],
    [[0, 11.25], [12, 11.25], [12, 14], [0, 14.12]],
];

export const columnFour = {
    width: 12, letters: [{ key: '4', x: 0, glyph: { width: 12, face: four, outline: [] } }],
};

export const blockWidth = 14;

// Brush links count the original field blocks before the first stroke.
// Keep that count even when the blocks are resized to fit the digits.
export function paintedBlockCount(originalWidth: number) {
    return Math.max(1, Math.round(originalWidth / 16));
}

export function paintedDigits(line: ReturnType<typeof typeset>) {
    const letters = line.letters.map(({ key, glyph }, i) => {
        const face = key === '2' ? two : key === '3' ? three : undefined;
        if (face) glyph = { width: blockWidth, outline: [], face };
        return { key, glyph, x: i * blockWidth + (blockWidth - glyph.width) / 2 };
    });
    return { width: blockWidth * letters.length, letters };
}
