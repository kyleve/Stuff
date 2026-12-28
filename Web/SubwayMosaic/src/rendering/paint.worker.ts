import type { Design } from '../mosaic/design.ts';
import { compose, framing, type ExportFrame, type Preview } from '../mosaic/layout.ts';
import { renderForCamera } from '../mosaic/camera.ts';
import { pixelGrid } from '../mosaic/raster.ts';
import { renderProof } from '../mosaic/render.ts';
import { svg } from '../mosaic/svg.ts';
import { dimensions, validDimensions, validSize, type Size } from './size.ts';

export interface PaintRequest {
    design: Design;
    wall: boolean;
    width: number;
    preview?: Preview;
    vectorProof?: boolean;
    frame?: ExportFrame;
    format: 'raster' | 'svg';
}

// Only physical mosaics have a GPU texture to fit. The proof and
// vector paths can run without opening a WebGL context.
export type WorkerRequest = Omit<PaintRequest, 'format' | 'vectorProof'> & (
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
        const { design, wall, width, format, preview, frame } = data;
        const exact = frame?.exact;
        if (exact && !validDimensions(exact)) throw new Error('Invalid image dimensions');
        const mosaic = compose(design, frame, wall);
        const view = framing(mosaic, wall, preview);
        if (format === 'svg') {
            self.postMessage(svg(mosaic, view, wall));
        } else {
            // Deriving a screen ratio from the crop can push a half pixel
            // across the rounding boundary as the wall margin changes.
            const aspect = exact ?? frame?.wallpaper ?? view;
            if (!validSize(aspect, width)) throw new Error('Invalid image size');
            const size = dimensions(aspect, width);
            const { ids, ...image } = data.format === 'raster'
                ? renderForCamera(mosaic, pixelGrid(view, size.width, size.height), wall, data.textureLimit, !!preview)
                : renderProof(mosaic, view, size.width, wall, size.height);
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
