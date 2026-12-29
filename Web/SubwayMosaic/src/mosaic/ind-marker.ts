import { rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import { ordinalKeys, type Design } from './design.ts';
import { indGlyph } from './ind.ts';

// Both 7 Av at 53 St and the rebuilt 179 St track wall print the
// entire stop identifier on a single slab. Measurements in cap heights.
function glyph(key: string) {
    if (key === '7') {
        // The foot on the plate curves down to meet the baseline vertically.
        const face: Polygon = [
            [0, 0], [.61, 0], [.64, .14], [.54, .255], [.46, .38], [.39, .52], [.34, .66], [.30, .82], [.28, 1],
            [.10, 1], [.12, .81], [.16, .64], [.21, .49], [.29, .33], [.4, .16], [0, .16],
        ];
        return { width: .64, face: [face] };
    }
    const { width, face } = indGlyph(key, 0, 'print');
    return { width: width / 16, face: face.map(poly => poly.map(([x, y]): [number, number] => [x / 16, y / 16])) };
}

const mainCap = 1.12, smallCap = .48;

export function markerLine(text: string) {
    let width = 0;
    const keys = ordinalKeys(text);
    const letters = keys.map((key, i) => {
        // At 7 Av the small TH sits beside the stem, low on the plate.
        const scale = key.length === 2 ? .32 : 1;
        if (i) width += key.length === 2 && keys[i - 1] === '7' ? -.2 : .14 * scale;
        const x = width;
        const face: Polygon[] = [];
        for (const ch of key) {
            const letter = glyph(ch);
            if (width > x) width += .14 * scale;
            for (const poly of letter.face) face.push(poly.map(([u, v]) => [width + u * scale, 1 + (v - 1) * scale]));
            width += letter.width * scale;
        }
        return { key, x, width: width - x, face };
    });
    // The second line is much smaller, so it can hold more text.
    return { letters, width, target: width * smallCap / (mainCap + smallCap) };
}

// The same lettering fits printed posters, painted tiles and
// enamel signs. Return the faces before choosing the surface.
export function fittedMarker(text: string, left: number, top: number, width: number, height: number) {
    const line = markerLine(text);
    return line.letters.flatMap(({ face }) => face.map(mark =>
        mark.map(([u, v]): Point => [left + u * width / line.width, top + v * height])));
}

export function marker(design: Design, pitch: number, place: PlaceTile) {
    const two = !!design.line2;
    const rows = two ? 2 : 1.5;
    const lines = [{ ...markerLine(design.text), y: two ? .14 : .28, size: two ? mainCap : .94 }];
    if (design.line2) lines.push({ ...markerLine(design.line2), y: 1.36, size: smallCap });
    const columns = Math.max(2, Math.round(.24 + Math.max(...lines.map(line => line.width * line.size))));
    const ink: Polygon[] = [];
    for (const { letters, width, y, size } of lines) {
        const scale = Math.min(size, (columns - .24) / width);
        const start = (columns - width * scale) / 2;
        for (const { face } of letters) {
            for (const poly of face) ink.push(poly.map(([u, v]) => [(start + u * scale) / columns, (y + size * v) / rows]));
        }
    }
    const width = columns * pitch, height = rows * pitch;
    place(rectangle(0, 0, width, height), 'caption', 0, { print: ink });
    return { width, height, inset: 0 };
}
