import type { Design } from './design.ts';
import { compose, framing, type Preview, type View } from './layout.ts';
import { render } from './render.ts';
import { svg } from './svg.ts';
import { dimensions, validDimensions, validSize, type Size } from './size.ts';

export interface PaintRequest {
    design: Design;
    wall: boolean;
    width: number;
    preview?: Preview;
    wallpaper?: boolean;
    exact?: Size;
    format: 'raster' | 'svg';
}

export type Painting = Omit<ReturnType<typeof render>, 'ids'> & {
    view: View;
    pieces?: { ids: Uint32Array; first: number };
};
export type PaintResult = Painting | string | null;

self.onmessage = ({ data }: MessageEvent<PaintRequest>) => {
    try {
        const { design, wall, width, format, preview, wallpaper, exact } = data;
        if (exact && !validDimensions(exact)) throw new Error('Invalid image dimensions');
        const mosaic = compose(design, wallpaper, wall ? exact : undefined);
        const view = framing(mosaic, wall, preview, wallpaper, exact);
        if (format === 'svg') {
            self.postMessage(svg(mosaic, view, wall));
        } else {
            if (!validSize(view, width)) throw new Error('Invalid image size');
            const size = dimensions(view, width);
            const { ids, ...image } = render(mosaic, view, size.width, wall, size.height);
            // Reuse the rasterizer's topmost tile IDs for accurate picking,
            // including zoomed views and the cuts inside letter shapes.
            const pieces = preview ? { ids, first: mosaic.tiles.findIndex(t => t.material !== 'wall') } : undefined;
            const transfer = [image.pixels.buffer];
            if (pieces) transfer.push(ids.buffer);
            self.postMessage({ ...image, view, pieces }, { transfer });
        }
    } catch (error) {
        console.error(error);
        self.postMessage(null);
    }
};
