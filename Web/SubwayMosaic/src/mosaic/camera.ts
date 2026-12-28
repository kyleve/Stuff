import { dimensions, validSize } from '../rendering/size.ts';
import type { Design } from './design.ts';
import { framing, prepareMosaic, type ExportFrame, type Mosaic, type Preview, type View } from './layout.ts';
import { pixelGrid, rasterPadding, type PixelGrid } from './raster.ts';
import { renderSurface } from './render.ts';
import { wallInfo, type WallInfo } from './walls/catalog.ts';
import { reliefReach } from './walls/geometry.ts';
import { blurRadius } from './walls/platform-depth.ts';

export interface FrameRequest {
    design: Design;
    wall: boolean;
    width: number;
    preview?: Preview;
    frame?: ExportFrame;
}

export function frameRaster({ design, frame, preview, wall, width }: FrameRequest, format: 'raster' | 'proof') {
    const { foreground, withWall, focus } = prepareMosaic(design, frame);
    const view = framing(foreground, wall, preview);
    // Deriving a screen ratio from the crop can push a half pixel
    // across the rounding boundary as the wall margin changes.
    const aspect = frame?.exact ?? frame?.wallpaper ?? view;
    if (!validSize(aspect, width)) throw new Error('Invalid image size');
    const size = dimensions(aspect, width);
    const grid = pixelGrid(view, size.width, size.height);
    const mosaic = wall ? withWall(rasterCrop(grid, wallInfo(design), format)) : foreground;
    // The last row may have rounded up or down. Match a brush tap to
    // the actual pixel extent rather than the ideal height of the crop.
    const extent = { x: grid.x, y: grid.y, width: grid.columns / grid.pitch, height: grid.rows / grid.pitch };
    return { mosaic, grid, aspect, extent, focus };
}

// The camera can see a sliver of glass at the very edge. Its bevel
// and reflected lamps need neighbors beyond the picture. The distant
// train also needs color on both sides for the blur filter.
function cameraMargin({ columns, rows, pitch }: PixelGrid, wall: WallInfo | null) {
    const reach = Math.max(1, Math.ceil(reliefReach * pitch), wall ? blurRadius(wall, pitch) : 0);
    // Snap the displacement mesh to the wall. Both margins can need
    // a partial cell, so reserve two of the 768 segments for them.
    const step = Math.max(2, Math.ceil((Math.max(columns, rows) + 2 * reach) / (768 - 2)));
    return { reach, step };
}

function rasterCrop(grid: PixelGrid, wall: WallInfo, mode: 'proof' | 'raster'): View {
    const { x, y, columns, rows, pitch } = grid;
    const { reach, step } = cameraMargin(grid, wall);
    // The mesh can start partway through a step. Include the neighboring
    // pieces the distance field reads outside that last texture pixel.
    const pad = rasterPadding(pitch).pad + (mode === 'raster' ? reach + step - 1 : 0);
    return {
        x: x - pad / pitch, y: y - pad / pitch,
        width: (columns + pad * 2) / pitch, height: (rows + pad * 2) / pitch,
    };
}

export function renderForCamera(mosaic: Mosaic, view: PixelGrid, wallVisible: boolean, textureLimit: number, preview = false) {
    const { columns: width, rows: height, pitch } = view;
    const wall = wallVisible ? wallInfo(mosaic.design) : null;
    const { reach, step } = cameraMargin(view, wall);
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
