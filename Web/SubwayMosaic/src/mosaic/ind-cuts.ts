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
    function segment(a: Point, b: Point, c: Point, d: Point, lanes: number) {
        if (lanes === 1) face.push([a, b, d, c]);
        else {
            const p = middle(a, b), q = middle(c, d);
            face.push([a, p, q, c], [p, b, d, q]);
        }
    }
    function stroke(steps: number, lanes: number, cut: (t: number) => [Point, Point]) {
        let [a, b] = cut(0);
        for (let i = 1; i <= steps; i++) {
            const [c, d] = cut(i / steps);
            segment(a, b, c, d, lanes);
            a = c;
            b = d;
        }
    }
    // Penn's 3s have an irregular bend. Use the measured joints
    // around the turn, including the wedge where the two bowls meet.
    function turn(lanes: 1 | 2, ...joints: Cut[]) {
        for (let i = 1; i < joints.length; i++) {
            const [a, b, c, d] = joints[i - 1], [x, y, u, v] = joints[i];
            segment([a, b], [c, d], [x, y], [u, v], lanes);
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
    return { face, glyph, box, slash, stroke, turn };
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

    // The two bowls of S turn in opposite directions. Connect the
    // outside of the first bend to the inside of the second.
    function join(steps: number, [a, b]: [Point, Point], [c, d]: [Point, Point]) {
        const lerp = ([x, y]: Point, [u, v]: Point, t: number): Point => [x + (u - x) * t, y + (v - y) * t];
        stroke(steps, 2, t => [lerp(a, d, t), lerp(b, c, t)]);
    }

    return { ...cuts, diagonal, arc, join };
}

interface Inscription {
    width: number;
    letters: { x: number; glyph: { face: Polygon[] } }[];
}

export function inlay(width: number, unit: number, place: PlaceTile, align = (x: number) => x) {
    return function line({ letters, width: length }: Inscription, top: number, scale = 1) {
        const left = align((width - length * unit * scale) / 2);
        for (const { x, glyph } of letters) {
            for (const shape of glyph.face) {
                place(shape.map(([u, v]) => [left + (x + u) * unit * scale, (top + v * scale) * unit]), 'letter');
            }
        }
        return { left, right: left + length * unit * scale };
    };
}

interface Panel {
    cols: number;
    rows: number;
    courses: number;
    border?: 'single' | 'double';
    square?: boolean;
    align?: (x: number) => number;
}

// Four rows of border surround the glass. Stretch the horizontal pitch
// just enough to keep the outside joints on the white wall grid. Penn’s
// newer black edge adds half a wall tile outside the original surround.
export function glassField({ cols, rows, courses, border, align, square }: Panel, pitch: number, tile: PlaceTile) {
    const unit = courses * pitch / (rows + 8);
    const rim = 4 * unit;
    const width = Math.round((cols + 8) * unit / pitch) * pitch - 2 * rim;
    const height = rows * unit;
    const edge = border === 'double' ? pitch / 2 : 0;
    surround(width, height, 0, rim, rim, edge ? 'rim' : 'outer', tile);
    if (edge) surround(width, height, rim, edge, pitch, 'outer', tile);
    // Some single-line panels fill the rounded span with whole
    // squares. Others retain the planned cuts and stretch each joint.
    const across = square ? Math.round(width / unit) : cols;
    const draw = inlay(across, 1, glassGrid(across, rows, width / across, unit, tile), align);
    return { width, height, inset: rim + edge, unit, draw };
}

// Measure the inscription in pieces, then map the cuts to the actual
// widths and heights of the installed glass, including the border joints.
export function glassGrid(cols: number, rows: number, step: number, unit: number, tile: PlaceTile) {
    for (let j = 0; j < rows; j++) {
        for (let i = 0; i < cols; i++) tile(rectangle(i * step, j * unit, step, unit), 'field');
    }
    return (shape: Polygon) => tile(shape.map(([x, y]) => [x * step, y * unit]), 'letter');
}
