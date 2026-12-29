import { rolledGlint } from './rolled-light.ts';
import { noise } from '../../rendering/noise.ts';
import type { Mosaic, Tile } from '../layout.ts';
import type { PlatformLight, PlatformStrip, Spot, StripLighting, TubePair } from './geometry.ts';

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
    mosaic: Mosaic, source: PlatformLight, energy: number, map: ReturnType<typeof reflectionMap>,
) {
    const power = 2.1 * (mosaic.design.gloss ?? .5) * energy / (.51 + energy);
    if ('rolled' in source) return rolledGlint(mosaic, source, power, map.data);
    if (!source.spot) return stripGlint(mosaic, source, power, map);
    const wall = source.porcelain && stripGlint(mosaic, { main: source.porcelain }, power, map);
    const lamp = spotLight(mosaic, source.spot);
    return (
        i: number, tile: Tile, x: number, y: number, u: number, v: number, cloud: number, rough: number,
        glass: boolean, coverage: number, footprint = 0, rim = 0,
    ) => {
        if (wall && !glass) return wall(i, tile, x, y, u, v, cloud, rough, glass, coverage, footprint, rim);
        map.data[i] = 255 * power * lamp(tile, x, y, u, v, cloud, rough, glass, footprint) * coverage;
    };
}

function stripGlint(
    mosaic: Mosaic, source: StripLighting, power: number, { data, panelColor }: ReturnType<typeof reflectionMap>,
) {
    const middle = mosaic.width / 2;
    const soft = source.diffuserHeight;
    // A nearby fixture subtends a wider angle. Its reflection
    // spreads further down both the glass and the surrounding tiles.
    const spacing = source.nearTubeSeparation ?? .168;
    const size = spacing / .168;
    const spread = soft ? 4 / (soft * soft) : 9.4 / Math.sqrt(size);
    const porcelain = soft ? 2.7 : 23 / size;
    const focus = 118 / size;
    const nearby = source.nearTubeSeparation !== undefined;
    const polished = source.polishedLetters;
    const cutoff = soft ? .008 : .05;
    // The image falls off much faster on porcelain. Bound its reach
    // using the combined peak so we can skip the normal and texture
    // samples for most of the surrounding wall and wallpaper.
    const peak = source.main.power + (source.second?.power ?? 0);
    const tallest = Math.max(source.main.heightScale ?? 1, source.second?.heightScale ?? 1);
    const halo = tallest * Math.sqrt(Math.max(0, Math.cbrt(peak / cutoff) - 1) / porcelain);

    function strip({ course, span, power: intensity, slope = 0, heightScale = 1 }: PlatformStrip) {
        const glassFocus = spread / (heightScale * heightScale);
        const wallFocus = porcelain / (heightScale * heightScale);
        const center = span?.center ?? 0;
        const offset = (span?.separation ?? 0) / 2;
        const scale = span ? 1 / span.radius : 0;
        return (x: number, y: number, glass: boolean) => {
            const d = (Math.abs(x - center) - offset) * scale;
            const angle = y - course - slope * x;
            const reach = angle * angle * (glass ? glassFocus : wallFocus);
            // A finite panel ends above the shadow on the adjacent
            // courses. Only a bare tube leaves a long, faint tail.
            const falloff = glass && soft ? Math.max(0, 1 - reach) ** 2
                : 1 / (1 + reach + (nearby && glass ? .06 * reach * reach : 0));
            return intensity * Math.max(0, 1 - d * d) * (glass ? falloff : falloff * falloff * falloff);
        };
    }
    const spots = source.glassSpots?.map(spot => spotLight(mosaic, spot));
    const pairs = source.main.pairs && reflectedPairs(source.main.pairs);
    const main = strip(source.main);
    const second = source.second && strip(source.second);
    const start = Math.min(source.main.course, source.second?.course ?? Infinity) - halo;
    const stop = Math.max(source.main.course, source.second?.course ?? -Infinity) + halo;
    const slope = Math.max(Math.abs(source.main.slope ?? 0), Math.abs(source.second?.slope ?? 0));
    return (
        i: number, tile: Tile, x: number, y: number, u: number, v: number, cloud: number, rough: number,
        glass: boolean, coverage: number, footprint = 0, rim = 0,
    ) => {
        const along = (x - middle) / mosaic.wallTile.width;
        const course = (y + mosaic.inset) / mosaic.wallTile.height;
        // Lamps across the platform can lie entirely outside the
        // horizontal strip. Cull each against its own bounds.
        let overhead = pairs && !glass ? pairs(tile, along, course, u, v, cloud, rough, rim) : 0;
        if (glass && spots) {
            for (const lamp of spots) overhead += lamp(tile, x, y, u, v, cloud, rough, glass, footprint);
        }
        if (!glass && !overhead) {
            // Tilt, surface ripple and cloud noise can each move a
            // highlight. The final term covers a sloped bank of lights.
            const padding = (tile.wallSurface === 'glazed' ? 1.7 : .55) + .12 * Math.abs(u) + Math.abs(along) * slope;
            if (course < start - padding || course > stop + padding) return;
        }
        let level: number;
        if (tile.wallSurface === 'glazed') {
            // A reflection breaks at the joints and ripples over the
            // fired surface. A curled lip catches light at a different
            // angle from the flatter center of the tile.
            // https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_012.jpg
            const lip = Math.max(0, 1 - Math.max(0, rim) / .43);
            const waves = .184 * noise(.92 * x, 3.21 * y) + .141 * noise(2.57 * x, 4.3 * y);
            level = course + .95 * tile.tiltY + .14 * tile.tiltX * u + .138 * cloud
                + .04 * rough + waves + (1 + tile.tiltX) * v * lip ** 2 + .13 * u * u;
        } else {
            const ripple = glass ? .22 * cloud + .34 * noise(x * .105, y * .2)
                : nearby ? .122 * rough + .24 * u * tile.tiltX + .106 * cloud + .092 * noise(.99 * x, 1.71 * y)
                : soft ? .1 * rough + .24 * u * tile.tiltX + .18 * cloud + .104 * noise(.76 * x, 2.13 * y)
                    : .095 * rough + .187 * u * tile.tiltX + .065 * cloud + .115 * noise(.88 * x, 1.6 * y);
            level = course + tile.tiltY * (nearby && !glass ? .65 : .46) + ripple;
        }
        const first = main(along, level, glass);
        const light = first + (second ? second(along, level, glass) : 0);
        if (light < (tile.wallSurface === 'glazed' ? .00045 : cutoff)) {
            if (overhead) data[panelColor ? 2 * i : i] = 255 * power * overhead * coverage;
            return;
        }
        const reflected = reflect(tile, u, v, cloud, rough, glass, light, footprint, rim);
        const lamps = power * overhead;
        const hit = 255 * (reflected + lamps) * coverage;
        if (panelColor) {
            // Saturate the combined light first. Clipping each lamp
            // separately would turn the brightest overlaps white.
            const total = Math.min(255, hit);
            data[2 * i] = lamps ? total * (lamps + reflected * first / light) / (reflected + lamps)
                : total * first / light;
            data[2 * i + 1] = total - data[2 * i];
        } else data[i] = hit;
    };

    function reflect(
        tile: Tile, u: number, v: number, cloud: number, rough: number, glass: boolean,
        light: number, footprint: number, rim: number,
    ) {
        const shine = tile.gloss * tile.gloss;
        if (tile.wallSurface === 'glazed') {
            // The source is diffuse at the rolled edges. Scale the
            // whole reflection with the lamp, even at the ends of a bank.
            const lip = Math.max(0, 1 - Math.abs(rim - .14) * 6.54);
            const scatter = Math.sqrt(light);
            const side = Math.max(0, .96 * tile.gloss + .4 * cloud + .17 * rough + .38 * tile.tiltY);
            return power * (light * (.21 + 1.64 * shine)
                + scatter * (.258 + (.45 + 4.6 * side ** 2) * lip ** 2 * Math.abs(v)));
        }
        if (!glass && nearby) return power * light * (.25 + 2.05 * shine);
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
            const detail = 1 / (1 + 1.21 * Math.max(0, light - .95) ** 2);
            const specular = (.31 + 1.22 * shine) * patch ** 2;
            return power * light * strength * (.09 + detail * specular + (1 - detail) * .173);
        }
        // Two thin tubes can resolve within a single piece. Only
        // facets facing the platform pick up their bright cores.
        const ray = nearby
            ? v + .71 * tile.tiltY + .34 * u * tile.tiltX + .088 * rough + (.08 - tile.tiltY) * u * u + .22 * cloud
            : v + .87 * tile.tiltY + .32 * u * tile.tiltX + .083 * rough + .167 * u * u;
        const t = Math.abs(ray);
        // A single pixel can span both tubes. A squared parabola of
        // radius r has variance r²/7. Add the variance of the pixel
        // measured in this piece's glass units and reduce the peak.
        const curve = nearby ? focus * (1 + .61 * tile.tiltX + .38 * cloud) : focus;
        const sharpness = 1 / (1 + curve * 7 / 12 * footprint ** 2);
        const shape = 1 - 1.68 * u * u;
        const gap = nearby ? spacing * (.42 + .7 * tile.tiltX + .3 * cloud) : spacing / 2;
        const near = Math.max(0, shape - curve * sharpness * (t - gap) ** 2);
        const far = Math.max(0, shape - curve * sharpness * (t + gap) ** 2);
        const spots = Math.sqrt(sharpness) * (near * near + (1 - sharpness) * far * far);
        if (nearby) {
            // At 46 St either tube can disappear where a piece tilts
            // away. Its image wraps onto the curved lip, especially
            // around the wedges that follow a rounded letter.
            // https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg
            const bevel = Math.max(0, 1 - 494 * sharpness * (rim - .054) ** 2);
            const lip = bevel ** 2 * (.45 + 4.9 * v * v) * Math.sqrt(sharpness);
            const tilt = Math.sign(ray) * tile.tiltX;
            const facing = Math.max(0, .68 * tile.gloss + .41 * cloud + .57 * tilt + .144);
            const peak = tile.material === 'letter' ? 2.45 : 6.73;
            return power * light * (.012 + .015 * shine + .2 * lip + peak * facing ** 2 * spots);
        }
        const facing = Math.max(0, tile.gloss + .43 * cloud - .36);
        // The much paler milk glass scatters more of the incident
        // light. A reflection on the dark ground is more distinct.
        const peak = polished ? 8 : tile.material === 'letter' ? 5.2 : 20;
        return power * light * (.024 + .045 * shine + peak * facing ** 2 * spots);
    }
}

