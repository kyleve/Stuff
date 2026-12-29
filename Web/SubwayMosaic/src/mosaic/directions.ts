import type { View } from './layout.ts';
import type { Size } from '../rendering/size.ts';
import { isIndTablet } from './ind/frames.ts';
import type { Design } from './design.ts';
import { rectangle, type PlaceTile, type Polygon } from '../rendering/geometry.ts';
import { placeLine, typeset } from './lines.ts';
import { captionStrip, type CaptionGrid, type CaptionLine } from './caption.ts';
import { placeMotif } from './motifs.ts';

export function diamond(cx: number, cy: number, tile: PlaceTile) {
    for (const side of [-1, 1]) {
        for (const up of [-1, 1]) {
            for (let x = 0; x < 4; x++) {
                for (let y = 0; y < 4 - x; y++) {
                    const cut = rectangle(x, y, 1, 1);
                    if (x + y === 3) cut.splice(2, 1);
                    tile(cut.map(([u, v]) => [cx + side * u, cy + up * v]), x + y < 2 ? 'accent' : 'outer');
                }
            }
        }
    }
}

// Work from the point towards the shaft. Reflect the cuts for a right arrow.
function arrow(tip: number, cy: number, sign: number, tile: PlaceTile) {
    const cut = (shape: Polygon) => tile(shape.map(([u, v]) => [tip + sign * u, cy + v]), 'letter');
    for (const side of [-1, 1]) {
        for (let y = 0; y < 6; y++) {
            const a = side * y, b = side * (y + 1);
            for (const x of [y, y + 1.5]) {
                cut([[x, a], [x + 1, b], [x + 2.5, b], [x + 1.5, a]]);
            }
        }
        cut([[3, 0], [4, side], [5, side], [5, 0]]);
        for (let x = 5; x < 17; x++) cut(rectangle(x, 0, 1, side));
    }
}

// The IND labels are one row of black tiles with an arrowhead at one
// end and a notched tail at the other, as at 81 St–Museum of Natural History.
function indArrow(tip: number, cy: number, sign: number, head: boolean, tile: PlaceTile) {
    const end: Polygon = head
        ? [[0, 0], [7, -2.4], [7, -0.8], [11, -0.8], [11, 0.8], [7, 0.8], [7, 2.4]]
        : [[0, -2.4], [4, -0.8], [11, -0.8], [11, 0.8], [4, 0.8], [0, 2.4], [1.2, 0]];
    tile(end.map(([u, v]) => [tip + sign * u, cy + v]), 'ivory');
}

function strip(design: Design, tabletWidth: number) {
    const ind = design.style === 'ind';
    const scale = ind ? 1 / 3 : 0.625;
    const labels = (design.directions ?? []).map(({ text, arrow }) => {
        const line = typeset(text, design.style);
        const left = arrow === 'left' || arrow === 'both';
        const right = arrow === 'right' || arrow === 'both';
        const indEnds = ind && arrow !== 'none';
        const prefix = indEnds ? 12 : left ? 22 : 0;
        const suffix = indEnds ? 12 : right ? 22 : 0;
        const width = line.width * scale + prefix + suffix;
        return { line, left, right, prefix, width };
    });
    if (!labels.length) return;
    const total = labels.reduce((sum, label) => sum + label.width, 0);
    const height = ind ? 6 : 20;
    const padding = ind ? 1 : 7;
    const gap = ind ? 6 : 22;
    const minimum = total + 2 * padding + (labels.length - 1) * gap;
    // A pair of short directions can share the edges of the tablet above.
    // Keep longer labels readable by letting the strip extend past the frame.
    const span = labels.length === 2 && minimum > 0.72 * tabletWidth ? Math.max(tabletWidth, minimum) : minimum;
    const width = ind ? 6 * Math.ceil(minimum / 6) : Math.ceil(span);
    function draw(cx: number, cy: number, tile: PlaceTile) {
        const x = cx - width / 2;
        const y = cy - height / 2;
        if (ind) {
            for (let u = 0; u < width; u += 6) tile(rectangle(x + u, y, 6, 6), 'ink');
        } else {
            for (let u = 0; u < width; u++) {
                for (let v = 0; v < height; v++) {
                    const edge = Math.min(u, v, width - u - 1, height - v - 1);
                    tile(rectangle(x + u, y + v, 1, 1), edge === 0 ? 'outer' : edge === 1 ? 'rim' : 'field');
                }
            }
        }
        const space = labels.length === 1 ? 0 : width - total - 2 * padding;
        let start = x + (width - total - space) / 2;
        if (!ind && space) diamond(start + labels[0].width + space / 2, cy, tile);
        for (const { line, left, right, prefix, width: length } of labels) {
            if (ind && (left || right)) {
                indArrow(start, cy, 1, left, tile);
                indArrow(start + length, cy, -1, right, tile);
            } else {
                if (left) arrow(start, cy, 1, tile);
                if (right) arrow(start + length, cy, -1, tile);
            }
            const center = start + prefix + line.width * scale / 2;
            placeLine(line, center, cy, scale, ind ? (shape) => tile(shape, 'ivory') : tile);
            start += length + space;
        }
        return { x, y, width, height };
    }
    return { width, height, draw, offset: 0 };
}

