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

export type Painting = ReturnType<typeof render> & { view: View };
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
            const image = render(mosaic, view, size.width, wall, size.height);
            self.postMessage({ ...image, view }, { transfer: [image.pixels.buffer] });
        }
    } catch (error) {
        console.error(error);
        self.postMessage(null);
    }
};
