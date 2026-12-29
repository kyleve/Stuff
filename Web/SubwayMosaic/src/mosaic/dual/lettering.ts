import type { Glyph, Point, Polygon } from '../../rendering/geometry.ts';

// Four pieces share the center of the stop, surrounded by a dark collar.
function period(): Glyph {
    const face: Polygon[] = [], outline: Polygon[] = [];
    const octagon = (i: number, r: number): Point => [
        1.62 + r * Math.cos((i + .5) * Math.PI / 4),
        14.15 + r * Math.sin((i + .5) * Math.PI / 4),
    ];
    for (let i = 0; i < 8; i++) {
        outline.push([octagon(i, 1.72), octagon(i + 1, 1.72), octagon(i + 1, 3.22), octagon(i, 3.22)]);
    }
    for (const i of [0, 2, 4, 6]) face.push([[1.62, 14.15], octagon(i, 1.72), octagon(i + 1, 1.72), octagon(i + 2, 1.72)]);
    return { width: 3.3, face, outline };
}

export function serifLine(text: string, cut: (key: string, seed: number) => Glyph, gap: number) {
    let width = 0;
    const letters = Array.from(text, (key, i) => {
        const glyph = key === '.' ? period() : cut(key, 1931 + 43 * i);
        if (i) width += key === '.' ? .69 : text[i - 1] === ' ' || key === ' ' ? .42 : gap;
        const x = width;
        width += glyph.width;
        return { key, x, glyph };
    });
    return { width, letters };
}
