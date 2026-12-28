import { noise } from '../../rendering/noise.ts';
import type { Mosaic, Tile } from '../layout.ts';
import type { CabLights, PlatformStrip, RolledLighting } from './geometry.ts';

// A lamp across the tracks appears three times on a pressed tile.
// Its image on the face is narrow, broken by ripples in the glaze.
// A horizontal lip sees it again several courses away. The vertical
// edges can see the next lamp, past the end of the first one.
// https://commons.wikimedia.org/wiki/File:Chambers_Street_Station_003.jpg
function row({ course, span, slope = 0, heightScale = 1, power }: PlatformStrip) {
    const center = span?.center ?? 0;
    const offset = (span?.separation ?? 0) / 2;
    const scale = span ? 1 / span.radius : 0;
    const focus = 24 / (heightScale * heightScale);
    return (x: number, y: number, level: number, side: number, lip: number, steel: boolean) => {
        const along = (Math.abs(x - center) - offset) * scale;
        const across = along * along;
        const source = course + slope * x;
        const dy = y - source;
        const spread = 1 / (1 + .77 * dy * dy);
        if (steel) return power * (.89 * spread ** 3 + .052 * spread) / (1 + .24 * across);
        const face = 1 / (1 + focus * (level - source) ** 2);
        const haze = 1 / (1 + 3 * dy * dy);
        const direct = Math.max(0, 1 - across) * (face ** 3 + .006 * haze + lip * spread);
        const edge = side * spread ** 2 / (1 + .184 * across);
        return power * (direct + edge);
    };
}

// At Chambers the metal post cuts through the image of the C train's
// route display. Lower down, one red tail light catches on the porcelain
// and the other on the post. Keep all three in wall coordinates.
// https://commons.wikimedia.org/wiki/File:R179_C_Train_011.jpg
function cabLights({ route, tail, post }: CabLights) {
    return (x: number, y: number, steel: boolean, lip: number, ripple: number) => {
        if (y > 0) {
            const [u, v] = steel ? post : tail;
            const dx = x - u, dy = y - v;
            const spot = (steel ? 3 : 17) * dx ** 2 + 13 * (dy + .34 * ripple) ** 2;
            return 1.69 / (1 + spot ** 2) + .48 * lip / (1 + 15 * dx ** 2 + 1.72 * dy ** 2);
        }
        const dx = x - route[0];
        const dy = y - route[1];
        if (steel) return .69 / (1 + dx ** 2 + 5.4 * (dy + .45) ** 2);
        const radius = Math.sqrt((dx + .23 * ripple) ** 2 + .47 * (dy + .84 * ripple) ** 2);
        const row = (y + .19 * ripple) * 7.43;
        const dot = 1 - Math.abs(row - Math.round(row)) * 2;
        const ring = Math.max(0, 1 - 7.1 * Math.abs(radius - .563));
        const letter = dx > -.11 ? Math.max(0, 1 - 9 * Math.abs(radius - .33)) : 0;
        const glow = 1.14 / (1 + 8 * radius ** 2);
        const rim = 1.73 * lip / (1 + 8 * (dx - .46) ** 2 + .29 * dy ** 2);
        // The arc falls off where it crosses the black trim.
        return glow + rim + (1.08 + 7.47 * dot) * (ring ** 2 + letter ** 2) * Math.min(1, Math.max(0, 1.12 - dy));
    };
}

export function rolledGlint(
    mosaic: Mosaic, { rolled, second }: RolledLighting, power: number, data: Uint8ClampedArray,
) {
    const main = row(rolled);
    const other = second && !('cab' in second) && row(second);
    const cab = second && 'cab' in second && cabLights(second.cab);
    const pitch = mosaic.wallTile.width;
    const middle = mosaic.width / 2;
    return (
        i: number, tile: Tile, x: number, y: number, u: number, v: number, cloud: number, rough: number,
        glass: boolean, coverage: number, footprint = 0, rim = 0,
    ) => {
        if (!coverage || glass) return;
        const steel = tile.wallSurface === 'steel';
        const across = (x - middle) / pitch;
        const course = (y + mosaic.inset) / pitch;
        if ((course > 0 && !cab) || course > 9 || course < -10) return;
        const ripple = .151 * cloud + .072 * rough + .141 * noise(.94 * x, 3.4 * y);
        const level = course + .81 * tile.tiltY + .37 * tile.tiltX * u + ripple + .187 * u * u;
        // A preview pixel can straddle a rolled edge. Add the
        // pixel's variance to the squared parabola on the lip.
        const focus = 1 / (1 + 19 * 7 / 12 * footprint ** 2);
        const ridge = Math.max(0, 1 - 19 * focus * (rim - .18 - .31 * ripple) ** 2);
        const corner = Math.sqrt(focus) * ridge ** 2 * Math.max(0, .141 + .68 * tile.gloss + 1.39 * cloud + .67 * rough);
        const vertical = Math.abs(u) > .414;
        const side = vertical ? corner * (.48 + .92 * u) : 0;
        const lip = vertical ? 0 : corner * Math.max(0, .23 - .29 * v);
        const light = main(across, course, level, side, lip, steel)
            + (other ? other(across, course, level, side, lip, steel) : 0);
        const gain = 255 * coverage * power;
        const white = light * (steel ? .72 : .124 + 1.69 * tile.gloss ** 2);
        if (cab) {
            const red = cab((x - mosaic.width - mosaic.inset) / pitch, course, steel, lip, ripple);
            data[2 * i] = gain * (white + .19 * Math.max(0, red - 1.82));
            data[2 * i + 1] = gain * red;
        } else data[i] = gain * white;
    };
}
