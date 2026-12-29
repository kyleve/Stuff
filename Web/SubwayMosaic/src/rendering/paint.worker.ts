import { compose, framing, type Mosaic, type Origin, type View } from '../mosaic/layout.ts';
import { cameraColumn, frameRaster, renderForCamera, type CameraColumn, type FrameRequest } from '../mosaic/camera.ts';
import { renderProof } from '../mosaic/render.ts';
import { svg } from '../mosaic/svg.ts';
import { validDimensions, type Size } from './size.ts';

export interface PaintRequest extends FrameRequest {
    vectorProof?: boolean;
    // Library cards and the editor can share a crop. Only the editor
    // should retain the per-pixel tile indices for the paintbrush.
    pickTiles?: true;
    format: 'raster' | 'svg';
}

// Only physical mosaics have a GPU texture to fit. The proof and
// vector paths can run without opening a WebGL context.
export type WorkerRequest = Omit<PaintRequest, 'format' | 'vectorProof'> & (
    { format: 'svg' | 'proof' } | { format: 'raster'; textureLimit: number; column: CameraColumn }
);

interface TileMap {
    view: View;
    tablet: Origin;
    columns: { width: number; ids: Uint32Array<ArrayBuffer> }[];
    paintRanges: Mosaic['paintRanges'];
}

interface Framing {
    aspect: Size;
    tileMap?: TileMap;
}

export type Painting = Omit<ReturnType<typeof renderProof>, 'ids'> & Framing;
export type Photograph = Omit<ReturnType<typeof renderForCamera>, 'ids'> & Framing;
export type PaintResult = Painting | string | null;
export type WorkerResult = PaintResult | Photograph;

self.onmessage = ({ data }: MessageEvent<WorkerRequest>) => {
    try {
        const { design, wall, format, preview, frame, pickTiles } = data;
        const exact = frame?.exact;
        if (exact && !validDimensions(exact)) throw new Error('Invalid image dimensions');
        if (format === 'svg') {
            const mosaic = compose(design, frame, wall);
            self.postMessage(svg(mosaic, framing(mosaic, wall, preview), wall));
        } else {
            const { mosaic, grid, aspect, extent, focus } = frameRaster(data, format);
            const { ids, ...image } = data.format === 'raster'
                ? renderForCamera(mosaic, cameraColumn(grid, data.column), wall, data.textureLimit, pickTiles)
                : renderProof(mosaic, grid, wall);
            const tileMap = pickTiles && ids ? {
                columns: [{ width: image.width, ids }], view: extent, tablet: focus, paintRanges: mosaic.paintRanges,
            } : undefined;
            const transfer = tileMap?.columns.map(column => column.ids.buffer) ?? [];
            if ('parts' in image) {
                for (const { pixels, relief } of image.parts) {
                    transfer.push(pixels.buffer, relief.data.buffer);
                    if (relief.reflection) transfer.push(relief.reflection.data.buffer);
                }
            } else transfer.push(image.pixels.buffer);
            self.postMessage({ ...image, aspect, tileMap }, { transfer });
        }
    } catch (error) {
        console.error(error);
        self.postMessage(null);
    }
};
