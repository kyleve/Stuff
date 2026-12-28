import { noise } from '../../rendering/noise.ts';
import type { Mosaic, Tile } from '../layout.ts';
import type { PlatformLight, PlatformStrip } from './geometry.ts';

// A distant tube crosses many small facets. Its image shortens and
// bows on each one. On the surrounding porcelain the same light leaves
// a continuous streak with a small jump at each joint.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg
// https://www.nycsubway.org/perl/show?161613
export function platformGlint(mosaic: Mosaic, source: PlatformLight, energy: number) {
    const middle = mosaic.width / 2;
    const power = 2.1 * (mosaic.design.gloss ?? .5) * energy / (.51 + energy);

    function strip({ course, span, power: intensity, slope = 0 }: PlatformStrip) {
        const center = span?.center ?? 0;
        const offset = (span?.separation ?? 0) / 2;
        const scale = span ? 1 / span.radius : 0;
        return (x: number, y: number, glass: boolean) => {
            const d = (Math.abs(x - center) - offset) * scale;
            const angle = y - course - slope * x;
            const falloff = 1 / (1 + angle * angle * (glass ? 9.4 : 35));
            return intensity * Math.max(0, 1 - d * d) * (glass ? falloff : falloff ** 3);
        };
    }
    const main = strip(source.main);
    const second = source.second && strip(source.second);
    return (tile: Tile, x: number, y: number, u: number, v: number, cloud: number, rough: number, glass: boolean) => {
        const along = (x - middle) / mosaic.wallTile.width;
        const ripple = glass ? .22 * cloud + .34 * noise(x * .105, y * .2) : .042 * rough + .11 * u * tile.tiltX + .038 * cloud;
        const level = (y + mosaic.inset) / mosaic.wallTile.height + tile.tiltY * .46 + ripple;
        const light = main(along, level, glass) + (second ? second(along, level, glass) : 0);
        if (light < .05) return 0;
        const shine = tile.gloss * tile.gloss;
        if (!glass) return power * light * (.55 + 2.2 * shine);
        // Two thin tubes can resolve within a single piece. Only
        // facets facing the platform pick up their bright cores.
        const ray = v + .87 * tile.tiltY + .32 * u * tile.tiltX + .083 * rough + .167 * u * u;
        const spot = Math.max(0, 1 - 118 * (Math.abs(ray) - .084) ** 2 - 1.68 * u * u);
        const facing = Math.max(0, tile.gloss + .43 * cloud - .36);
        // The much paler milk glass scatters more of the incident
        // light. A reflection on the dark ground is more distinct.
        const peak = tile.material === 'letter' ? 5.2 : 20;
        return power * light * (.024 + .045 * shine + peak * facing ** 2 * spot ** 2);
    };
}
