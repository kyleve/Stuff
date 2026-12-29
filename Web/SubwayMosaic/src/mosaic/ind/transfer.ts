import type { PlaceTile } from '../../rendering/geometry.ts';
import type { Design } from '../design.ts';
import { glassGrid, inlay } from '../ind-cuts.ts';
import type { Frame, HighExit } from './frames.ts';
import { glassArrow } from './glass-arrow.ts';
import { transferRows } from './transfer-letters.ts';

interface Opening {
    across: number;
    courses: number;
    cols: number;
    rows: number;
}

// Sixteen glass pieces fit three wall tiles. The horizontal count
// rounds down on large panels. Small arrows use the nearest joint.
// At 65 St the resulting 64 × 21 field sits in a 12 × 4 opening.
// https://commons.wikimedia.org/wiki/File:Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-1.jpg
function panel(run: number, margin: number, courses: number, pitch: number, tile: PlaceTile) {
    const across = Math.max(4, Math.round((run + margin) * 3 / 16));
    const cols = (courses === 2 ? Math.round : Math.floor)(across * 16 / 3);
    const rows = Math.round(courses * 16 / 3);
    return field({ across, courses, cols, rows }, pitch, tile);
}

function field({ across, courses, cols, rows }: Opening, pitch: number, tile: PlaceTile) {
    const width = across * pitch;
    const height = courses * pitch;
    const unit = height / rows;
    const cut = glassGrid(cols, rows, width / cols, unit, tile);
    const bounds = { width, height, inset: 0, glass: { pitch: unit, variation: .12 } };
    return { cols, cut, bounds };
}

function inline(
    { upper, lower, reserve }: ReturnType<typeof transferRows>, short: boolean, arrow: 'left' | 'right', pitch: number, tile: PlaceTile,
) {
    const run = Math.max(upper.width + reserve, lower?.width ?? 0);
    const { cols, cut, bounds } = panel(run, 8, lower ? 3 : 2, pitch, tile);
    const top = lower ? short ? 2 : 1.5 : 2.5;
    // Center the street and its arrow as one unit. The line below
    // can use the full width of the panel, even on a left turn.
    const draw = inlay(cols - reserve, 1, cut, x => Math.round(x) + (arrow === 'left' ? reserve : 0));
    const { left, right } = draw(upper, top);
    const start = arrow === 'left' ? left - reserve : right + 2;
    glassArrow({ left: start, right: start + reserve - 2, y: top + 3, point: 9, tail: 0 }, arrow, cut);
    if (lower) inlay(cols, 1, cut, Math.round)(lower, short ? 9 : 8.5);
    return bounds;
}

// The Manhattan sign at Steinway fills the same twelve-by-four
// opening as 65 St with 62 × 20 pieces. The single line to Jamaica
// fills eight wall squares with a finer mesh of about 44 columns.
// https://www.nycsubway.org/perl/show?130079
// https://www.nycsubway.org/perl/show?130080
function steinway(
    { upper, lower, scale }: ReturnType<typeof transferRows>, arrow: 'left' | 'right', pitch: number, tile: PlaceTile,
) {
    const run = Math.max(upper.width, (lower?.width ?? 0) * scale);
    const panel = lower
        ? { density: 62 / 12, courses: 4, rows: 20, joint: .111,
            arrow: { y: 17.5, point: 7, tail: 7, cut: 'notch' as const } }
        : { density: 44 / 8, courses: 2, rows: 11, joint: .072,
            arrow: { y: 9, point: 8, tail: 6, cut: 'square' as const } };
    const across = Math.max(4, Math.round((run + 12) / panel.density));
    const cols = Math.round(across * panel.density);
    const { cut, bounds } = field({ across, courses: panel.courses, cols, rows: panel.rows }, pitch, tile);
    const draw = inlay(cols, 1, cut, Math.round);
    draw(upper, 1);
    if (lower) draw(lower, 12 - 3 * scale, scale);
    const shaft = cols - panel.arrow.point - panel.arrow.tail;
    const margin = Math.max(2, Math.round(shaft / 8));
    glassArrow({ ...panel.arrow, left: margin, right: cols - margin }, arrow, cut);
    const joints = { field: panel.joint, letter: .035 };
    return { ...bounds, glass: { ...bounds.glass, joints } };
}

// The two ends of the Spring Street underpass occupy twelve and
// fourteen squares respectively. The arrow on each wall is set in
// eleven rows of glass, with one clear row below the notched tail.
function underpass(
    { upper, lower, scale }: ReturnType<typeof transferRows>, arrow: 'left' | 'right', pitch: number, tile: PlaceTile,
) {
    const run = Math.max(upper.width, (lower?.width ?? 0) * scale);
    const density = arrow === 'left' ? 72 / 14 : 63 / 12;
    const across = Math.max(5, Math.round((run + 8.5) / density));
    const cols = Math.round(across * density);
    const rows = lower ? 21 : 11;
    const { cut, bounds } = field({ across, courses: lower ? 4 : 2, cols, rows }, pitch, tile);
    // The line shares the axis of the arrow, half a piece left
    // of the panel center. Uprights start on half-piece joints.
    const draw = inlay(cols - 1, 1, cut, x => Math.round(x * 2) / 2);
    draw(upper, lower ? 2 : 1);
    if (lower) draw(lower, 13 - 3 * scale, scale);
    const start = Math.round(cols / 9) + (arrow === 'left' ? -1 : 1);
    glassArrow({
        left: start, right: cols - start - 1, y: rows - 2, point: 7,
        tail: arrow === 'left' ? 8 : 7,
    }, arrow, cut);
    const joints = { field: .083, letter: .058 };
    return { ...bounds, glass: { pitch: bounds.glass.pitch, joints } };
}

