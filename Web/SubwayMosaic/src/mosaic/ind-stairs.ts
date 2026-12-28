import { rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import { ordinalKeys, type Design } from './design.ts';
import { inlay, letterCuts } from './ind-cuts.ts';
import type { StairArrow } from './ind/frames.ts';
import { indGlyph } from './ind.ts';

// The small signs by the stairs span two courses of square wall tile.
// One stroke is one piece thick, including the thin turns of O and S.
// https://commons.wikimedia.org/wiki/File:170th_Street_Station_02.jpg
export function stairGlyph(key: string) {
    const { glyph, face, box, stroke, slash } = letterCuts();
    function arc(x: number, y: number, r: number, start: number, end: number) {
        // The bends use narrower wedges than the straight strokes.
        const steps = Math.round(Math.abs(end - start) / 180 * Math.PI * (r + .65));
        stroke(steps, 1, t => {
            const angle = (start + (end - start) * t) * Math.PI / 180;
            const point = (radius: number): Point => [x + radius * Math.cos(angle), y + radius * Math.sin(angle)];
            return [point(r), point(r - 1)];
        });
    }
    function oval() {
        arc(2, 2, 2, 180, 360);
        box(0, 2, 1, 2);
        box(3, 2, 1, 2);
        arc(2, 4, 2, 0, 180);
    }

    switch (key) {
        case 'A': case 'V':
            for (const side of [-1, 1]) {
                const point = (t: number, inner: boolean): Point => {
                    const y = (inner ? 2.05 : 0) * (1 - t) + t * 6;
                    return [2.5 + side * ((inner ? 0 : .26) * (1 - t) + t * (inner ? 1.42 : 2.5)), key === 'A' ? y : 6 - y];
                };
                stroke(6, 1, t => [point(t, false), point(t, true)]);
            }
            const point = key === 'A' ? 0 : 6;
            face.push([[2.24, point], [2.76, point], [2.5, key === 'A' ? 2.05 : 3.95]]);
            if (key === 'A') box(1.32, 3.62, 2.36, 1);
            return glyph(5);
        case 'B':
            box(0, 0, 1, 6);
            for (const y of [0, 2.5, 5]) box(1, y, 1.85, 1);
            for (const y of [1.75, 4.25]) arc(2.25, y, 1.75, -90, 90);
            return glyph(4);
        case 'C': case 'G':
            arc(2, 2, 2, 180, 333);
            box(0, 2, 1, 2);
            arc(2, 4, 2, key === 'C' ? 26 : 0, 180);
            if (key === 'G') box(2.15, 3, 1.85, 1);
            return glyph(4);
        case 'D':
            box(0, 0, 1, 6);
            box(1, 0, 1, 1);
            arc(2, 2, 2, -90, 0);
            box(3, 2, 1, 2);
            arc(2, 4, 2, 0, 90);
            box(1, 5, 1, 1);
            return glyph(4);
        case 'E': case 'F':
            box(0, 0, 1, 6);
            box(1, 0, 2.7, 1);
            box(1, 2.48, 2.17, 1);
            if (key === 'E') box(1, 5, 2.7, 1);
            return glyph(3.7);
        case 'H': case 'N':
            box(0, 0, 1, 6);
            box(3, 0, 1, 6);
            if (key === 'H') box(1, 2.5, 2, 1);
            else slash(0, 0, 3, 6, 1);
            return glyph(4);
        case 'I': case '1':
            box(0, 0, 1, 6);
            return glyph(1);
        case 'J':
            box(2.5, 0, 1, 4.25);
            arc(1.75, 4.25, 1.75, 0, 165);
            return glyph(3.5);
        case 'K':
            box(0, 0, 1, 6);
            slash(3.15, 0, .25, 3.45, 1.23);
            slash(1.2, 2.56, 3.28, 6, 1.15);
            return glyph(4.43);
        case 'L':
            box(0, 0, 1, 6);
            box(1, 5, 2.5, 1);
            return glyph(3.5);
        case 'M':
            box(0, 0, 1, 6);
            box(5, 0, 1, 6);
            slash(0, 0, 2.5, 4.2, 1);
            slash(5, 0, 2.5, 4.2, 1);
            return glyph(6);
        case 'O': case '0': case 'Q':
            oval();
            if (key === 'Q') slash(1.92, 4.15, 3.32, 6.25, 1.15);
            return glyph(key === 'Q' ? 4.47 : 4);
        case 'P': case 'R':
            box(0, 0, 1, 6);
            box(1, 0, 1, 1);
            box(1, 3, 1, 1);
            arc(2, 2, 2, -90, 90);
            if (key === 'R') slash(1.57, 3.75, 3.25, 6, 1.23);
            return glyph(key === 'P' ? 4 : 4.48);
        case 'S':
            // Two fans of wedge-shaped tiles meet a short diagonal.
            arc(1.53, 1.53, 1.53, 129, 321);
            arc(1.72, 4.42, 1.58, -51, 139);
            stroke(3, 1, t => [[.567 + 1.517 * t, 2.719 + 1.25 * t], [1.196 + 1.52 * t, 1.942 + 1.25 * t]]);
            return glyph(3.3);
        case 'T':
            box(0, 0, 4, 1);
            box(1.5, 1, 1, 5);
            return glyph(4);
        case 'U':
            box(0, 0, 1, 4);
            box(3, 0, 1, 4);
            arc(2, 4, 2, 0, 180);
            return glyph(4);
        case 'W':
            slash(0, 0, 1.37, 6, 1);
            slash(2.56, 1, 1.37, 6, 1);
            slash(2.56, 1, 3.75, 6, 1);
            slash(5.12, 0, 3.75, 6, 1);
            return glyph(6.12);
        case 'X':
            slash(0, 0, 3.5, 6, 1.2);
            slash(3.5, 0, 0, 6, 1.2);
            return glyph(4.7);
        case 'Y':
            slash(0, 0, 1.75, 3.3, 1.15);
            slash(3.5, 0, 1.75, 3.3, 1.15);
            box(1.825, 3.3, 1, 2.7);
            return glyph(4.65);
        case 'Z':
            box(0, 0, 4, 1);
            slash(2.8, 1, 0, 5, 1.2);
            box(0, 5, 4, 1);
            return glyph(4);
        case '7':
            box(0, 0, 4, 1);
            stroke(6, 1, t => {
                const x = 1 + (1 - t) ** 2 * 1.83;
                return [[x, 1 + 5 * t], [x + 1.17 - .17 * t, 1 + 5 * t]];
            });
            return glyph(4);
        case 'TH':
            box(0, 0, 3, 1);
            box(1, 1, 1, 2);
            box(4, 0, 1, 3);
            box(5, 1, 1, 1);
            box(6, 0, 1, 3);
            box(.5, 4, 6, 1);
            return glyph(7);
        case '.':
            box(0, 5, 1, 1);
            return glyph(1);
        case ' ':
            return glyph(1.77);
        default: {
            const other = indGlyph(key, 0);
            for (const shape of other.face) face.push(shape.map(([x, y]) => [x * 3 / 8, y * 3 / 8]));
            return glyph(other.width * 3 / 8);
        }
    }
}

// At River Avenue the small TO is centered on the full-height STREET.
function prefix(key: string) {
    const { glyph, box, stroke } = letterCuts();
    if (key === 'T') {
        box(0, 1, 3, 1);
        box(1, 2, 1, 3);
    } else {
        for (const side of [-1, 1]) {
            stroke(6, 1, t => {
                const u = Math.cos(t * Math.PI), v = side * Math.sin(t * Math.PI);
                return [[1.5 + 1.5 * u, 3 + .5 * side + 1.5 * v], [1.5 + .5 * u, 3 + .5 * side + .5 * v]];
            });
        }
        box(0, 2.5, 1, 1);
        box(2, 2.5, 1, 1);
    }
    return glyph(3);
}

export function stairLine(text: string) {
    const keys = ordinalKeys(text);
    let width = 0;
    const letters = keys.map((key, index) => {
        const glyph = index < 2 && text.startsWith('TO ') ? prefix(key) : stairGlyph(key);
        const x = width + (index === 0 || key === '.' || keys[index - 1] === '7' && key === '0' ? 0 : 1);
        width = x + glyph.width;
        return { key, x, glyph };
    });
    return { width, letters };
}

// Each tip is two fans of glass. The tail is a notched rectangle
// two pieces high, centered on the single-course shaft.
export function stairArrow(
    cols: number, rows: number, direction: StairArrow, place: (shape: Polygon) => void,
    ends?: { margin: number; length: number },
) {
    const margin = ends?.margin ?? Math.max(3, Math.round(cols * (cols < 50 ? .108 : .09)));
    const end = ends?.length ?? Math.min(8, Math.floor((cols - 2 * margin) / 3));
    const both = direction === 'both' || direction === 'compact';
    const y = rows - (both ? 1.5 : 2);
    for (let i = margin + end; i < cols - margin - end; i++) place(rectangle(i, y - .5, 1, 1));
    function tip(head: boolean, flip: boolean) {
        const x = (t: number) => flip ? cols - margin - t : margin + t;
        function edge(u: number, side: number): Point {
            return [x(u), y + side * (head ? .23 + .88 * u / end : 1)];
        }
        // The narrow point uses full pieces before it splits into two rows.
        if (head) {
            for (let i = 0; i < 2; i++) place([edge(i, -1), edge(i + 1, -1), edge(i + 1, 1), edge(i, 1)]);
        }
        for (const side of [-1, 1]) {
            if (!head) {
                place([[x(.26), y], [x(1), y], edge(1, side), edge(.28, side), [x(0), y + .56 * side]]);
            }
            for (let i = head ? 2 : 1; i < end - 1; i++) {
                place([[x(i), y], [x(i + 1), y], edge(i + 1, side), edge(i, side)]);
            }
            place([[x(end - 1), y], [x(end), y], [x(end), y + .5 * side],
                [x(end - .54), y + (head ? 1.14 : 1) * side], edge(end - 1, side)]);
        }
    }
    tip(direction !== 'right', false);
    tip(direction !== 'left', true);
}

export function stairway(design: Design, direction: StairArrow, pitch: number, tile: PlaceTile) {
    const first = stairLine(design.text);
    const second = design.line2 ? stairLine(design.line2) : undefined;
    const lower = design.layout === 'subtitle' ? .75 : 1;
    const run = Math.max(first.width, (second?.width ?? 0) * lower);
    // The double arrow at 170 St sits in a four-brick opening. Ten
    // pieces span a long brick. Six fit a square tile at River Avenue.
    const compact = direction === 'compact';
    const both = compact || direction === 'both';
    const across = both ? 5 : 6;
    const cols = Math.max(4, Math.round((run + 8) / across)) * across;
    const rows = second ? 18 : compact ? 10 : 12;
    const unit = pitch / across;
    const width = cols * unit;
    for (let y = 0; y < rows; y++) {
        for (let x = 0; x < cols; x++) tile(rectangle(x * unit, y * unit, unit, unit), 'field');
    }
    const line = inlay(width, unit, tile);
    line(first, second ? .66 : compact ? .88 : both ? 2 : 1.28);
    if (second) line(second, 7.43 + 3 * (1 - lower), lower);
    stairArrow(cols, rows, direction, shape =>
        tile(shape.map(([x, y]) => [x * unit, y * unit]), 'letter'));
    // Orange pieces in the double arrow range from brick red to amber.
    // The brown, blue and green stairways have more uniform batches.
    return { width, height: rows * unit, inset: 0, glass: { pitch: unit, variation: both ? 1 : .35 } };
}
