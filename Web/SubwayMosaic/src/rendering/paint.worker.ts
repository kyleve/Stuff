import type { Design } from '../mosaic/design.ts';
import { compose, framing, type ExportFrame, type Preview } from '../mosaic/layout.ts';
import { render, renderProof, type TileRelief } from '../mosaic/render.ts';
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

export type Painting = Omit<ReturnType<typeof renderProof>, 'ids'> & {
    aspect: Size;
    relief?: TileRelief;
    pieces?: { ids: Uint32Array; first: number };
};
export type PaintResult = Painting | string | null;

self.onmessage = ({ data }: MessageEvent<PaintRequest>) => {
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
            const paint = data.vectorProof ? renderProof : render;
            const { ids, ...image } = paint(mosaic, view, size.width, wall, size.height);
            // Reuse the rasterizer's topmost tile IDs for accurate picking,
            // including zoomed views and the cuts inside letter shapes.
            const pieces = preview ? { ids, first: mosaic.tiles.findIndex(t => t.material !== 'wall') } : undefined;
            const painting: Painting = { ...image, aspect, pieces };
            const transfer = [image.pixels.buffer];
            if (pieces) transfer.push(ids.buffer);
            if (painting.relief) transfer.push(painting.relief.data.buffer);
            if (painting.relief?.reflection) transfer.push(painting.relief.reflection.data.buffer);
            self.postMessage(painting, { transfer });
        }
    } catch (error) {
        console.error(error);
        self.postMessage(null);
    }
};
