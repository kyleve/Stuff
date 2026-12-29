import type { Point, Polygon } from '../rendering/geometry.ts';
import type { Mosaic, Origin, Tile, View } from './layout.ts';

const { min, max, ceil } = Math;
const distanceLimit = 64;

// Grout sorts after every tile. Keeping its ID in the signed 32-bit
// range speeds up WebKit’s distance pass on columns with exposed grout.
export const grout = 0x7fffffff;

// A larger texture moves the origin by whole pixels. Carry the
// original pitch through every pass. Recomputing it after padding
// can move a half-pixel shadow or a blur radius across a rounding tie.
export function pixelGrid({ x, y, width }: View, columns: number, rows: number) {
    // Aspect-ratio math can differ by a few last-place bits even
    // when two exports have the same scale. Keep subpixel precision
    // while making discrete choices stable at their thresholds.
    const pitch = Number((columns / width).toPrecision(13));
    return { x, y, columns, rows, pitch };
}

export type PixelGrid = ReturnType<typeof pixelGrid>;

function crossing(a: Point, b: Point, y: number, left: number, pitch: number, width: number) {
    const x = a[0] + ((b[0] - a[0]) * (y - a[1])) / (b[1] - a[1]);
    return max(0, min(width, (x - left) * pitch));
}

// Keep the crossings in pixel coordinates until the caller chooses
// its samples. A loop inside a letter leaves an even-odd hole.
function crossings(hits: number[], shape: Polygon, y: number, left: number, pitch: number, width: number) {
    hits.length = 0;
    let prev = shape[shape.length - 1];
    for (const pt of shape) {
        if ((pt[1] > y) !== (prev[1] > y)) {
            hits.push(crossing(pt, prev, y, left, pitch, width));
        }
        prev = pt;
    }
    if (hits.length === 2) {
        if (hits[0] > hits[1]) {
            const first = hits[0];
            hits[0] = hits[1];
            hits[1] = first;
        }
    } else if (hits.length > 2) hits.sort((a, b) => a - b);
}

// Use the same inside rule for the brush and the finer material samples.
// The caller selects the pixel pitch and which pieces to project.
export function scanlines(
    tiles: Tile[], view: Origin, pitch: number, width: number, height: number,
    span: (id: number, start: number, end: number) => void,
) {
    const hits: number[] = [];
    return function fill(id: number) {
        const { shape } = tiles[id];
        let top = height,
            bottom = 0,
            left = width,
            right = 0;
        for (const [x, y] of shape) {
            const u = (x - view.x) * pitch,
                v = (y - view.y) * pitch;
            top = min(top, v);
            bottom = max(bottom, v);
            left = min(left, u);
            right = max(right, u);
        }
        // A tight crop can leave entire boards and benches
        // outside the view. Avoid scanning rows past the last pixel.
        if (right <= 0 || left >= width || left >= right) return;
        const end = min(height, bottom - .5);
        for (let row = max(0, ceil(top - .5)); row < end; row++) {
            const y = view.y + (row + 0.5) / pitch;
            crossings(hits, shape, y, view.x, pitch, width);
            for (let j = 1; j < hits.length; j += 2) {
                span(id, row * width + ceil(hits[j - 1] - .5), row * width + ceil(hits[j] - .5));
            }
        }
    };
}

export function rasterPadding(pitch: number) {
    // A crop through a tile can hide the joint that shades its edge.
    // Even the broad wear on the benches falls off within four units.
    // Normals sample one pixel farther. A raised piece can cast a
    // shadow beyond the reach of the distance transform at high zoom.
    const shadow = max(1, Math.round(pitch * .48));
    const pad = max(shadow, min(distanceLimit, ceil(4 * pitch)) + 1);
    return { pad, shadow };
}

