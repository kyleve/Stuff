import { random, rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import { canarsieArrow, trackPanelFrame, type CanarsieTablet, type Design } from './design.ts';
import { nameLine, placeLine } from './lines.ts';
import { trackPanel } from './canarsie-panel.ts';
import { pierLine } from './pier-letters.ts';
import { surround } from './surround.ts';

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

export function canarsieTablet(frame: CanarsieTablet, design: Design, place: PlaceTile) {
    if (frame === 'mosaicPier') return pier(design, place);
    if (trackPanelFrame(frame)) return trackPanel(design, place);
    const arrow = canarsieArrow(frame);
    const first = nameLine(design.text, design);
    const second = design.line2 ? nameLine(design.line2, design) : undefined;
    const scale = design.layout === 'subtitle' ? .65 : 1;
    const close = frame === 'interlocked';
    const stretch = second ? 1.39 : close ? 1.026 : 1.06;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    // Leave ten pieces of blue glass after the tiny stop at Montrose.
    // The full tablet ends on a joint between white wall squares.
    const width = close ? 7 * Math.ceil((run * stretch + 24) / 7)
        : Math.ceil(Math.max(arrow ? 48 : 28, run * stretch + (arrow ? 7 : 13)));
    const height = 21 + (second ? Math.round(5 + 16 * scale) : 0) + (arrow ? 8 : 0);
    const inset = arrow ? 2 : 7;
    if (arrow) {
        surround(width, height, 0, 1, 1, 'rim', place);
        surround(width, height, 1, 1, 1, 'field', place);
    } else {
        // One broad colored cube lies between two fine glass courses.
        // The rectangular glazed blocks turn vertically at the ends.
        surround(width, height, 0, 1, 1, close ? 'accent' : 'rim', place);
        surround(width, height, 1, 2, 2, 'trim', place);
        surround(width, height, 3, 1, 1, close ? 'rim' : 'accent', place);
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
    const letters: PlaceTile = (piece, material) => place(piece.map(([x, y]) => [
        width / 2 + (x - width / 2) * stretch,
        close && !second ? 10.5 + .91 * (y - 10.5) : y,
    ]), material === 'field' ? 'accent' : material);
    placeLine(first, width / 2, 10.5, 1, letters);
    if (second) placeLine(second, width / 2, 24 + 8 * scale, scale, letters);
    if (arrow) inlay(width / 2, height - 4.2, width * .73, frame === 'arrowLeft', place);
    return { width, height, inset, glass: close ? { pitch: 1, joints: { field: .071, letter: .081 } } : undefined };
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
