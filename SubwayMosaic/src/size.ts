import type { View } from './layout.ts';

export type Size = Pick<View, 'width' | 'height'>;

export const devices = {
    phone: { name: 'Phone', width: 9, height: 19.5 },
    ipad: { name: 'iPad', width: 3, height: 4 },
    laptop: { name: 'Laptop', width: 16, height: 10 },
    desktop: { name: 'Desktop', width: 16, height: 9 },
    wide: { name: 'Ultrawide', width: 21, height: 9 },
};

export function validDimensions({ width, height }: Size) {
    // Very tall or narrow frames can also require hundreds of thousands of
    // wall tiles, even when the requested number of pixels is small.
    return [width, height].every(n => Number.isInteger(n) && n >= 128 && n <= 8192) &&
        width * height <= 4096 ** 2 && height <= width * 4 && width <= height * 12;
}

// Round the short side only. Rounding the width first in a portrait crop
// and deriving the height from it can change the requested long edge.
export function dimensions(view: View, longEdge: number) {
    const scale = longEdge / Math.max(view.width, view.height);
    return { width: Math.round(view.width * scale), height: Math.round(view.height * scale) };
}

export function validSize(view: View, longEdge: number) {
    const { width, height } = dimensions(view, longEdge);
    // Each output pixel also needs tile, distance and canvas buffers.
    return Number.isInteger(longEdge) && longEdge >= 128 && longEdge <= 8192 && width * height <= 4096 ** 2;
}
