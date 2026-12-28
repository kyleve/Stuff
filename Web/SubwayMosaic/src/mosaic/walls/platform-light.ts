import { noise } from '../../rendering/noise.ts';
import type { Mosaic, Tile } from '../layout.ts';
import type { PlatformLight, PlatformStrip } from './geometry.ts';

export function reflectionMap({ tint, second }: PlatformLight, pixels: number) {
    return {
        data: new Uint8ClampedArray(pixels * (second?.panelColor ? 2 : 1)),
        tint: tint ?? [.83, .94, 1.1] as const,
        panelColor: second?.panelColor,
    };
}

// A distant tube crosses many small facets. Its image shortens and
// bows on each one. On the surrounding porcelain the same light leaves
// a continuous streak with a small jump at each joint.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg
// https://www.nycsubway.org/perl/show?161613
export function platformGlint(
    mosaic: Mosaic, source: PlatformLight, energy: number, { data, panelColor }: ReturnType<typeof reflectionMap>,
    footprint = 0,
) {
    const middle = mosaic.width / 2;
    const soft = source.diffuserHeight;
    const spread = soft ? 4 / (soft * soft) : 9.4;
    const porcelain = soft ? 2.7 : 23;
    const polished = source.polishedLetters;
    // A single pixel can span both tubes. A squared parabola of
    // radius r has variance r²/7. Add the variance of the pixel
    // (a box measured in glass units) and reduce the peak to match.
    const sharpness = 1 / (1 + 118 * 7 / 12 * footprint ** 2);
    const peakScale = Math.sqrt(sharpness);
    const power = 2.1 * (mosaic.design.gloss ?? .5) * energy / (.51 + energy);

    function strip({ course, span, power: intensity, slope = 0 }: PlatformStrip) {
        const center = span?.center ?? 0;
        const offset = (span?.separation ?? 0) / 2;
        const scale = span ? 1 / span.radius : 0;
        return (x: number, y: number, glass: boolean) => {
            const d = (Math.abs(x - center) - offset) * scale;
            const angle = y - course - slope * x;
            const reach = angle * angle * (glass ? spread : porcelain);
            // A finite panel ends above the shadow on the adjacent
            // courses. Only a bare tube leaves a long, faint tail.
            const falloff = glass && soft ? Math.max(0, 1 - reach) ** 2 : 1 / (1 + reach);
            return intensity * Math.max(0, 1 - d * d) * (glass ? falloff : falloff ** 3);
        };
    }
    const main = strip(source.main);
    const second = source.second && strip(source.second);
    return (
        i: number, tile: Tile, x: number, y: number, u: number, v: number, cloud: number, rough: number,
        glass: boolean, coverage: number,
    ) => {
        const along = (x - middle) / mosaic.wallTile.width;
        const ripple = glass ? .22 * cloud + .34 * noise(x * .105, y * .2)
            : soft ? .1 * rough + .24 * u * tile.tiltX + .18 * cloud + .104 * noise(.76 * x, 2.13 * y)
                : .095 * rough + .187 * u * tile.tiltX + .065 * cloud + .115 * noise(.88 * x, 1.6 * y);
        const level = (y + mosaic.inset) / mosaic.wallTile.height + tile.tiltY * .46 + ripple;
        const first = main(along, level, glass);
        const light = first + (second ? second(along, level, glass) : 0);
        if (light < (soft ? .008 : .05)) return;
        const hit = 255 * reflect(tile, u, v, cloud, rough, glass, light) * coverage;
        if (panelColor) {
            // Saturate the combined light first. Clipping each lamp
            // separately would turn the brightest overlaps white.
            const total = Math.min(255, hit);
            data[2 * i] = total * first / light;
            data[2 * i + 1] = total - data[2 * i];
        } else data[i] = hit;
    };

    function reflect(tile: Tile, u: number, v: number, cloud: number, rough: number, glass: boolean, light: number) {
        const shine = tile.gloss * tile.gloss;
        if (!glass) return power * light * (soft ? .46 + .88 * shine : .55 + 2.2 * shine);
        if (polished && tile.material === 'letter') {
            // At Classon a few polished faces in each curved stroke
            // catch a bright, nearly white image of the lamp. Most
            // neighbors see only the opposite wall.
            // https://www.nycsubway.org/perl/show?100314
            const ray = v + .64 * tile.tiltY + .28 * u * tile.tiltX + .08 * rough;
            const arc = Math.max(0, 1 - 11 * ray * ray - 1.24 * u * u);
            const facing = Math.max(0, tile.gloss + .23 * cloud - .41);
            const peak = soft ? 8.6 : 23;
            return power * light * (.035 + peak * arc * facing ** 2);
        }
        // At Myrtle–Willoughby the reflection spreads over several
        // courses. Each tilted piece catches a patch of the source
        // with its brightest part a little off center.
        // https://commons.wikimedia.org/wiki/File:IND_Crosstown_Myrtle-Willoughby_Avenues_Mosaic.jpg
        if (soft) {
            const dx = u + .36 * tile.tiltX;
            const dy = v + .47 * tile.tiltY + .23 * u * tile.tiltX;
            const patch = Math.max(0, 1 - 1.7 * dx * dx - 2.6 * dy * dy + .19 * rough);
            const strength = polished ? .56 : tile.material === 'letter' ? .26 : 1;
            // In the brightest part of a diffuser the glare spreads
            // to the whole face. Keep the sharp patches at its edges.
            const focus = 1 / (1 + 1.21 * Math.max(0, light - .95) ** 2);
            const specular = (.31 + 1.22 * shine) * patch ** 2;
            return power * light * strength * (.09 + focus * specular + (1 - focus) * .173);
        }
        // Two thin tubes can resolve within a single piece. Only
        // facets facing the platform pick up their bright cores.
        const ray = v + .87 * tile.tiltY + .32 * u * tile.tiltX + .083 * rough + .167 * u * u;
        const t = Math.abs(ray);
        let spots: number;
        if (footprint && tile.glassPitch) {
            const shape = 1 - 1.68 * u * u;
            const near = Math.max(0, shape - 118 * sharpness * (t - .084) ** 2);
            const far = Math.max(0, shape - 118 * sharpness * (t + .084) ** 2);
            spots = peakScale * (near * near + (1 - sharpness) * far * far);
        } else spots = Math.max(0, 1 - 118 * (t - .084) ** 2 - 1.68 * u * u) ** 2;
        const facing = Math.max(0, tile.gloss + .43 * cloud - .36);
        // The much paler milk glass scatters more of the incident
        // light. A reflection on the dark ground is more distinct.
        const peak = polished ? 8 : tile.material === 'letter' ? 5.2 : 20;
        return power * light * (.024 + .045 * shine + peak * facing ** 2 * spots);
    }
}
