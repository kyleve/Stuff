import type { Mosaic } from './layout.ts';
import type { PixelGrid } from './raster.ts';
import { renderSurface } from './render.ts';
import { wallInfo } from './walls/catalog.ts';
import { reliefReach } from './walls/geometry.ts';
import { blurRadius } from './walls/platform-depth.ts';

// The camera can see a sliver of glass at the very edge. Its bevel
// and reflected lamps need neighbors beyond the picture. The distant
// train also needs color on both sides for the blur filter.
export function renderForCamera(mosaic: Mosaic, view: PixelGrid, wallVisible: boolean, textureLimit: number, preview = false) {
    const { columns: width, rows: height, pitch } = view;
    const wall = wallVisible ? wallInfo(mosaic.design) : null;
    const reach = Math.max(1, Math.ceil(reliefReach * pitch), wall ? blurRadius(wall, pitch) : 0);
    // Snap the displacement mesh to the wall. Both margins can need
    // a partial cell, so reserve two of the 768 segments for them.
    const step = Math.max(2, Math.ceil((Math.max(width, height) + 2 * reach) / (768 - 2)));
    const across = sections(width, Math.round(view.x * pitch), step, reach, textureLimit);
    const down = sections(height, Math.round(view.y * pitch), step, reach, textureLimit);
    const ids = preview ? new Uint32Array(width * height) : undefined;
    const parts = down.flatMap(row => across.map(col => {
        const grid = {
            x: view.x + (col.offset - col.inset) / pitch, y: view.y + (row.offset - row.inset) / pitch,
            columns: col.texture, rows: row.texture, pitch,
        };
        const { ids: tiles, ...maps } = renderSurface(mosaic, grid, wall);
        const target = { x: col.offset, y: row.offset, width: col.length, height: row.length };
        // The paintbrush reads the visible pixels, never the margins
        // on the GPU. Downloads need no picking buffer.
        if (ids) {
            for (let y = 0; y < target.height; y++) {
                const start = (y + row.inset) * grid.columns + col.inset;
                ids.set(tiles.subarray(start, start + target.width), (target.y + y) * width + target.x);
            }
        }
        return { ...maps, target, left: col.inset, top: row.inset, step };
    }));
    return { width, height, parts, ids };
}

// An 8192-pixel export can already fill an entire GPU texture.
// Split only when needed. The textures overlap but their visible
// rectangles meet at a whole pixel, including on odd-sized canvases.
function sections(size: number, origin: number, step: number, reach: number, limit: number) {
    const available = Math.floor(limit / step) * step - 2 * reach - (step - 1);
    if (available < 1) throw new Error('Insufficient texture space for mosaic lighting');
    const count = Math.ceil(size / available);
    return Array.from({ length: count }, (_, i) => {
        const offset = Math.floor(i * size / count);
        const length = Math.floor((i + 1) * size / count) - offset;
        const at = origin + offset;
        const inset = at - Math.floor((at - reach) / step) * step;
        const texture = Math.ceil((inset + length + reach) / step) * step;
        return { offset, length, inset, texture };
    });
}
