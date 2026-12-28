import { rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';

// Inlaid arrows use one- or two-piece strokes. Each lettering style
// specifies the cuts where a stroke turns or changes thickness.
export function letterCuts() {
    const face: Polygon[] = [];
    function box(x: number, y: number, w: number, h: number) {
        const cols = Math.round(w), rows = Math.round(h);
        for (let i = 0; i < cols; i++) {
            for (let j = 0; j < rows; j++) face.push(rectangle(x + i * w / cols, y + j * h / rows, w / cols, h / rows));
        }
    }
    function stroke(steps: number, lanes: number, cut: (t: number) => [Point, Point]) {
        let [a, b] = cut(0);
        for (let i = 1; i <= steps; i++) {
            const [c, d] = cut(i / steps);
            if (lanes === 1) face.push([a, b, d, c]);
            else {
                const p = middle(a, b), q = middle(c, d);
                face.push([a, p, q, c], [p, b, d, q]);
            }
            a = c;
            b = d;
        }
    }
    function middle([x, y]: Point, [u, v]: Point): Point {
        return [(x + u) / 2, (y + v) / 2];
    }
    function slash(x: number, y: number, u: number, v: number, w: number) {
        stroke(Math.round(Math.hypot(u - x, v - y)), Math.round(w), t => {
            const left = x + t * (u - x), top = y + t * (v - y);
            return [[left, top], [left + w, top]];
        });
    }
    function glyph(width: number) { return { face, width }; }
    return { face, glyph, box, slash, stroke };
}

interface Inscription {
    width: number;
    letters: { x: number; glyph: { face: Polygon[] } }[];
}

export function inlay(width: number, unit: number, place: PlaceTile) {
    return function line({ letters, width: length }: Inscription, top: number, scale = 1) {
        const left = (width - length * unit * scale) / 2;
        for (const { x, glyph } of letters) {
            for (const shape of glyph.face) {
                place(shape.map(([u, v]) => [left + (x + u) * unit * scale, (top + v * scale) * unit]), 'letter');
            }
        }
    };
}
