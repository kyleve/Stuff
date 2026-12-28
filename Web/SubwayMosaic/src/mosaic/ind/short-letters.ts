import type { Point } from '../../rendering/geometry.ts';
import { letterCuts } from '../ind-cuts.ts';

// Meet at the peak with two small trapezoids. The crossbar also
// stops at the inside edges of the legs so the brush can reach it.
export function apex(width: number, rows: 4 | 5 | 6) {
    const { face, glyph, turn } = letterCuts();
    const half = width / 2;
    const cap = rows === 4 ? .45 : .38;
    const eye = rows === 4 ? 1.08 : rows === 5 ? 1.53 : 1.84;
    const outside = (y: number) => cap + (half - cap) * y / rows;
    const inside = (y: number) => (half - 1.08) * (y - eye) / (rows - eye);
    const bar = rows - 2;
    for (const side of [-1, 1]) {
        const x = (d: number) => half + side * d;
        const center = (y: number): Point => [half, y];
        const outer = (y: number): Point => [x(outside(y)), y];
        const inner = (y: number): Point => [x(inside(y)), y];
        if (rows === 4) {
            face.push([center(0), outer(0), outer(.71), center(eye)]);
            turn(1, [...outer(.71), ...center(eye)], [...outer(1.61), ...inner(2)],
                [...outer(2.57), ...inner(3)], [...outer(4), ...inner(4)]);
        } else if (rows === 5) {
            face.push([center(0), outer(0), outer(.79), center(1)]);
            turn(1, [...outer(.79), ...center(1)], [...outer(1.36), ...center(eye)],
                [...outer(2.08), ...inner(2.37)], [...outer(2.62), ...inner(3)],
                [...outer(3.61), ...inner(4)], [...outer(4.61), ...inner(5)]);
            face.push([outer(4.61), outer(5), inner(5)]);
        } else {
            face.push([center(0), outer(0), outer(.85), center(1.08)]);
            turn(1, [...outer(.85), ...center(1.08)], [...outer(1.54), ...center(eye)],
                [...outer(2.53), ...inner(2.91)], [...outer(3.57), ...inner(4)],
                [...outer(4.58), ...inner(5)], [...outer(5.53), ...inner(6)]);
            face.push([outer(5.53), outer(6), inner(6)]);
        }
        face.push([center(bar), inner(bar), inner(bar + 1), center(bar + 1)]);
    }
    return glyph(width);
}

// Both the small AND on a mezzanine sign and the ND at Woodhaven
// fit four courses. Keep the stems a full piece wide.
export function fourRowLetter(key: 'N' | 'D') {
    const { box, glyph, turn, face } = letterCuts();
    box(0, 0, 1, 4);
    if (key === 'N') {
        box(2, 0, 1, 4);
        face.push([[1, 0], [1.4, .8], [1, 1]]);
        turn(1, [1.4, .8, 1, 1], [1.8, 1.6, 1, 2], [2, 2, 1.2, 2.4], [2, 3, 1.6, 3.2]);
        face.push([[2, 3], [2, 4], [1.6, 3.2]]);
    } else {
        for (const y of [0, 3]) box(1, y, .63, 1);
        turn(1, [1.63, 0, 1.63, 1], [2.35, .29, 1.86, 1.21],
            [3, 1.15, 2, 1.63], [3, 2, 2, 2], [3, 2.77, 2, 2.37],
            [2.35, 3.71, 1.86, 2.79], [1.63, 4, 1.63, 3]);
    }
    return glyph(3);
}
