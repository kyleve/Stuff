import type { PlaceTile } from '../../rendering/geometry.ts';
import type { Design } from '../design.ts';
import { glassGrid, inlay } from '../ind-cuts.ts';
import { glassArrow } from './glass-arrow.ts';
import { transferLine } from './transfer-letters.ts';

// Sixteen glass pieces fit three wall tiles. The horizontal count
// rounds down and the vertical count rounds to the nearest course.
// At 65 St the resulting 64 × 21 field sits in a 12 × 4 opening.
// https://commons.wikimedia.org/wiki/File:Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-1.jpg
export function transfer(design: Design, arrow: 'left' | 'right', pitch: number, tile: PlaceTile) {
    // Single-line inscriptions fit a narrower A between adjacent capitals.
    const first = transferLine(design.text, !design.line2);
    const second = design.line2 ? transferLine(design.line2) : undefined;
    const scale = design.layout === 'subtitle' ? .8 : 1;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const across = Math.max(4, Math.round((run + (second ? 12 : 9)) * 3 / 16));
    const cols = Math.floor(across * 16 / 3);
    const rows = second ? 21 : 11;
    const width = across * pitch;
    const height = (second ? 4 : 2) * pitch;
    const unit = height / rows;
    const cut = glassGrid(cols, rows, width / cols, unit, tile);
    // The inscription begins on a whole joint, a little to the left
    // of center. The arrow is centered independently of the lettering.
    const draw = inlay(cols, 1, cut, x => Math.ceil(x) - 1);
    draw(first, second ? 2 : 1.25);
    if (second) draw(second, 13 - 3 * scale, scale);
    const margin = Math.max(2, Math.round((cols - 16) / (second ? 8 : 7.5)));
    const end = Math.min(8, Math.floor((cols - 2 * margin - 1) / 2));
    glassArrow({
        left: margin, right: cols - margin, y: second ? 18.5 : 9,
        point: second ? end + 1 : end, tail: second ? end - 1 : end,
    }, arrow, cut);
    return { width, height, inset: 0, glass: { pitch: unit, variation: .12 } };
}
