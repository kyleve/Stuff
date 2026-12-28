import type { PlaceTile } from '../../rendering/geometry.ts';
import type { Design } from '../design.ts';
import { glassGrid, inlay } from '../ind-cuts.ts';
import type { Frame } from './frames.ts';
import { inlineLetters } from './inline-letters.ts';
import { glassArrow } from './glass-arrow.ts';
import { transferLine } from './transfer-letters.ts';

// Sixteen glass pieces fit three wall tiles. The horizontal count
// rounds down on large panels. Small arrows use the nearest joint.
// At 65 St the resulting 64 × 21 field sits in a 12 × 4 opening.
// https://commons.wikimedia.org/wiki/File:Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-1.jpg
function panel(run: number, margin: number, courses: number, pitch: number, tile: PlaceTile) {
    const across = Math.max(4, Math.round((run + margin) * 3 / 16));
    const cols = (courses === 2 ? Math.round : Math.floor)(across * 16 / 3);
    const rows = Math.round(courses * 16 / 3);
    const width = across * pitch;
    const height = courses * pitch;
    const unit = height / rows;
    const cut = glassGrid(cols, rows, width / cols, unit, tile);
    const bounds = { width, height, inset: 0, glass: { pitch: unit, variation: .12 } };
    return { cols, cut, bounds };
}

function inline(design: Design, arrow: 'left' | 'right', pitch: number, tile: PlaceTile) {
    const { upper, lower: subtitle, reserve } = inlineLetters(design.layout);
    const heading = upper(design.text);
    const short = design.layout === 'subtitle';
    const lower = design.line2 ? subtitle(design.line2) : undefined;
    const run = Math.max(heading.width + reserve, lower?.width ?? 0);
    const { cols, cut, bounds } = panel(run, 8, lower ? 3 : 2, pitch, tile);
    const top = lower ? short ? 2 : 1.5 : 2.5;
    // Center the street and its arrow as one unit. The line below
    // can use the full width of the panel, even on a left turn.
    const draw = inlay(cols - reserve, 1, cut, x => Math.round(x) + (arrow === 'left' ? reserve : 0));
    const { left, right } = draw(heading, top);
    const start = arrow === 'left' ? left - reserve : right + 2;
    glassArrow({ left: start, right: start + reserve - 2, y: top + 3, point: 9, tail: 0 }, arrow, cut);
    if (lower) inlay(cols, 1, cut, Math.round)(lower, short ? 9 : 8.5);
    return bounds;
}

export function transfer(
    design: Design, { arrow, shaft }: Extract<Frame, { form: 'transfer' }>, pitch: number, tile: PlaceTile,
) {
    if (shaft === 'inline') return inline(design, arrow, pitch, tile);
    const street = shaft === 'street';
    const first = transferLine(design.text, street ? 'street' : design.line2 ? 'wide' : 'narrow');
    const second = design.line2 ? transferLine(design.line2, street ? 'street' : 'wide') : undefined;
    const scale = design.layout === 'subtitle' ? .8 : 1;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const { cols, cut, bounds } = panel(run, second ? 12 : 9, second ? 4 : 2, pitch, tile);
    const draw = inlay(cols, 1, cut, street ? Math.round : x => Math.ceil(x) - 1);
    draw(first, second ? 2 : street ? 1 : 1.25);
    if (second) draw(second, 13 - 3 * scale, scale);
    // The numbered street panels have seven columns in each arrow
    // end and bring the tip closer to the edge of the opening.
    const margin = street && !second ? Math.max(2, Math.floor((cols - 24) / 8)) :
        Math.max(2, Math.round((cols - 16) / (second ? 8 : 7.5)));
    const end = Math.min(street && !second ? 7 : 8, Math.floor((cols - 2 * margin - 1) / 2));
    glassArrow({
        left: margin, right: cols - margin, y: second ? 18.5 : street ? 8.75 : 9,
        point: second ? end + 1 : end, tail: second ? end - 1 : end,
    }, arrow, cut);
    return bounds;
}
