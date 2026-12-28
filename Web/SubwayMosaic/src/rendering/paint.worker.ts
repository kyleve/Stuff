import { compose, framing } from '../mosaic/layout.ts';
import { frameRaster, renderForCamera, type FrameRequest } from '../mosaic/camera.ts';
import { renderProof } from '../mosaic/render.ts';
import { svg } from '../mosaic/svg.ts';
import { validDimensions, type Size } from './size.ts';

export interface PaintRequest extends FrameRequest {
    vectorProof?: boolean;
    format: 'raster' | 'svg';
}

// Only physical mosaics have a GPU texture to fit. The proof and
// vector paths can run without opening a WebGL context.
export type WorkerRequest = FrameRequest & (
    { format: 'svg' | 'proof' } | { format: 'raster'; textureLimit: number }
);

interface Framing {
    aspect: Size;
    pieces?: { ids: Uint32Array<ArrayBuffer>; first: number };
}

export type Painting = Omit<ReturnType<typeof renderProof>, 'ids'> & Framing;
export type Photograph = Omit<ReturnType<typeof renderForCamera>, 'ids'> & Framing;
export type PaintResult = Painting | string | null;
export type WorkerResult = PaintResult | Photograph;

self.onmessage = ({ data }: MessageEvent<WorkerRequest>) => {
    try {
        const { design, wall, format, preview, frame } = data;
        const exact = frame?.exact;
        if (exact && !validDimensions(exact)) throw new Error('Invalid image dimensions');
        if (format === 'svg') {
            const mosaic = compose(design, frame, wall);
            self.postMessage(svg(mosaic, framing(mosaic, wall, preview), wall));
        } else {
            const { mosaic, grid, aspect } = frameRaster(data, format);
            const { ids, ...image } = data.format === 'raster'
                ? renderForCamera(mosaic, grid, wall, data.textureLimit, !!preview)
                : renderProof(mosaic, grid, wall);
            const pieces = preview && ids ? { ids, first: mosaic.tiles.findIndex(t => t.material !== 'wall') } : undefined;
            const transfer = pieces ? [pieces.ids.buffer] : [];
            if ('parts' in image) {
                for (const { pixels, relief } of image.parts) {
                    transfer.push(pixels.buffer, relief.data.buffer);
                    if (relief.reflection) transfer.push(relief.reflection.data.buffer);
                }
            } else transfer.push(image.pixels.buffer);
            self.postMessage({ ...image, aspect, pieces }, { transfer });
        }
    } catch (error) {
        console.error(error);
        self.postMessage(null);
    }
};
