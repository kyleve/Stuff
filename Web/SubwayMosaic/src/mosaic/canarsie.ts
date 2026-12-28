import { random, rectangle, type Material, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import { trackPanelFrame, type CanarsieTablet, type Design, type Palette } from './design.ts';
import { placeLine, typeset } from './lines.ts';
import { trackPanel } from './canarsie-panel.ts';
import { pierLine } from './pier-letters.ts';
import { surround } from './surround.ts';

function blend(first: string, second: string, amount: number) {
    const a = parseInt(first.slice(1), 16), b = parseInt(second.slice(1), 16);
    return '#' + [16, 8, 0].map(shift =>
        Math.round(((a >> shift) & 255) * (1 - amount) + ((b >> shift) & 255) * amount)
            .toString(16).padStart(2, '0')).join('');
}

// On the Canarsie Line neighboring pieces can be entirely different
// glazes. Use the chosen swatches for both the blends and the solid cuts.
// A separate seed keeps glazing independent of joint and brush positions.
export function mixedGlass(
    { field, trim, outer, rim, accent, letter }: Pick<Palette, 'field' | 'trim' | 'outer' | 'rim' | 'accent' | 'letter'>,
    frame: CanarsieTablet, seed = 3830,
) {
    const draw = random(seed);
    const black = blend(field, '#0a0a11', .75);
    const shade = blend(field, black, .32);
    const mid = blend(field, accent, .35);
    const highlight = blend(field, letter, .12);
    const close = frame === 'interlocked';
    const glass = [field, shade, black, mid, highlight, accent];
    const panel = trackPanelFrame(frame);
    const pools: Partial<Record<Material, string[]>> = panel ? {
        field: [field, shade, highlight, shade, field, blend(field, outer, .2)],
        outer: [outer, outer, blend(outer, '#1c130b', .24), blend(outer, rim, .32)],
        rim: [rim, rim, blend(rim, outer, .35), blend(rim, letter, .22)],
        trim: [trim, trim, blend(trim, letter, .17), blend(trim, outer, .58), blend(trim, field, .56)],
        accent: [accent, blend(accent, '#72332b', .72), blend(accent, field, .61), blend(trim, accent, .6), blend(accent, '#89a8b4', .67)],
    } : {
        field: frame === 'mosaicPier' ? [black, accent, shade, rim, outer, field, black, highlight, field] :
            [...glass, field, shade, mid, blend(black, accent, .57), ...(close ? [black, accent] : [field, shade, mid, field, field])],
        outer: [outer, outer, blend(outer, '#1e1711', .15), blend(outer, rim, .23), blend(outer, trim, .22), blend(outer, accent, .4)],
        rim: close ? glass : [rim, rim, rim, blend(rim, trim, .45), blend(rim, letter, .35)],
        trim: [trim, trim, trim, blend(trim, letter, .24), blend(rim, trim, .4), blend(outer, trim, .58)],
        accent: close ? [field, black, accent, black, shade] : [black, shade, shade, mid, field],
    };
    return (material: Material) => {
        const pool = pools[material];
        if (pool) return pool[Math.floor(draw() * pool.length)];
    };
}

// The long shaft is a row of square pieces. Slanted cuts fan out into
// the feathers and the triangular point at opposite ends of the inlay.
function inlay(center: number, y: number, length: number, left: boolean, place: PlaceTile) {
    const span = Math.round(length);
    const head = Math.min(12, Math.floor(span * .24));
    const tail = Math.min(21, Math.floor(span * .32));
    const cut = (points: Polygon) => place(points.map(([u, v]) =>
        [center + (left ? 1 : -1) * (u - span / 2), y + v]), 'letter');
    for (let x = 0; x < head; x++) {
        const a = x / head, b = (x + 1) / head;
        for (const sign of [-1, 1]) {
            const edge = (t: number): Point => [(head - 1) * t, sign * t * 2.15];
            cut(x ? [[x, 0], [x + 1, 0], edge(b), edge(a)] : [[0, 0], [1, 0], edge(b)]);
        }
    }
    for (let x = head; x < span - tail; x++) cut(rectangle(x, -.65, 1, 1.3));
    for (let x = span - tail; x < span; x++) {
        cut(rectangle(x, -.65, 1, 1.3));
        for (const s of [-1, 1]) {
            cut([[x, .65 * s], [x + 1, .65 * s], [x + 2, 1.85 * s], [x + 1, 1.85 * s]]);
        }
    }
}

function inscription(text: string, frame: CanarsieTablet) {
    const line = typeset(text, 'dual');
    // At Montrose the A and V nest. The flared tips of V and E
    // almost touch. The rest of the name keeps its usual spacing.
    let kern = 0;
    for (const [i, letter] of line.letters.entries()) {
        const pair = text.slice(i - 1, i + 1);
        if (pair === 'AV') kern += frame === 'interlocked' ? 8.2 : 4;
        if (pair === 'VE') kern += frame === 'interlocked' ? 2.8 : 1.4;
        if (pair === 'ST') kern += 1.25;
        letter.x -= kern;
        if (letter.key !== ' ') continue;
        // First and Third Avenues omit the wedge. The arrows have a
        // gap after TO but retain the separator within the street name.
        const gap = frame === 'openWords' || ((frame === 'arrowLeft' || frame === 'arrowRight') && i === text.indexOf(' '));
        const wedge = (pieces: Polygon[]) => gap ? [] : pieces.map(piece => piece.map(([x, y]): Point =>
            [3.25 + (x - 3.25) * .72, 8 + (y - 8) * .72]));
        letter.glyph.face = wedge(letter.glyph.face);
        letter.glyph.outline = wedge(letter.glyph.outline);
    }
    return { ...line, width: line.width - kern };
}

export function canarsieTablet(frame: CanarsieTablet, design: Design, place: PlaceTile) {
    if (frame === 'mosaicPier') return pier(design, place);
    if (trackPanelFrame(frame)) return trackPanel(design, place);
    const arrow = frame === 'arrowLeft' || frame === 'arrowRight';
    const first = inscription(design.text, frame);
    const second = design.line2 ? inscription(design.line2, frame) : undefined;
    const scale = design.layout === 'subtitle' ? .65 : 1;
    const stretch = second ? 1.39 : frame === 'interlocked' ? 1.07 : 1.06;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const width = Math.ceil(Math.max(arrow ? 48 : 28, run * stretch + (arrow ? 7 : 13)));
    const height = 21 + (second ? Math.round(5 + 16 * scale) : 0) + (arrow ? 8 : 0);
    const inset = arrow ? 2 : 7;
    if (arrow) {
        surround(width, height, 0, 1, 1, 'rim', place);
        surround(width, height, 1, 1, 1, 'field', place);
    } else {
        // One broad colored cube lies between two fine glass courses.
        // The rectangular glazed blocks turn vertically at the ends.
        surround(width, height, 0, 1, 1, frame === 'interlocked' ? 'accent' : 'rim', place);
        surround(width, height, 1, 2, 2, 'trim', place);
        surround(width, height, 3, 1, 1, frame === 'interlocked' ? 'rim' : 'accent', place);
        surround(width, height, 4, 3, 6, 'outer', place);
    }
    const roll = random(167);
    for (let row = 0; row < height; row++) {
        for (let x = 0; x < width;) {
            const step = !x && row % 2 ? .6 : .92 + .41 * roll();
            const w = width - x - step < .51 ? width - x : step;
            place(rectangle(x, row, w, 1), 'field');
            x += w;
        }
    }
    const letters: PlaceTile = (piece, material) => place(piece.map(([x, y]) =>
        [width / 2 + (x - width / 2) * stretch, y]), material === 'field' ? 'accent' : material);
    placeLine(first, width / 2, 10.5, 1, letters);
    if (second) placeLine(second, width / 2, 24 + 8 * scale, scale, letters);
    if (arrow) inlay(width / 2, height - 4.2, width * .73, frame === 'arrowLeft', place);
    return { width, height, inset };
}

// On the Bushwick pillars the glass is coarse. Five full pieces stand
// behind a letter. Only the slivers forming the strokes are cut finer.
function pier(design: Design, place: PlaceTile) {
    const first = pierLine(design.text);
    const second = design.line2 ? pierLine(design.line2) : undefined;
    const scale = design.layout === 'subtitle' ? .625 : 1;
    const pitch = 3.2;
    const columns = Math.ceil(Math.max(first.width, (second?.width ?? 0) * scale)) + 2;
    const rows = 9 + (second ? Math.round(4 + 5 * scale) : 0);
    const width = columns * pitch, height = rows * pitch;
    surround(width, height, 0, pitch, pitch, 'outer', place);
    for (let y = 0; y < rows; y++) {
        for (let x = 0; x < columns; x++) place(rectangle(x * pitch, y * pitch, pitch, pitch), 'field');
    }
    first.draw(width / 2, 2 * pitch, pitch, place);
    second?.draw(width / 2, height - pitch * (2 + 5 * scale), pitch * scale, place);
    return { width, height, inset: pitch };
}