// Looking across the tracks, the same fixture can appear nearly
// vertical or slope from one tile onto the next. Each tube narrows
// toward its far end. The white reflector between them is dimmer.
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_19_-_Uptown_Trains.jpg
// https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-15)_28_-_Downtown_Trains.jpg
function reflectedPairs(pairs: readonly TubePair[]) {
    const lamps = pairs.map(({ top: [x, y], bottom: [endX, endY], separation, power }) => ({
        left: Math.min(x, endX) - 2 * separation,
        right: Math.max(x, endX) + 2 * separation,
        top: y - .6, bottom: endY + .6,
        x, y, run: endX - x, scale: 1 / (endY - y), spacing: 1 / separation, power,
    }));
    return (tile: Tile, x: number, y: number, u: number, v: number, cloud: number, rough: number, rim: number) => {
        if (tile.material !== 'wall' || tile.wallSurface && tile.wallSurface !== 'glazed') return 0;
        let energy = 0;
        for (const lamp of lamps) {
            if (x < lamp.left || x > lamp.right || y < lamp.top || y > lamp.bottom) continue;
            // Preserve a jump at each joint and a smaller ripple within
            // each face, even where the reflection crosses a color band.
            const lip = Math.max(0, 1 - Math.max(0, rim) / .61) ** 2;
            const dy = .36 * tile.tiltY + .12 * cloud + .086 * rough + .79 * lip * v;
            const t = (y - lamp.y + dy) * lamp.scale;
            const end = Math.max(0, -t, t - 1);
            if (end > .2) continue;
            const dx = .234 * tile.tiltX - .4 * u * v + .089 * cloud + .067 * rough + .47 * lip * u;
            const column = x + dx - lamp.x - t * lamp.run;
            const d = Math.abs(column) * lamp.spacing / (1 - .2 * t);
            const tube = 1 / (1 + (4.28 * (d - .5)) ** 6);
            const reflector = 1 / (1 + d ** 24);
            energy += lamp.power * (.52 * tube + .61 * reflector) / (1 + (17 * end) ** 6);
        }
        return energy * (.95 + .112 * tile.gloss);
    };
}

