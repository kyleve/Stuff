import { classicGlyph } from './classic.ts';
import type { PlaceTile, Point, Polygon } from '../rendering/geometry.ts';

// Bushwick's narrow capitals are five tiles high. Even the bowls turn
// corners in straight cuts. Paths follow the center of the white strips.
// https://commons.wikimedia.org/wiki/File:Bushwick-Aberdeen_Mosaic_Pillar-3.JPG
const strokes: Record<string, Point[][]> = {
    A: [[[0, 5], [.89, 0], [1.78, 5]], [[.31, 3.4], [1.47, 3.4]]],
    B: [[[0, 5], [0, 0], [1.2, 0], [1.7, .5], [1.7, 1.85], [1.12, 2.4], [0, 2.4]],
        [[1.12, 2.4], [1.79, 3], [1.79, 4.46], [1.24, 5], [0, 5]]],
    C: [[[1.66, .6], [1.13, 0], [.56, 0], [0, .53], [0, 4.4], [.56, 5], [1.12, 5], [1.66, 4.45]]],
    D: [[[0, 5], [0, 0], [1.19, 0], [1.76, .6], [1.76, 4.37], [1.14, 5], [0, 5]]],
    E: [[[1.65, 0], [0, 0], [0, 5], [1.65, 5]], [[0, 2.45], [1.36, 2.45]]],
    F: [[[1.65, 0], [0, 0], [0, 5]], [[0, 2.45], [1.36, 2.45]]],
    G: [[[1.73, .65], [1.14, 0], [.6, 0], [0, .6], [0, 4.4], [.6, 5], [1.73, 5], [1.73, 2.6], [.94, 2.6]]],
    H: [[[0, 0], [0, 5]], [[1.78, 0], [1.78, 5]], [[0, 2.5], [1.78, 2.5]]],
    I: [[[0, 0], [0, 5]]],
    J: [[[1.65, 0], [1.65, 4.42], [1.07, 5], [.6, 5], [0, 4.39]]],
    K: [[[0, 0], [0, 5]], [[0, 2.97], [1.86, 0]], [[.52, 2.1], [1.86, 5]]],
    L: [[[0, 0], [0, 5], [1.67, 5]]],
    M: [[[0, 5], [0, 0], [1.19, 3.1], [2.38, 0], [2.38, 5]]],
    N: [[[0, 5], [0, 0], [1.82, 5], [1.82, 0]]],
    O: [[[0, 2.5], [0, .6], [.55, 0], [1.24, 0], [1.8, .6], [1.8, 4.4], [1.24, 5], [.55, 5], [0, 4.4], [0, 2.5]]],
    P: [[[0, 5], [0, 0], [1.22, 0], [1.76, .57], [1.76, 2.01], [1.2, 2.55], [0, 2.55]]],
    Q: [[[0, 2.5], [0, .6], [.55, 0], [1.24, 0], [1.8, .6], [1.8, 4.4], [1.24, 5], [.55, 5], [0, 4.4], [0, 2.5]], [[1, 4], [1.95, 5.3]]],
    R: [[[0, 5], [0, 0], [1.22, 0], [1.76, .57], [1.76, 1.99], [1.2, 2.52], [0, 2.52]], [[.7, 2.52], [1.85, 5]]],
    S: [[[1.6, .59], [1.1, 0], [.5, 0], [0, .56], [0, 1.74], [1.64, 3], [1.64, 4.43], [1.1, 5], [.57, 5], [0, 4.47]]],
    T: [[[0, 0], [1.83, 0]], [[.915, 0], [.915, 5]]],
    U: [[[0, 0], [0, 4.42], [.57, 5], [1.16, 5], [1.73, 4.42], [1.73, 0]]],
    V: [[[0, 0], [.9, 5], [1.8, 0]]],
    W: [[[0, 0], [.59, 5], [1.35, 1.65], [2.1, 5], [2.69, 0]]],
    X: [[[0, 0], [1.84, 5]], [[1.84, 0], [0, 5]]],
    Y: [[[0, 0], [.96, 2.65], [1.92, 0]], [[.96, 2.65], [.96, 5]]],
    Z: [[[0, 0], [1.79, 0], [0, 5], [1.79, 5]]],
};

function cut(path: Point[]): Polygon[] {
    const strips: Polygon[] = [];
    for (let i = 1; i < path.length; i++) {
        const [x, y] = path[i - 1], [u, v] = path[i];
        const length = Math.hypot(u - x, v - y);
        const count = Math.max(1, Math.round(length / 1.6));
        const point = (step: number, sign: number): Point => {
            const t = step / count + (step === 0 ? -.11 : step === count ? .11 : 0) / length;
            return [x + t * (u - x) + sign * .185 * (v - y) / length, y + t * (v - y) - sign * .185 * (u - x) / length];
        };
        for (let j = 0; j < count; j++) strips.push([point(j, -1), point(j, 1), point(j + 1, 1), point(j + 1, -1)]);
    }
    return strips;
}

function glyph(char: string) {
    const paths = strokes[char];
    if (paths) return { width: Math.max(...paths.flat().map(p => p[0])), face: paths.flatMap(cut) };
    const { face, width } = classicGlyph(char, true, 1, true);
    return { width: .16 * width, face: face.map(piece => piece.map(([x, y]): Point => [.16 * x, 5 * y / 16])) };
}

export function pierLine(text: string) {
    let width = 0;
    const letters = Array.from(text, (key, index) => {
        const x = width + (index ? 1.08 : 0);
        const letter = glyph(key);
        width = x + letter.width;
        return { key, x, ...letter };
    });
    function draw(cx: number, top: number, pitch: number, place: PlaceTile) {
        let x = cx - width * pitch / 2;
        for (const letter of letters) {
            for (const piece of letter.face) place(piece.map(([u, v]) => [x + u * pitch, top + v * pitch]), 'letter');
            x += pitch * (letter.width + 1.08);
        }
    }
    return { width, letters, draw };
}
