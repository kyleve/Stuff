import { noise } from '../../rendering/noise.ts';
import type { Mosaic, Tile, View } from '../layout.ts';
import { wallInfo } from './catalog.ts';
import type { TileRelief } from '../render.ts';

export function bandLight(mosaic: Mosaic, view: View) {
    const light = wallInfo(mosaic.design).reflection;
    if (light?.target !== 'band') return;
    const pitch = mosaic.wallTile.width;
    return {
        center: mosaic.width / 2 + light.center * pitch - view.x,
        spread: light.spread * pitch, slope: light.slope,
    };
}

// At Court Square the reflection stretches along the upper green
// course. At 21 St only a short diagonal catches in the right turn.
// Keep its coordinates fixed on the wall through a wallpaper crop.
export function reflectedStrip(mosaic: Mosaic, view: View, relief: TileRelief, energy: number) {
    const { band: light, stripHeight } = relief;
    if (!light) return;
    const pitch = mosaic.wallTile.width;
    const origin = light.center + view.x;
    const top = stripHeight + mosaic.inset;
    const power = 2.78 * energy / (.63 + energy);
    const steep = Math.min(1, Math.abs(light.slope) * 1.72);

    return (tile: Tile, x: number, y: number, cloud: number, rough: number) => {
        const along = (x - origin) / pitch;
        const distance = (x - origin) / light.spread;
        const reach = Math.max(0, 1 - .48 * distance * distance);
        if (!power || !reach) return 0;
        const offset = (y + top) / pitch - along * light.slope;
        // Narrow border pieces often sit at a different angle from
        // the field. A rolled lip bends the tube toward the grout.
        const u = (x - tile.x) / pitch;
        const v = (y - tile.y) / pitch;
        const field = tile.wallSurface === 'track';
        if (field && (offset > -.28 || offset < -2.84)) return 0;
        const trim = !field && tile.shape[2][1] - tile.shape[0][1] < .75 * pitch;
        const tilt = (trim ? 4.45 + 2.4 * tile.gloss : .32) * tile.tiltY + .32 * tile.tiltX * u;
        // An oblique reflection catches the flat rim of a border tile,
        // then stretches across the bowed square above it.
        const bend = trim ? light.slope * u : 3.3 * light.slope * u * tile.tiltY - .62 * steep * v;
        const ripple = .22 * cloud + .115 * rough + .14 * noise(x * 3.05, y * 12.4);
        const ray = offset + tilt + bend + .24 * u * u + ripple;
        // The next tube catches the pale row over the stripe, with
        // a broader highlight on the lighter, less polished glaze.
        if (field) return power * reach * (.19 + .56 * tile.gloss) / (1 + 38 * (ray + 1.44) ** 2);
        const grain = noise(x * 5.4, y * 13.4);
        const focus = (trim ? 293 : 416) / (1 + steep * 1.84);
        const spot = 1 / (1 + focus * (Math.abs(ray) - .064) ** 2);
        const bloom = Math.max(0, 1 - 1.6 * Math.abs(offset + tilt));
        const rim = Math.max(0, 1 - 25 * Math.abs(Math.abs(v) - (trim ? .215 : .461)));
        const luster = (trim ? 2.15 : .75 + .43 * tile.gloss + .28 * steep) * (1 + grain);
        return power * reach * (luster * spot ** 2.5 + .21 * bloom ** 2 + .44 * rim * (.36 + bloom));
    };
}
