import { rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import { diagonalCuts, type Cut } from './ind/letter-tools.ts';
import { surround } from './surround.ts';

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

// The small capitals on the two-line Eighth Avenue tablets use two
// parallel rows of glass, including around the inside of a bowl.
export function pairedCuts() {
    const cuts = letterCuts();
    const { stroke } = cuts;
    function diagonal(start: Cut, end: Cut) {
        const { steps, cut } = diagonalCuts(start, end);
        stroke(steps, 2, t => {
            const [x, y, u, v] = cut(t);
            return [[x, y], [u, v]];
        });
    }

    function arc(cx: number, cy: number, rx: number, ry: number, from: number, to: number) {
        const steps = Math.round((rx + ry + .4) * Math.PI * Math.abs(to - from) / 360);
        const cut = (t: number): [Point, Point] => {
            const a = (from + (to - from) * t) * Math.PI / 180;
            const point = (inset: number): Point => [cx + (rx - inset) * Math.cos(a), cy + (ry - inset) * Math.sin(a)];
            return [point(0), point(2)];
        };
        stroke(steps, 2, cut);
        return [cut(0), cut(1)];
    }

    return { ...cuts, diagonal, arc };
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

// Four rows of dark border surround the glass. Stretch the horizontal
// pitch just enough to keep the outside joints on the white wall grid.
export function glassField(cols: number, rows: 16 | 30, pitch: number, tile: PlaceTile) {
    const unit = (rows === 30 ? 7 : 4) * pitch / (rows + 8);
    const inset = 4 * unit;
    const width = Math.round((cols + 8) * unit / pitch) * pitch - 2 * inset;
    const height = rows * unit;
    const step = width / cols;
    surround(width, height, 0, inset, inset, 'outer', tile);
    for (let j = 0; j < rows; j++) {
        for (let i = 0; i < cols; i++) tile(rectangle(i * step, j * unit, step, unit), 'field');
    }
    const draw = inlay(cols, 1, (shape, color) => tile(shape.map(([x, y]) => [x * step, y * unit]), color));
    return { width, height, inset, unit, draw };
}
