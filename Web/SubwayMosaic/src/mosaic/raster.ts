import type { Polygon } from '../rendering/geometry.ts';
import type { Mosaic, View } from './layout.ts';

const { min, max, ceil } = Math;
export const grout = 0xffffffff;

// Keep the crossings in pixel coordinates until the caller chooses
// its samples. A loop inside a letter leaves an even-odd hole.
function crossings(hits: number[], shape: Polygon, y: number, left: number, pitch: number, width: number) {
    hits.length = 0;
    let prev = shape[shape.length - 1];
    for (const pt of shape) {
        if ((pt[1] > y) !== (prev[1] > y)) {
            const x = pt[0] + ((prev[0] - pt[0]) * (y - pt[1])) / (prev[1] - pt[1]);
            hits.push(max(0, min(width, (x - left) * pitch)));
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

// Scan the polygons back to front. Unlike a stroked grid, an ID buffer only
// leaves a joint where two *visible* pieces meet, including around cut tiles.
export function rasterize(mosaic: Mosaic, view: View, width: number, height: number, wall: boolean) {
    // Two long lines, a sign strip and wallpaper can exceed 65,535 pieces.
    const ids = new Uint32Array(width * height).fill(grout);
    const pitch = width / view.width;
    const hits: number[] = [];
    // A stencil can span many tiles. Remember just the horizontal runs
    // of pigment, leaving the wall's IDs, bevels and normals intact.
    const stencil: [id: number, start: number, end: number][] = [];
    function span(id: number, start: number, end: number) {
        if (mosaic.tiles[id].stencil) stencil.push([id, start, end]);
        else if (mosaic.tiles[id].wallSurface === 'ink') {
            // Ink goes on after the bevel pass. A later tile can cover
            // the printed square, including when a user swaps the wall.
            for (let i = start; i < end; i++) if (ids[i] < id) ids[i] = id;
        } else ids.fill(id, start, end);
    }
    function fill(id: number) {
        const { shape } = mosaic.tiles[id];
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
        // A transparent export can leave entire boards and benches
        // outside the crop. Avoid scanning rows past the last pixel.
        if (right <= 0 || left >= width || left >= right) return;
        const end = min(height, bottom - .5);
        for (let row = max(0, ceil(top - .5)); row < end; row++) {
            const y = view.y + (row + 0.5) / pitch;
            crossings(hits, shape, y, view.x, pitch, width);
            for (let j = 1; j < hits.length; j += 2) {
                span(id, row * width + ceil(hits[j - 1] - .5), row * width + ceil(hits[j] - .5));
            }
        }
    }
    // Fire lettering onto the glazed squares after finding their joints.
    // The same buffer then gives the brush a distinct ID for each stroke.
    const print: number[] = [];
    mosaic.tiles.forEach(({ material, wallSurface }, id) => {
        if (!wall && material === 'wall') return;
        if (material === 'print' || wallSurface === 'ink') print.push(id);
        else fill(id);
    });
    const d = distances(ids, width);
    for (const id of print) fill(id);
    return { ids, d, stencil };
}

// A two-pass chamfer distance transform gives a height field for the grout
// and beveled edges. Distances beyond the bevel don't affect the shading.
function distances(ids: Uint32Array, width: number) {
    const d = new Float32Array(ids.length);
    d.fill(64);
    for (const direction of [1, -1]) {
        const step = direction * width;
        for (let i = direction === 1 ? 0 : ids.length - 1; i >= 0 && i < ids.length; i += direction) {
            const id = ids[i];
            const x = i % width;
            const before = x - direction >= 0 && x - direction < width;
            const after = x + direction >= 0 && x + direction < width;
            let v = d[i];
            if (before) v = min(v, id === ids[i - direction] ? d[i - direction] + 1 : 0.5);
            const adjacent = i - step;
            if (adjacent >= 0 && adjacent < ids.length) {
                v = min(v, id === ids[adjacent] ? d[adjacent] + 1 : 0.5);
                if (before) v = min(v, id === ids[adjacent - direction] ? d[adjacent - direction] + 1.414 : 0.707);
                if (after) v = min(v, id === ids[adjacent + direction] ? d[adjacent + direction] + 1.414 : 0.707);
            }
            d[i] = v;
        }
    }
    return d;
}