function highArrow(variant: HighExit, direction: 'left' | 'right') {
    switch (variant) {
        case 'cranberry': return { left: 2, inset: 1, point: 7, tail: 6, cut: 'clipped' as const };
        case 'upper': return { left: 2, inset: 4, point: 8, tail: 8, cut: 'clipped' as const };
        case 'hotel': return { left: 3, inset: 2, point: 7, tail: 6, cut: 'split' as const };
        case 'paired': return {
            left: 3, inset: direction === 'left' ? 3 : 4,
            point: 7, tail: direction === 'left' ? 8 : 7, cut: 'split' as const,
        };
    }
}

// The two High Street destinations are separate installations with
// one column of exposed wall between them. A second caption adds a
// whole panel with its own arrow instead of widening the first one.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_03.jpg
function highExits(
    { upper, lower }: ReturnType<typeof transferRows>, { arrow, variant }: Extract<Frame, { setting: 'highExit' }>,
    pitch: number, tile: PlaceTile,
) {
    function exit(line: typeof upper, direction: 'left' | 'right', place: PlaceTile) {
        const margin = variant === 'cranberry' ? 5 : 6;
        // Reserve a shaft between the two ends, even for a single
        // initial. The glass count rounds to the nearest whole piece.
        const { inset, ...ends } = highArrow(variant, direction);
        const occupied = ends.left + ends.point + ends.tail + inset;
        const columns = (squares: number) => Math.round(squares * 5.4);
        let across = Math.max(4, Math.round((line.width + margin) / 5.4));
        while (columns(across) <= occupied) across++;
        const cols = columns(across);
        const { cut, bounds } = field({ across, courses: 2, cols, rows: 11 }, pitch, place);
        // The name at Cranberry starts three pieces in, but its
        // period sits just one piece from the right edge.
        const align = (x: number) => {
            if (variant === 'cranberry') return Math.min(Math.round(x) + 1, 2 * x - 1);
            return variant === 'hotel' ? Math.floor(x) : Math.round(x);
        };
        inlay(cols, 1, cut, align)(line, 1);
        glassArrow({ ...ends, right: cols - inset, y: 9 }, direction, cut);
        return { x: 0, y: 0, width: bounds.width, height: bounds.height };
    }
    const first = exit(upper, arrow, tile);
    const glass = { pitch: first.height / 11, joints: { field: .078, letter: .072 } };
    const bounds = { width: first.width, height: first.height, inset: 0, glass };
    if (!lower) return bounds;
    const x = first.width + pitch;
    const second = exit(lower, arrow === 'left' ? 'right' : 'left', (shape, material) =>
        tile(shape.map(([u, v]) => [u + x, v]), material));
    return { ...bounds, width: x + second.width, beds: [first, { ...second, x }] };
}

export function transfer(
    design: Design, frame: Extract<Frame, { form: 'transfer' }>, pitch: number, tile: PlaceTile,
) {
    const rows = transferRows(frame, design);
    const { arrow, setting } = frame;
    if (setting === 'highExit') return highExits(rows, frame, pitch, tile);
    if (setting === 'underpass') return underpass(rows, arrow, pitch, tile);
    if (setting === 'inline') return inline(rows, design.layout === 'subtitle', arrow, pitch, tile);
    if (setting === 'steinway') return steinway(rows, arrow, pitch, tile);
    const street = setting === 'street';
    const { upper: first, lower: second, scale } = rows;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const { cols, cut, bounds } = panel(run, second ? 12 : 9, second ? 4 : 2, pitch, tile);
    const draw = inlay(cols, 1, cut, street ? Math.round : x => Math.ceil(x) - 1);
    draw(first, second ? 2 : street ? 1 : 1.25);
    if (second) draw(second, 13 - 3 * scale, scale);
    // The numbered street panels have seven columns in each arrow
    // end and bring the tip closer to the edge of the opening.
    const margin = street && !second ? Math.max(2, Math.floor((cols - 24) / 8)) :
        Math.max(2, Math.round((cols - 16) / (second ? 8 : 7.5)));
    glassArrow({
        left: margin, right: cols - margin, y: second ? 18.5 : street ? 8.75 : 9,
        point: second ? 9 : street ? 7 : 8, tail: second || street ? 7 : 8,
    }, arrow, cut);
    return bounds;
}
