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
function cameraMargin(pitch: number, wall: WallInfo | null) {
    return Math.max(1, Math.ceil(reliefReach * pitch), wall ? blurRadius(wall, pitch) : 0);
}

function rasterCrop(grid: PixelGrid, wall: WallInfo, mode: 'proof' | 'raster'): View {
    const { x, y, columns, rows, pitch } = grid;
    // Include the pieces the distance field reads beyond the texture.
    const pad = rasterPadding(pitch).pad + (mode === 'raster' ? cameraMargin(pitch, wall) : 0);
    return {
        x: x - pad / pitch, y: y - pad / pitch,
        width: (columns + pad * 2) / pitch, height: (rows + pad * 2) / pitch,
    };
}

export interface CameraColumn { index: number; count: number }

// Lay out the full scene before dividing its pixels. The columns must
// agree on the scale, wall lighting and tile numbers under the brush.
export function cameraColumn(view: PixelGrid, { index, count }: CameraColumn): PixelGrid {
    const { offset, length } = section(view.columns, index, count);
    return { ...view, x: view.x + offset / view.pitch, columns: length };
}

export function renderForCamera(mosaic: Mosaic, view: PixelGrid, wallVisible: boolean, textureLimit: number, picking = false) {
    const { columns: width, rows: height, pitch } = view;
    const wall = wallVisible ? wallInfo(mosaic.design) : null;
    const margin = cameraMargin(pitch, wall);
    const available = textureLimit - 2 * margin;
    if (available < 1) throw new Error('Insufficient texture space for mosaic lighting');
    const across = sections(width, available);
    const down = sections(height, available);
    const ids = picking ? new Uint32Array(width * height) : undefined;
    const parts = down.flatMap(row => across.map(col => {
        const grid = {
            x: view.x + (col.offset - margin) / pitch, y: view.y + (row.offset - margin) / pitch,
            columns: col.length + 2 * margin, rows: row.length + 2 * margin, pitch,
        };
        const { field, ...maps } = renderSurface(mosaic, grid, wall);
        const target = { x: col.offset, y: row.offset, width: col.length, height: row.length };
        // Copy visible IDs straight from the padded raster. Packing it
        // first would copy the visible pixels twice and move margins
        // the camera discards. A download needs no copy at all.
        if (ids) {
            for (let y = 0; y < target.height; y++) {
                const start = field.first + (y + margin) * field.stride + margin;
                ids.set(field.ids.subarray(start, start + target.width), (target.y + y) * width + target.x);
            }
        }
        return { ...maps, target, margin };
    }));
    return { width, height, parts, ids };
}

// An 8192-pixel export can already fill an entire GPU texture.
// Split only when needed. The textures overlap but their visible
// rectangles meet at a whole pixel, including on odd-sized canvases.
function sections(size: number, available: number) {
    const count = Math.ceil(size / available);
    return Array.from({ length: count }, (_, i) => section(size, i, count));
}

function section(size: number, index: number, count: number) {
    const offset = Math.floor(index * size / count);
    return { offset, length: Math.floor((index + 1) * size / count) - offset };
}
