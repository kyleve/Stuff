import type { View } from '../mosaic/layout.ts';
import type { Lighting } from './lighting.ts';
import { noise } from './noise.ts';
import type { Size } from './size.ts';

export type Surface = 'mosaic' | 'paint' | 'brushed' | 'lightbox' | 'display' | 'breda';

interface Raster extends Size {
    pixels: Uint8ClampedArray<ArrayBuffer>;
}

const lamps = {
    station: { tint: [1.04, 1, .95], lift: 1, edge: .09 },
    daylight: { tint: [.92, 1, 1.09], lift: 6, edge: .065 },
    sunset: { tint: [1.14, .87, .63], lift: 3, edge: .14 },
    night: { tint: [.54, .65, .82], lift: 1, edge: .23 },
    studio: { tint: [1, 1, 1], lift: 0, edge: .015 },
};

// The surface stays anchored to the sign when switching from a close crop
// to a wallpaper. Only the lens falloff follows the camera frame.
export function illuminate(
    image: Raster, view: View, box: View, surface: Surface, lighting: Lighting, wear: number,
) {
    if (surface === 'mosaic' && lighting === 'station') return;
    const { width, height, pixels } = image;
    const { tint, lift, edge } = lamps[lighting];
    const unit = view.width / width;
    const [red, green, blue] = tint;
    const evening = lighting === 'sunset';
    const dark = lighting === 'night';
    const glossy = surface === 'display' || surface === 'breda' || surface === 'lightbox';
    const tile = surface === 'mosaic';
    const steel = surface === 'brushed';
    const texture = tile ? 0 : .65 + wear * 1.3;
    const bulbs = new Float32Array(width);
    const vignette = new Float32Array(width);
    for (let i = 0; i < width; i++) {
        const u = (view.x + (i + .5) * unit - box.x) / box.width;
        const offset = Math.min(1, Math.max(0, u));
        // Warm pools under individual lamps, broad skylight outdoors.
        bulbs[i] = lighting === 'studio' ? 1 : dark ? .5 + .27 * Math.cos(u * 9 - 2)
            : evening ? 1.22 - .49 * offset
                : lighting === 'daylight' ? 1.1 - .1 * offset : 1.01 + .039 * Math.cos(10 * u - 3);
        vignette[i] = 1 - edge * ((i / width - .5) * 2) ** 2;
    }
    for (let j = 0, k = 0; j < height; j++) {
        const y = view.y + (j + .5) * unit;
        const v = Math.min(1, Math.max(0, (y - box.y) / box.height));
        const falloff = edge * .65 * ((j / height - .5) * 2) ** 2;
        const overhead = lighting === 'studio' ? 1 : 1.045 - v * .09;
        for (let i = 0; i < width; i++, k += 4) {
            if (!pixels[k + 3]) continue;
            const x = view.x + (i + .5) * unit;
            const onFace = x >= box.x && x <= box.x + box.width && y >= box.y && y <= box.y + box.height;
            const light = overhead * bulbs[i] * (vignette[i] - falloff);
            const r = pixels[k], g = pixels[k + 1], b = pixels[k + 2];
            // A bright LCD or lit diffuser supplies its own light. Reducing
            // the ambient illumination should darken the cab around it.
            const glow = onFace && glossy ? Math.max(r, g, b) / 255 : 0;
            const ambient = 1 - glow * glow;
            const emission = (1 - ambient) * (dark ? 1.08 : .99);
            let grain = 0;
            if (!tile) {
                const brush = steel && onFace ? 16 * noise(x * .05, y * 5) : 0;
                const grit = noise(x * 2.4, y * 2.4) * 11 + noise(x * .21, y * .19) * 6;
                grain = texture * (grit + brush + noise(x * .018, y * .025) * 10);
            }
            const base = lift * ambient + grain;
            pixels[k] = r * (light * red * ambient + emission) + base;
            pixels[k + 1] = g * (light * green * ambient + emission) + base;
            pixels[k + 2] = b * (light * blue * ambient + emission) + base;
        }
    }
}
