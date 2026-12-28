import { rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import type { Design } from './design.ts';
import { indGlyph } from './ind.ts';

// The Jamaica concourse panel fills twelve upright tiles by two. Its
// eight-course letters use much finer glass than the plum field behind them.
// https://forgotten-ny.com/2025/07/passionist-retreat-house-sign/
export const passagePitch = 9;

function guideGlyph(key: string) {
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
    // The photos show double vertical strokes and single horizontal strokes.
    // Change the width smoothly through each quarter of a bowl.
    function corner(x: number, y: number, left: boolean, top: boolean) {
        stroke(3, 2, t => {
            const dx = Math.cos(t * Math.PI / 2) * (left ? -1 : 1);
            const dy = Math.sin(t * Math.PI / 2) * (top ? -1 : 1);
            return [[x + 2.45 * dx, y + 2 * dy], [x + .45 * dx, y + dy]];
        });
    }
    function end(top: boolean) {
        const y = top ? 2 : 6;
        corner(2.45, y, true, top);
        corner(3.55, y, false, top);
        box(2.45, top ? 0 : 7, 1.1, 1);
    }
    function glyph(width: number) { return { face, width }; }

    switch (key) {
        case 'M':
            box(0, 0, 1, 8);
            box(5.5, 0, 2, 8);
            slash(0, 0, 2.65, 3.8, 1.55);
            slash(5.5, 0, 2.65, 3.8, 1.55);
            return glyph(7.5);
        case 'O': case 'U': case 'Q': case '0':
            if (key !== 'U') end(true);
            for (const x of [0, 4]) box(x, key === 'O' ? 2 : 0, 2, key === 'O' ? 4 : 6);
            end(false);
            if (key === 'Q') {
                slash(3.05, 5.75, 5.4, 8.5, 1.3);
                return glyph(6.7);
            }
            return glyph(6);
        case 'N':
            box(0, 0, 1, 8);
            box(5, 0, 1, 8);
            slash(0, 0, 4, 8, 2);
            return glyph(6);
        case 'A':
            slash(2.45, 0, 0, 8, 1);
            slash(2.45, 0, 4.85, 8, 2);
            box(1.45, 5, 3.3, 1);
            return glyph(6.85);
        case 'S':
            for (const turn of [false, true]) {
                const xy = (x: number, y: number): Point => turn ? [5.4 - x, 8 - y] : [x, y];
                for (let i = 0; i < 3; i++) {
                    face.push([xy(2.4 + i, 0), xy(3.4 + i, 0), xy(3.4 + i, 1), xy(2.4 + i, 1)]);
                }
                stroke(4, 2, t => {
                    const a = t * Math.PI * .77;
                    return [xy(2.4 - 2.4 * Math.sin(a), 2 - 2 * Math.cos(a)),
                        xy(2.4 - .55 * Math.sin(a), 1.6 - .6 * Math.cos(a))];
                });
            }
            stroke(5, 2, t => [[.81 + 2.55 * t, 3.5 + 2.45 * t], [2.04 + 2.55 * t, 2.05 + 2.45 * t]]);
            return glyph(5.4);
        case 'T':
            box(0, 0, 6, 1);
            box(2, 1, 2, 7);
            return glyph(6);
        case 'E': case 'F':
            box(0, 0, 2, 8);
            box(2, 0, 2.4, 1);
            box(2, 3.5, 2.15, 1);
            if (key === 'E') box(2, 7, 2.4, 1);
            return glyph(4.4);
        case 'R': case 'P': case 'D':
            box(0, 0, 2, 8);
            box(2, 0, 1.55, 1);
            corner(3.55, 2, false, true);
            if (key === 'D') box(4, 2, 2, 4);
            corner(3.55, key === 'D' ? 6 : 2, false, false);
            box(2, key === 'D' ? 7 : 3, 1.55, 1);
            if (key === 'R') slash(2.2, 4, 4.1, 8, 2);
            return glyph(6);
        case 'Y':
            slash(0, 0, 2.5, 4, 2.25);
            slash(6, 0, 3.25, 4, 1.1);
            box(2.5, 4, 2, 4);
            return glyph(7.1);
        case 'H':
            box(0, 0, 2, 8);
            box(4, 0, 2, 8);
            box(2, 3.5, 2, 1);
            return glyph(6);
        // Carry the contrast between stems and hairlines through the
        // other capitals, including those absent from the inscription.
        case 'B':
            box(0, 0, 2, 8);
            for (const y of [0, 4]) {
                box(2, y, 1.55, 1);
                box(2, y + 3, 1.55, 1);
                corner(3.55, y + 2, false, true);
                corner(3.55, y + 2, false, false);
            }
            return glyph(6);
        case 'C': case 'G':
            box(0, 2, 2, 4);
            end(true);
            end(false);
            if (key === 'G') {
                box(3.15, 4, 2.85, 1);
                box(4, 5, 2, 1);
            }
            return glyph(6);
        case 'I': case 'L':
            box(0, 0, 2, 8);
            if (key === 'L') box(2, 7, 2.6, 1);
            return glyph(key === 'I' ? 2 : 4.6);
        case 'J':
            box(4, 0, 2, 6);
            end(false);
            return glyph(6);
        case 'K':
            box(0, 0, 2, 8);
            slash(4.9, 0, 1.6, 4.5, 1.25);
            slash(1.65, 3.65, 4.65, 8, 2);
            return glyph(6.65);
        case 'V': case 'W':
            for (const offset of key === 'W' ? [0, 5] : [0]) {
                slash(offset, 0, offset + 2.7, 8, 2);
                slash(offset + 5.55, 0, offset + 3.15, 8, 1.2);
            }
            return glyph(key === 'W' ? 11.75 : 6.75);
        case 'X':
            slash(0, 0, 4.8, 8, 2.1);
            slash(5.7, 0, 0, 8, 1.25);
            return glyph(6.95);
        case 'Z':
            box(0, 0, 6, 1);
            slash(3.9, 1, .05, 7, 2);
            box(0, 7, 6, 1);
            return glyph(6);
        case ' ':
            return glyph(5.4);
        default: {
            // Use IND numerals and punctuation for custom directions.
            const other = indGlyph(key, key.charCodeAt(0));
            for (const shape of other.face) face.push(shape.map(([x, y]) => [x / 2, y / 2]));
            return glyph(other.width / 2);
        }
    }
}

export function guideLine(text: string) {
    let width = 0;
    const letters = Array.from(text, key => {
        const glyph = guideGlyph(key);
        const x = width ? width + 1.15 : 0;
        width = x + glyph.width;
        return { key, x, glyph };
    });
    return { letters, width };
}

export function concourse(design: Design, place: PlaceTile) {
    const first = guideLine(design.text);
    const second = design.line2 ? guideLine(design.line2) : undefined;
    const lower = design.layout === 'subtitle' ? .8 : 1;
    const run = Math.max(first.width, (second?.width ?? 0) * lower);
    const height = passagePitch * 3, unit = height / 32;
    const width = Math.max(5, Math.round((run + 10) * unit / passagePitch)) * passagePitch;
    const cols = Math.round(width / height * 20);
    for (let row = 0; row < 20; row++) {
        for (let col = 0; col < cols; col++) {
            place(rectangle(col * width / cols, row * height / 20, width / cols, height / 20), 'field');
        }
    }
    function line({ letters, width: length }: ReturnType<typeof guideLine>, top: number, scale: number) {
        const left = (width - length * unit * scale) / 2;
        for (const { x, glyph } of letters) {
            for (const shape of glyph.face) {
                place(shape.map(([u, v]) => [left + (x + u) * unit * scale, (top + v * scale) * unit]), 'letter');
            }
        }
    }
    line(first, second ? 5.5 : 10, 1);
    if (second) line(second, 15.25 + 4 * (1 - lower), lower);

    const span = Math.round(.65 * width / unit), head = 13;
    const sign = design.tablet === 'indGuideLeft' ? 1 : -1;
    // The point and shaft sit slightly toward the tail end of the panel.
    const center = width / 2 + sign * 1.25 * unit;
    function mark(shape: Polygon) {
        place(shape.map(([x, y]) => [center + (x - span / 2) * sign * unit, (27.25 + y) * unit]), 'letter');
    }
    for (const side of [-1, 1]) {
        for (let x = 0; x < span; x++) {
            if (x >= head) {
                mark(rectangle(x, 0, 1, side));
                continue;
            }
            const edge = (t: number, lane: number): Point =>
                [t - lane * .85 * (t / head), side * (.35 + 2.15 * t / head) * lane];
            for (const lane of [0, .5]) mark([edge(x, lane), edge(x + 1, lane), edge(x + 1, lane + .5), edge(x, lane + .5)]);
        }
    }
    return { width, height, inset: 0 };
}