// Scan the polygons back to front. Unlike a stroked grid, an ID buffer only
// leaves a joint where two *visible* pieces meet, including around cut tiles.
export function rasterize(mosaic: Mosaic, view: PixelGrid, wall: boolean) {
    const { columns: width, rows: height, pitch } = view;
    const { pad, shadow } = rasterPadding(pitch);
    const stride = width + 2 * pad;
    const first = pad * (stride + 1);
    const origin = { x: view.x - pad / pitch, y: view.y - pad / pitch };
    // Two long lines, a sign strip and wallpaper can exceed 65,535 pieces.
    const ids = new Uint32Array(stride * (height + 2 * pad)).fill(grout);
    const fill = scanlines(mosaic.tiles, origin, pitch, stride, height + 2 * pad,
        (id, start, end) => ids.fill(id, start, end));
    // Pigment leaves the wall's IDs, bevels and normals intact. We
    // only need its horizontal runs inside the visible rectangle.
    const stencil: [id: number, start: number, end: number][] = [];
    const mark = scanlines(mosaic.tiles, view, pitch, width, height, (id, start, end) => stencil.push([id, start, end]));
    const faces: number[] = [];
    mosaic.tiles.forEach((tile, id) => {
        if (printed(tile) || (!wall && tile.material === 'wall')) return;
        if (tile.stencil) mark(id);
        else fill(id);
        if (id + 1 < mosaic.tiles.length && printed(mosaic.tiles[id + 1])) faces.push(id);
    });
    const d = distances(ids, stride);
    // An opaque pixel holds a mixture of pigment and the glaze below
    // it. The lighting pass fills the remaining pixels from tile RGB.
    const pixels = new Uint8ClampedArray(width * height * 4);
    const field = { ids, first, stride };
    if (faces.length) printInk(mosaic, view, field, pixels, faces);
    return { field, pixels, d, stencil, shadow };
}

export interface PieceMap {
    ids: Uint32Array<ArrayBuffer>;
    stride: number;
    first: number;
}

// Pack only after shading has read the neighboring IDs. A second
// full pick map would cost 64 MiB for a 4096-square export.
export function packIDs({ ids, first, stride }: PieceMap, width: number, height: number) {
    for (let row = 0; row < height; row++) {
        const start = first + row * stride;
        ids.copyWithin(row * width, start, start + width);
    }
    return ids.subarray(0, width * height);
}

// An enamel plate can contain hundreds of paths. Keep only the
// edges crossing this scanline, including both loops of each counter.
function inscription(tiles: Tile[], face: number) {
    const edges: { id: number; a: Point; b: Point; top: number; bottom: number; x: number }[] = [];
    let end = face + 1;
    let top = Infinity, bottom = -Infinity, left = Infinity, right = -Infinity;
    while (end < tiles.length && printed(tiles[end])) {
        const { shape } = tiles[end];
        let b = shape[shape.length - 1];
        for (const a of shape) {
            if (a[1] !== b[1]) edges.push({ id: end, a, b, top: min(a[1], b[1]), bottom: max(a[1], b[1]), x: 0 });
            left = min(left, a[0]);
            right = max(right, a[0]);
            top = min(top, a[1]);
            bottom = max(bottom, a[1]);
            b = a;
        }
        end++;
    }
    edges.sort((a, b) => a.top - b.top);
    const active: typeof edges = [];
    let next = 0;
    function at(y: number, x: number, pitch: number, width: number) {
        while (next < edges.length && edges[next].top <= y) active.push(edges[next++]);
        let n = 0;
        for (const edge of active) {
            if (edge.bottom <= y) continue;
            edge.x = crossing(edge.a, edge.b, y, x, pitch, width);
            active[n++] = edge;
        }
        active.length = n;
        if (n > 1) active.sort((a, b) => a.x - b.x);
        return active;
    }
    return { end, left, right, top, bottom, at };
}

// Each inked face is followed by its editable strokes. Sample several
// heights within the pixel. Along each row integrate the exact distance
// occupied by each color, so a thin upright cannot disappear between taps.
// An odd count keeps an exact center sample for picking.
const samples = 9;