// In the 2003 view of 46 St a small light is reflected under
// the TH. It spreads down the glossy exit tiles. On the curved
// glass each facet catches a distinct, nearly round point.
// https://www.nycsubway.org/perl/show?27769
function spotLight(mosaic: Mosaic, spot: Spot) {
    const { width, height } = mosaic.wallTile;
    const cx = mosaic.width / 2 + spot.center * width;
    const cy = spot.course * height - mosaic.inset;
    const rx = width * spot.spreadX, ry = height * spot.spreadY;
    return (
        tile: Tile, x: number, y: number, u: number, v: number, cloud: number, rough: number,
        glass: boolean, footprint: number,
    ) => {
        const dx = (x - cx) / rx;
        if (Math.abs(dx) > 3) return 0;
        const dy = (y - cy) / ry;
        if (Math.abs(dy) > 3) return 0;
        const a = dx + .47 * tile.tiltX + .096 * cloud;
        const b = dy + .32 * tile.tiltY + .082 * rough;
        const falloff = Math.max(0, 1 / (1 + a * a + b * b) - .105);
        if (!falloff) return 0;
        const shine = tile.gloss * tile.gloss;
        let strength: number;
        if (glass && spot.shape === 'strip') {
            // In the steep view of the lamp at Steinway, a horizontal
            // streak crosses each piece. The mortar breaks the line.
            // https://www.nycsubway.org/perl/show?130079
            const ray = v + .41 * tile.tiltY + .16 * u * tile.tiltX + .11 * rough;
            const focus = 1 / (1 + 6 * footprint * footprint);
            const peak = Math.max(0, 1 - 13 * focus * ray * ray - 1.1 * u * u + .21 * cloud);
            const facing = Math.max(0, .11 + shine + .37 * cloud + .64 * tile.tiltX);
            strength = .22 + .18 * shine + 2.8 * Math.sqrt(focus) * peak ** 2 * facing;
        } else if (glass) {
            // As a pixel comes to span the whole spot, widen
            // the highlight and conserve its integrated energy.
            const focus = 1 / (1 + 8 * footprint * footprint);
            const du = u + .75 * tile.tiltX + .21 * rough;
            const dv = v + .68 * tile.tiltY + .31 * cloud;
            const lit = 1 / (1 + (17 * du * du + 25 * dv * dv) * focus);
            const facing = Math.max(.05, .1 + shine + .72 * cloud + .63 * tile.tiltX);
            strength = .17 + .13 * shine + 5.64 * focus * lit ** 2 * facing;
        } else {
            // The dark fired caption and the purple surround show the
            // source clearly. On the white wall its contrast falls away.
            const fired = tile.material === 'caption' || tile.material === 'print';
            const contrast = fired ? 2.12 : tile.material === 'wall' ? .05 : 1;
            const lobe = 1 / (1 + 12 * (u + .33 * tile.tiltX) ** 2 + 4 * (v + .7 * tile.tiltY) ** 2);
            strength = contrast * (.45 + .68 * shine + .17 * rough + .36 * cloud + .8 * lobe);
        }
        return spot.power * strength * falloff ** 2;
    };
}