export interface TabletLayout extends Size {
    inset: number;
    // The wall shows through the parts outside a shaped sign's grout beds.
    // Put the primary name first so Zoom can find it on a divided wall.
    beds?: View[];
    directionWidth?: number;
    // Joint widths are measured as a fraction of the glass pitch.
    glass?: {
        pitch: number | { field: number; letter: number };
        variation?: number;
        joints?: { field: number; letter: number };
    };
    // A wall can repeat the marks on a single row of printed squares.
    caption?: CaptionLine;
    captionGrid?: CaptionGrid;
}

function followsJoints(placement: CaptionGrid['placement']) {
    return placement === 'rightOnTie' || placement === 'towardArrow';
}

// Return the horizontal offset from the center of the tablet.
function exitCenter(
    design: Design, grid: CaptionGrid | undefined, tabletWidth: number, width: number, shift: number,
) {
    if (!grid || !isIndTablet(design.tablet)) return -shift;
    const { width: pitch, placement } = grid;
    const spare = Math.round((tabletWidth - width) / pitch);
    if (followsJoints(placement)) {
        // On the 34 Av exits the arrowhead is eight squares from the
        // frame and the tail is nine. At 46 St both arrows round right.
        const margin = spare / 2;
        const left = placement === 'towardArrow' && design.directions?.[0]?.arrow === 'left';
        const position = margin - shift / pitch;
        return ((left ? -Math.round(-position) : Math.round(position)) - margin) * pitch;
    }
    if (design.motif || placement === 'center') return -shift;
    // On the two-line tablets at Cathedral Parkway and Amsterdam
    // Avenue, the exit sits just right of center.
    if (placement === 'rightOfCenter' && design.directions?.length === 1 && width + 2 * pitch <= tabletWidth) {
        return (spare % 2 ? .5 : 1) * pitch;
    }
    if (!(spare % 2)) return 0;
    // Leave the spare column on the side the arrow points to.
    // At Fulton it stays on the right for both directions.
    const left = placement === 'leftOnTie' || design.directions?.[0]?.arrow === 'right';
    return (left ? -.5 : .5) * pitch;
}

export function placeExtras(design: Design, layout: TabletLayout, tile: PlaceTile) {
    const { width, height, inset, captionGrid, directionWidth: tabletWidth = width + 2 * inset } = layout;
    const cx = width / 2, top = height + inset;
    const band = captionGrid ? captionStrip(design, captionGrid) : strip(design, tabletWidth);
    const plaque = design.motif === 'beaver' || design.motif === 'stockade';
    const size = plaque ? 48 : design.motif === 'monarch' ? 38 : 32;
    const course = band && captionGrid?.brickCourse;
    const gap = course ?? captionGrid?.gap ?? captionGrid?.height ?? 12;
    const below = Math.max(design.motif ? size / 2 + 4 : 0, gap + (band?.height ?? 0) / 2);
    // An ornament can push the exit down. On a brick wall the
    // middle of the two-course bed straddles a joint. In Queens
    // the top and bottom of the square tiles follow the joints.
    let cy = top + below;
    if (course) cy = top + Math.ceil(below / course) * course;
    else if (band && design.motif && captionGrid && followsJoints(captionGrid.placement)) {
        const rows = Math.ceil((below - band.height / 2) / captionGrid.height);
        cy = top + rows * captionGrid.height + band.height / 2;
    }
    // Keep the wayfinding centered on long signs. If the artwork would
    // interfere, center both pieces together and leave a gap between them.
    const offset = band && design.motif ? Math.max(0, (band.width + 2 * size + 16 - tabletWidth) / 2) : 0;
    const shift = Math.min(offset, (size + 8) / 2);
    const dx = band ? exitCenter(design, captionGrid, tabletWidth, band.width, shift) + band.offset : 0;
    const stripBounds = band?.draw(cx + dx, cy, tile);
    if (design.motif) {
        const right = band ? Math.max(tabletWidth / 2 - size, band.width / 2 + dx + 8 + size / 2) : 0;
        // The plaque can sit beside an exit of fired squares or glass.
        // Only the cast panel and its relief get the wide ceramic bevel.
        const artwork: PlaceTile = plaque ? (shape, color, level) => tile(shape, color, level, { cast: true }) : tile;
        placeMotif(design.motif, cx + right, cy, size, artwork, [design.text, design.line2].join(' '));
    }
    return stripBounds;
}