function printInk(
    { tiles }: Mosaic, view: PixelGrid,
    field: PieceMap, pixels: Uint8ClampedArray, faces: number[],
) {
    const { columns: width, rows: height, pitch } = view;
    const sums = new Float64Array((width + 2) * 3);
    const inside = new Set<number>();

    for (const face of faces) {
        const { left, right, top, bottom, end, at } = inscription(tiles, face);
        const first = max(0, Math.floor((left - view.x) * pitch)), last = min(width, ceil((right - view.x) * pitch));
        if (first >= last) continue;
        const startRow = max(0, Math.floor((top - view.y) * pitch));
        const stop = min(height, (bottom - view.y) * pitch);
        for (let row = startRow; row < stop; row++) {
            const base = field.first + row * field.stride;
            sums.fill(0, 3 * first, 3 * (last + 1));
            for (let sy = 0; sy < samples; sy++) {
                const y = view.y + (row + (sy + .5) / samples) / pitch;
                const edges = at(y, view.x, pitch, width);
                // Two strokes can overlap or share a cut. Find the visible
                // color before mixing, including separately painted halves.
                let visible = face, start = 0;
                for (const { x, id } of edges) {
                    const under = visible;
                    if (!inside.delete(id)) inside.add(id);
                    visible = face;
                    for (const other of inside) visible = max(visible, other);
                    if (visible === under) continue;
                    // Record only the center sample for the brush. A later
                    // course or a new foreground can hide this printed face.
                    if (sy === (samples - 1) / 2 && under !== face) {
                        const until = base + ceil(x - .5);
                        for (let i = base + ceil(start - .5); i < until; i++) {
                            if (field.ids[i] === face) field.ids[i] = under;
                        }
                    }
                    start = x;
                    // A transition at x = 2.8 contributes 20% of its color
                    // change to pixel 2 and the full amount from 3 onward.
                    const col = Math.floor(x);
                    const fraction = x - col;
                    for (let c = 0; c < 3; c++) {
                        const delta = tiles[visible].rgb[c] - tiles[under].rgb[c];
                        sums[3 * col + c] += (1 - fraction) * delta;
                        sums[3 * (col + 1) + c] += fraction * delta;
                    }
                }
            }
            const [red, green, blue] = tiles[face].rgb;
            let r = 0, g = 0, b = 0;
            for (let col = first; col < last; col++) {
                const i = row * width + col;
                r += sums[3 * col];
                g += sums[3 * col + 1];
                b += sums[3 * col + 2];
                const id = field.ids[base + col];
                if (id < face || id >= end) continue;
                // Leave unprinted pixels in the original floating-point
                // glaze. A change smaller than half a level rounds away.
                if (id === face && max(Math.abs(r), Math.abs(g), Math.abs(b)) < samples / 2) continue;
                // Borrow the destination pixel until the lighting pass.
                // A second set of colors at 4096 square would cost 64 MiB.
                pixels[4 * i] = red + r / samples;
                pixels[4 * i + 1] = green + g / samples;
                pixels[4 * i + 2] = blue + b / samples;
                pixels[4 * i + 3] = 255;
            }
        }
    }
}

function printed(tile: Tile) {
    return tile.material === 'print' || tile.wallSurface === 'ink';
}

// A chamfer pass in each direction follows only visible joints.
// Scan by row so the first and last column never wrap to a neighbor.
function distances(ids: Uint32Array, width: number) {
    const d = new Float32Array(ids.length);
    for (const direction of [1, -1]) {
        const step = direction * width;
        for (let first = direction === 1 ? 0 : ids.length - 1; first >= 0 && first < ids.length; first += step) {
            const last = first + step - direction;
            const other = first - step;
            const adjacent = other >= 0 && other < ids.length;
            for (let i = first; i !== first + step; i += direction) {
                const id = ids[i];
                const prev = i - direction;
                let v = direction === 1 ? distanceLimit : d[i];
                if (i !== first) v = min(v, id === ids[prev] ? d[prev] + 1 : 0.5);
                if (adjacent) {
                    const j = i - step;
                    v = min(v, id === ids[j] ? d[j] + 1 : 0.5);
                    if (i !== first) v = min(v, id === ids[j - direction] ? d[j - direction] + 1.414 : 0.707);
                    if (i !== last) v = min(v, id === ids[j + direction] ? d[j + direction] + 1.414 : 0.707);
                }
                d[i] = v;
            }
        }
    }
    return d;
}
