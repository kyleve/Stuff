import { random, rectangle, type Material, type PlaceTile, type Polygon } from '../rendering/geometry.ts';
import type { Design } from './design.ts';
import { placeLine, typeset } from './lines.ts';

const height = 24;

// The white capitals and the contour course around them are cut into
// the same glass as the hexagon. Its fine rim follows both sloping edges.
function hexagon(half: number, tile: PlaceTile) {
    for (let col = -half; col < half; col++) {
        const top = (x: number) => 1 + Math.min(3, Math.abs(x) / 3);
        const a = top(col), b = top(col + 1);
        for (const sign of [-1, 1]) {
            const edge = (y: number) => sign > 0 ? y : height - y;
            const strip = (l: number, r: number, u: number, v: number, color: Material) =>
                tile([[col, edge(l)], [col + 1, edge(r)], [col + 1, edge(v)], [col, edge(u)]], color);
            strip(a, b, a + .43, b + .43, 'letter');
            const start = Math.max(a, b) + .43;
            for (let row = Math.floor(start); row < height / 2; row++) {
                const left = Math.max(row, a + .43), right = Math.max(row, b + .43);
                strip(left, right, row + 1, row + 1, col === -half || col === half - 1 ? 'letter' : 'field');
            }
        }
    }
}

// A wall badge has a fixed space. An editable foreground panel can widen
// around its lettering while keeping its side panels the same size.
export function badge(text: string, tile: PlaceTile) {
    const line = typeset(text, 'dual');
    hexagon(9, tile);
    placeLine(line, 0, height / 2, Math.min(.75, 14 / line.width), tile);
}

// Pack large porcelain pieces between the narrow courses of glass. Split
// corners along either diagonal and let joints stop at the next large cut.
export function shards(start: number, end: number, roll: () => number, draw: (piece: Polygon) => void) {
    const cols = Math.round((end - start) / 2.5), width = (end - start) / cols;
    const depth = new Array<number>(cols).fill(0);
    for (let row = 0; row < 5; row++) {
        for (let col = 0; col < cols; col++) {
            if (depth[col] > row) continue;
            const across = depth[col + 1] === row && roll() < .7 ? 2 : 1;
            const down = row < 4 && roll() < .57 ? 2 : 1;
            depth.fill(row + down, col, col + across);
            const corners = rectangle(start + width * col, 6 + 2.4 * row, width * across, 2.4 * down);
            if (roll() < .29) {
                const [a, b, c, d] = roll() < .5 ? corners : [...corners.slice(1), corners[0]];
                draw([a, b, c]);
                draw([a, c, d]);
            } else draw(corners);
        }
    }
}

// Above the tracks a single character can identify a stop. The equivalent
// of a name tablet is the whole decorated bay, including both side panels.
// For longer custom names widen the hexagon and keep the side cuts intact.
export function trackPanel({ text, line2, layout, tablet }: Design, tile: PlaceTile) {
    const subtitle = layout === 'subtitle';
    const scale = line2 ? (subtitle ? .51 : .416) : .75;
    const first = typeset(text, 'dual');
    const second = line2 ? typeset(line2, 'dual') : undefined;
    const size = subtitle ? .325 : scale;
    // Solitary numerals are broader in the medallions than in a line
    // of text. Leave the tall, narrow serif B at its natural width.
    const stretch = !line2 && /^[0-9U]$/.test(text) ? 1.16 : 1;
    const run = Math.max(first.width * scale * stretch, (second?.width ?? 0) * size);
    const half = Math.ceil(Math.max(18, run + 5) / 2);
    const continuous = tablet === 'ribbon';
    const wing = continuous ? 66 : tablet === 'lozenges' ? 21 : 30;
    const center = half + wing;
    const width = 2 * center;
    // Neighboring stops have different cuts even when the bays share
    // dimensions. A change of pigment must leave every piece in place.
    const roll = random(8102 + 163 * text.charCodeAt(0));
    for (let x = 0; x < width; x++) {
        const end = Math.min(x, width - 1 - x);
        const aside = end >= 5 && end < wing - 5;
        for (let y = 0; y < height; y++) {
            const edge = Math.min(y, height - 1 - y);
            if (edge >= 6 && aside) continue;
            if (end >= wing && edge >= 5) continue;
            const border = edge === 1 || edge === 4 || (edge > 4 && (end === 4 || end === wing - 5));
            const dots = continuous && edge === 2 && aside && end % 20 < 2;
            tile(rectangle(x, y, 1, 1), dots ? 'letter' : border ? 'rim' : 'outer');
        }
    }
    for (const start of [5, width - wing + 5]) {
        const end = start + wing - 10;
        if (tablet === 'lozenges') {
            // At Union Square a dark diamond separates two groups of
            // triangles. Corner-to-center cuts meet like folded paper.
            const middle = (start + end) / 2;
            for (const y of [6, 12]) {
                const corners = rectangle(start, y, end - start, 6);
                corners.forEach((a, i) => tile([a, corners[(i + 1) % 4], [middle, y + 3]], i % 2 ? 'accent' : 'trim'));
            }
            for (const y of [9, 15]) tile([[start, 12], [middle, y], [end, 12]], 'field');
        } else shards(start, end, roll, piece => tile(piece, roll() < .35 ? 'accent' : 'trim'));
        for (const x of [start + 1, end - 1]) {
            tile([[x - 2, 2.7], [x, 1.65], [x + 2, 2.7], [x, 3.75]], 'rim');
        }
    }
    hexagon(half, (piece, material) => tile(piece.map(([x, y]) => [x + center, y]), material));
    const letters: PlaceTile = (piece, material) => tile(piece.map(([x, y]) => [x * stretch + center, y]), material);
    placeLine(first, 0, second ? (subtitle ? 8.8 : 8.1) : height / 2, scale, letters);
    if (second) placeLine(second, 0, subtitle ? 16.35 : 15.9, size, letters);
    return { width, height, inset: 0 };
}
