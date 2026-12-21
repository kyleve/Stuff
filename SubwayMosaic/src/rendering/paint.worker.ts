import { illuminate, type Surface } from './illumination.ts';
import type { Lighting } from './lighting.ts';
import type { View } from '../mosaic/layout.ts';
import type { Design } from '../mosaic/design.ts';
import { compose, framing, type ExportFrame, type Preview } from '../mosaic/layout.ts';
import { render, tileRelief, type TileRelief } from '../mosaic/render.ts';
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

export type Painting = Omit<ReturnType<typeof render>, 'ids'> & {
    aspect: Size;
    relief?: TileRelief;
    pieces?: { ids: Uint32Array; first: number };
};
export type PaintResult = Painting | string | null;

export interface FinishRequest {
    image: Painting;
    view: View;
    box: View;
    surface: Surface;
    lighting: Lighting;
    wear: number;
}

self.onmessage = ({ data }: MessageEvent<PaintRequest | FinishRequest>) => {
    try {
        if ('image' in data) {
            const { image, view, box, surface, lighting, wear } = data;
            illuminate(image, view, box, surface, lighting, wear);
            self.postMessage(image, { transfer: [image.pixels.buffer] });
            return;
        }
        const { design, wall, width, format, preview, frame } = data;
        const exact = frame?.exact;
        if (exact && !validDimensions(exact)) throw new Error('Invalid image dimensions');
        const mosaic = compose(design, frame);
        const view = framing(mosaic, wall, preview);
        if (format === 'svg') {
            self.postMessage(svg(mosaic, view, wall));
        } else {
            // Deriving a screen ratio from the crop can push a half pixel
            // across the rounding boundary as the wall margin changes.
            const aspect = exact ?? frame?.wallpaper ?? view;
            if (!validSize(aspect, width)) throw new Error('Invalid image size');
            const size = dimensions(aspect, width);
            const relief = design.view && !data.vectorProof ? tileRelief(mosaic, view, size.width, size.height, wall) : undefined;
            const { ids, ...image } = render(mosaic, view, size.width, wall, size.height, relief, data.vectorProof);
            if (!data.vectorProof && !relief) illuminate(image, view, wall ? mosaic.wallArea : mosaic.bounds, 'mosaic', design.lighting ?? 'station', design.wear);
            // Reuse the rasterizer's topmost tile IDs for accurate picking,
            // including zoomed views and the cuts inside letter shapes.
            const pieces = preview ? { ids, first: mosaic.tiles.findIndex(t => t.material !== 'wall') } : undefined;
            const transfer = [image.pixels.buffer];
            if (pieces) transfer.push(ids.buffer);
            if (relief) transfer.push(relief.data.buffer);
            self.postMessage({ ...image, aspect, pieces, relief }, { transfer });
        }
    } catch (error) {
        console.error(error);
        self.postMessage(null);
    }
};
