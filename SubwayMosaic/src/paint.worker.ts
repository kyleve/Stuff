import type { Design } from './design.ts';
import { compose, framing, type Preview } from './layout.ts';
import { render } from './render.ts';
import { svg } from './svg.ts';

export interface PaintRequest {
    design: Design;
    wall: boolean;
    width: number;
    preview?: Preview;
    format: 'raster' | 'svg';
}

export type Painting = ReturnType<typeof render>;
export type PaintResult = Painting | string | null;

self.onmessage = ({ data }: MessageEvent<PaintRequest>) => {
    try {
        const { design, wall, width, format, preview } = data;
        const mosaic = compose(design);
        const view = framing(mosaic, wall, preview);
        if (format === 'svg') {
            self.postMessage(svg(mosaic, view));
        } else {
            // A single narrow initial can produce a portrait crop. Bound
            // its pixel count just like a landscape export.
            const image = render(mosaic, view, Math.min(width, Math.round(width * view.width / view.height)));
            self.postMessage(image, { transfer: [image.pixels.buffer] });
        }
    } catch (error) {
        console.error(error);
        self.postMessage(null);
    }
};
