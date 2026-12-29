import { cement, exposedBed } from './ind/exposed-bed.ts';
import { glassTile } from '../rendering/geometry.ts';
import { groutColor, isHistoricTablet, overheadLevel } from './design.ts';
import { hasRim, indFrame } from './ind/frames.ts';
import type { Mosaic, Tile, View } from './layout.ts';
import { glassCoverage, glassMix } from './glass-coverage.ts';
import { grout, packIDs, pixelGrid, rasterize, type PixelGrid } from './raster.ts';
import { isTrackWall } from './walls/canarsie-catalog.ts';
import { backgroundFor, isExpressWall, wallInfo, type WallInfo } from './walls/catalog.ts';
import { overheadShade, softenDistance, wallLighting } from './walls/platform-depth.ts';
import { clearPigment, continuousFinish, indSquare, smaltiPitch, stencilWear } from './walls/geometry.ts';
import { limewash, vaultShade } from './walls/vault.ts';
import { grain, oakGrain, rubbedVarnish, scuffedTimber, varnish } from './walls/wood.ts';
import { platformGlint, reflectionMap } from './walls/platform-light.ts';
import { bandLight, reflectedStrip } from './walls/band-light.ts';
import { periodFinish } from './walls/period-finish.ts';
import { noise, noiseRow } from '../rendering/noise.ts';

type SolidFinish = Exclude<ReturnType<typeof continuousFinish>, 'cement' | undefined>;

const { abs, min, max } = Math;
const ordinary = glassTile(1);
const clamp = (value: number) => min(1, max(0, value));

// The red channel drives bump shading and joint shadows. Green is the
// roughness channel Three.js expects, so one texture can carry both.
export function tileRelief(
    mosaic: Mosaic, view: PixelGrid, wall: WallInfo | null = wallInfo(mosaic.design),
) {
    const lighting = wallLighting(mosaic, view, wall);
    const { source, stripHeight } = lighting;
    const fixture = wall ? mosaic.fixture : undefined;
    // The wall and glass shaders were calibrated at 35% power.
    const power = stripHeight ? overheadLevel(mosaic.design) / .35 : 0;
    const reflection = source?.target === 'platform' && power > 0 && mosaic.design.gloss !== 0
        ? reflectionMap(source, view.columns * view.rows) : undefined;
    return {
        data: new Uint8ClampedArray(view.columns * view.rows * 2),
        pitch: view.pitch,
        top: view.y + mosaic.inset,
        ...lighting,
        band: source?.target === 'band' ? bandLight(mosaic, view, source) : undefined,
        // Gloss changes the strength of a reflection. The fixture
        // itself emits the same light even above a matte wall.
        stripPower: power, stripReflection: power * (mosaic.design.gloss ?? .5) * .54, reflection,
        // A wide direction strip or an export crop can move the
        // center of the mounted light away from the image center.
        fixture: fixture && { ...fixture, center: fixture.center - view.x },
    };
}

export type TileRelief = ReturnType<typeof tileRelief>;

export function render(
    mosaic: Mosaic, view: View, width: number, wallVisible = true,
    height = Math.round(view.height * width / view.width),
) {
    const { field, ...image } = renderSurface(mosaic, pixelGrid(view, width, height), wallVisible ? wallInfo(mosaic.design) : null);
    return { ...image, ids: packIDs(field, width, height) };
}

export function renderSurface(mosaic: Mosaic, view: PixelGrid, wall: WallInfo | null) {
    const relief = tileRelief(mosaic, view, wall);
    return { ...paintTiles(mosaic, view, wall, relief), relief };
}

export function renderProof(mosaic: Mosaic, view: PixelGrid, wallVisible: boolean) {
    const { field, ...image } = paintTiles(mosaic, view, wallVisible ? wallInfo(mosaic.design) : null, undefined);
    return { ...image, ids: packIDs(field, image.width, image.height) };
}

function paintTiles(mosaic: Mosaic, view: PixelGrid, backdrop: WallInfo | null, relief: TileRelief | undefined) {
    const wallVisible = backdrop !== null;
    const { columns: width, rows: height, pitch } = view;
    const { field, pixels, d, stencil, shadow } = rasterize(mosaic, view, wallVisible);
    const { ids: layer, first: origin, stride } = field;
    const coverage = glassCoverage(mosaic.tiles, view, wallVisible);
    const coating = { face: 0, bevel: 0, glaze: 0 };
    const centerSample = { variation: 0, amount: 0, edge: 0, bevel: 0, mix: 0 };
    // The vector file contains the colored polygons, without the
    // sunbeams and depth of field of the photographed platform.
    const shade = relief && wallVisible && overheadShade(mosaic, view);
    const paintPeriod = relief && periodFinish(mosaic, pixels, relief);
    const { wear, style } = mosaic.design;
    const gloss = (mosaic.design.gloss ?? 0.5) * 2;
    const exposure = 0.6 + (mosaic.design.light ?? 0.5) * 0.8;
    const jointColor = parseInt(groutColor(mosaic.design).slice(1), 16);
    const red = jointColor >> 16, green = (jointColor >> 8) & 255, blue = jointColor & 255;
    // Measure light falloff across all the artwork. With only the main
    // tablet's width, a long direction under a short name fades to black.
    const box = wallVisible ? mosaic.wallArea : mosaic.bounds;
    const lightCenter = box.x + box.width * 0.42;
    const falloff = relief?.illumination ? 0 : 2 / max(132, box.width);
    const ind = style === 'ind';
    const profile = indFrame(mosaic.design.tablet);
    const museum = profile?.form === 'museum';
    const inlaid = profile?.form === 'band';
    const backing = backgroundFor(mosaic.design);
    const express = isExpressWall(backing);
    const stripe = inlaid ? profile.row : 0;
    const scale = 1 / pitch;
    const track = wallVisible && isTrackWall(backing);
    const historic = isHistoricTablet(mosaic.design.tablet);
    const raised = historic || (wallVisible && !!mosaic.design.background) || mosaic.tiles.some(tile => tile.cast);
    const shadowOffset = stride * shadow + Math.floor(shadow / 3);
    const ceramic = historic && mosaic.design.tablet !== 'broadway' && mosaic.design.tablet !== 'panel';
    // At preview size a piece can be only three pixels wide. Broaden
    // the reflected line as it shrinks, reducing its peak at the same time.
    const blurAt = (unit: number) => .14 + .45 / (pitch * unit);
    const tube = relief?.stripPower ?? 0;
    const blur = blurAt(1);
    const energy = tube * Math.sqrt(.14 / blur);
    const grainRate = 6.74, poreRate = 17;
    const grainLoss = clamp(1 - pitch / grainRate), poreLoss = clamp(1 - pitch / poreRate);
    const glassPower = ind ? .5 : .26;
    const polish = min(1, 1.6 * energy) * gloss ** 2;
    const convex = profile?.finish === 'convex';
    const matteField = profile?.fieldFinish === 'matte';
    const fineGlass = profile?.finish === 'fine';
    const polished = fineGlass || profile?.finish === 'polished';
    const ceramicRim = hasRim(profile);
    const ceiling = backdrop?.vault && vaultShade(backdrop.vault, mosaic);
    const realistic = relief?.look === 'realistic';
    const source = relief?.source;
    const rail = source?.target === 'rail' ? source : undefined;
    const rolled = source?.target === 'platform' && 'rolled' in source;
    // The same slip looks smoother under diffuse light than
    // under a bright bank of lamps reflected across the tracks.
    const slipContrast = rolled ? .3 + .7 * clamp(Math.sqrt(1.75 * tube * gloss * source.rolled.power)) : 1;
    const glints = relief?.reflection;
    const platform = glints && source?.target === 'platform'
        ? platformGlint(mosaic, source, energy, glints) : undefined;
    const strip = relief && reflectedStrip(mosaic, view, relief, energy);
    // A close fitting concentrates its reflected light in a few rows
    // of glass. At Penn the same glow spreads across the whole border.
    const rowLight = rail ? energy / (.49 + energy) * Math.sqrt(rail.falloff / .33) : 0;
    const reflectionCenter = rowLight ? .16 : mosaic.design.line2 ? .47 : .26;
    const borderLight = energy * (ind ? .36 : .16);

    // These five textures run parallel to the courses, even when a
    // fine cut changes the strength of the grain partway along a row.
    const xAt = (column: number) => view.x + (column + .5) * scale;
    const clouds = noiseRow(width, col => xAt(col) * .83);
    const texture = noiseRow(width, col => xAt(col) * grainRate);
    const pits = noiseRow(width, col => xAt(col) * poreRate + 19);
    const diffusion = noiseRow(width, col => xAt(col) * .078);
    const stains = noiseRow(width, col => xAt(col) * .22 - 21);
    for (let row = 0; row < height; row++) {
        const y = view.y + (row + 0.5) * scale;
        clouds.sample(y * .83);
        texture.sample(y * grainRate);
        pits.sample(y * poreRate + 73);
        diffusion.sample(y * .089);
        stains.sample(y * .21);
        const overhead = 1.01 - 0.0033 * min(25, max(-25, y - mosaic.height / 2));
        const offset = origin + row * stride;
        // Only group adjacent samples. A later piece can interrupt
        // the same tile anywhere along its length.
        for (let first = 0, end: number; first < width; first = end) {
            const id = layer[offset + first];
            end = first + 1;
            while (end < width && layer[offset + end] === id) end++;
            const tile = id === grout ? undefined : mosaic.tiles[id];
            const continuous = tile && continuousFinish(tile);
            if (!tile || tile.material === 'mortar' || continuous === 'cement') {
                paintBed(tile, row, first, end, y);
            } else {
                paintRun(tile, continuous, row, first, end, y, overhead);
            }
        }
    }
    for (const [id, first, end] of stencil) {
        const { rgb: pigment, stencil: finish } = mosaic.tiles[id];
        const deposit = typeof finish === 'object' ? finish.deposit : 0;
        const start = origin + Math.floor(first / width) * stride + first % width;
        for (let i = first, k = start; i < end; i++, k++) {
            // The ID buffer keeps the piece under a wash selectable.
            // Higher IDs belong to later pieces (or the grout sentinel).
            if (layer[k] > id) continue;
            const x = view.x + (i % width + .5) * scale;
            const y = view.y + (Math.floor(i / width) + .5) * scale;
            const fleck = noise(x, y) + .62 * noise(x * 8, y * 8);
            const fade = clamp(wear * (stencilWear + fleck + 8 * max(0, fleck - .35)));
            const opacity = (1 - fade) * clamp((d[k] * scale - .05) * 9);
            if (deposit) {
                // A film of mortar can lighten black glass and darken
                // white glass. It dulls the glaze without filling joints.
                const cover = clamp(opacity * deposit * (1 + .68 * fleck));
                for (let c = 0; c < 3; c++) pixels[4*i+c] += cover * (pigment[c] - pixels[4*i+c]);
                if (relief) relief.data[2*i+1] += cover * (238 - relief.data[2*i+1]);
            } else {
                for (let c = 0; c < 3; c++) pixels[4*i+c] *= 1 - opacity * (1 - pigment[c] / clearPigment);
            }
        }
    }
    if (realistic && paintPeriod && wallVisible) softenDistance(mosaic, field, pixels, width, height, pitch);
    return { pixels, width, height, field };

    // Keep the fine grain on the wall when a crop adds rows above
    // it. Rotate the noise about 22° off the courses and restore
    // contrast lost to bilinear interpolation.
    function dustAt(x: number, y: number) {
        return noise(41 * x + 17 * y, 41 * y - 17 * x) * 1.5;
    }

    function paintBed(tile: Tile | undefined, row: number, first: number, end: number, y: number) {
        let k = origin + row * stride + first;
        let i = row * width + first;
        for (let col = first; col < end; col++, i++, k++) {
            const x = xAt(col);
            const dust = dustAt(x, y);
            // Uneven cuts can leave a gap between courses. No tile, including
            // the first wall tile, should contribute its glaze to that gap.
            if (!tile) {
                if (!wallVisible && !mosaic.backing.some(bed =>
                    x >= bed.x && x <= bed.x + bed.width && y >= bed.y && y <= bed.y + bed.height
                )) continue;
                pixels[4*i] = red + dust * 28;
                pixels[4*i+1] = green + dust * 28;
                pixels[4*i+2] = blue + dust * 28;
                pixels[4*i+3] = 255;
                if (relief) relief.data[2*i+1] = 255;
                continue;
            }
            // Missing foreground squares have no brush ID. An
            // exposed wall still belongs to the removable backdrop.
            if (tile.material === 'mortar') layer[k] = grout;
            const sand = noise(x * 7.1, y * 7.1);
            const grain = noise(x * .92, y * .92);
            const bed = tile.wallSurface === 'cement'
                ? cement(x, y, tile.elevation, pitch, d[k], grain, sand)
                : tile.troweled && exposedBed(x - tile.x, y - tile.y, pitch, d[k], grain, sand);
            const value = bed ? bed.tint + dust * 10 : 24 * grain + 21 * sand + dust * 28;
            for (let c = 0; c < 3; c++) pixels[4*i+c] = tile.rgb[c] * exposure + value;
            pixels[4*i+3] = 255;
            if (relief) {
                relief.data[2*i] = bed ? bed.height : 94 + 21 * sand + 37 * grain;
                relief.data[2*i+1] = 255;
            }
        }
    }

    function paintRun(
        tile: Tile, continuous: SolidFinish | undefined, row: number, first: number, end: number, y: number, overhead: number,
    ) {
        const wall = tile.material === 'wall' || tile.material === 'porcelain';
        const caption = tile.material === 'caption' || tile.material === 'print';
        // Smalti are small pieces of colored glass inset in the wall.
        // Give them a glass joint while keeping them on the wall layer.
        const smalti = tile.wallSurface === 'smalti';
        const flush = inlaid && (tile.material === 'wall' ? express :
            tile.material === 'field' || tile.material === 'outer' || tile.material === 'letter');
        const large = caption || flush || tile.ceramicJoint !== undefined || (wall && !smalti) || (tile.material === 'outer' && style !== 'irt' && !tile.glass)
            || (tile.material === 'rim' && ceramicRim);
        // A whole plaque can span dozens of ordinary tiles. Limit the
        // glaze gradient across a casting to keep both ends illuminated.
        const cast = tile.elevation > 0 || tile.cast || (!wall && ceramic);
        const unit = tile.glass?.pitch ?? (smalti ? smaltiPitch : 1);
        const mix = coverage && tile.glass ? glassMix(pitch * unit) : 0;
        const pores = 1 - mix * poreLoss;
        const grainScale = 1 - mix * grainLoss;
        const glass = !large && !cast;
        // The rolled edges belong to the large porcelain squares.
        // If a glass tablet replaces CHAMBERS, its smaller pieces
        // still catch the overhead tube independently.
        const reflected = rolled && glass ? undefined : platform;
        const streaked = tile.wallSurface === 'streaked';
        const satin = streaked || tile.wallSurface === 'satin';
        // At the former Prince Street exit the lamp runs across
        // the white letters and rim. The blue field scatters it.
        // https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_006.jpg
        const unglazed = matteField && tile.material === 'field';
        // Wall glass keeps its own finish when a different name tablet
        // is installed underneath it.
        const tabletGlass = !wall && !!tile.glass;
        const fine = unglazed || fineGlass && tabletGlass;
        const jointWidth = streaked ? .071 : satin ? .028 : flush ? .034 : glass ? (tile.glass ?? ordinary).joint / 2
            : large ? (tile.ceramicJoint ?? .12) / 2 : .03;
        const steel = continuous === 'steel';
        const bronze = continuous === 'bronze';
        const plaster = continuous === 'plaster';
        const wood = continuous === 'wood';
        const polishedWood = tile.wallSurface === 'varnishedWood';
        const clay = continuous === 'faience';
        const cushioned = profile?.rimFinish === 'cushioned' && tile.material === 'outer';
        const bevelWidth = clay ? .78 : cast ? 0.25 : cushioned ? .26 : large ? 0.125 : fine ? .045 : 0.065;
        const span = cast ? 24 : large ? 6 : unit;
        const dy = (y - tile.y) / (cast ? 16 : large ? 4 : unit);
        const v = cast || smalti ? clamp(dy + .5) - .5 : dy;
        // Anchor the bed to the piece, even when a different
        // wallpaper crop adds tiles before it.
        const bed = noise(tile.x * 3.1, tile.y * 3.1);
        const lipWidth = (cushioned ? .28 : large ? .16 : fine ? .043 : glass ? .058 : .095) * (1 + .65 * bed);
        // The white squares at the back of a track recess keep their
        // ceramic bevel even below the wall plane.
        const level = (cast ? 158 : wall || flush ? 159 : 206) + 44 * tile.elevation + (cast ? 12 : 44) * bed;
        const paving = tile.wallSurface === 'paving';
        // Only uncovered glass and porcelain reflect the overhead tube.
        const matte = unglazed || plaster || wood || (track && wall && cast) ||
            paving || tile.wallSurface === 'granite' || tile.wallSurface === 'curb';
        const reflectionScale = clamp((tile.gloss - 0.77) / 0.23) ** 4;
        const feather = min(49, pitch * unit * 1.03);

        let k = origin + row * stride + first;
        let i = row * width + first;
        for (let col = first; col < end; col++, i++, k++) {
            const x = xAt(col);
            const dust = dustAt(x, y);
            const cloud = clouds.values[col];
            const rough = texture.values[col] * grainScale;
            const fleck = pits.values[col] * pores;
            const offCenter = min(1.8, abs((x - lightCenter) * falloff));
            const chip = wear * max(0, rough + fleck - 0.39) * 0.29;
            const variation = rough * .028 + fleck * .016 + cloud * .012 + chip;
            const rim = d[k] * scale / unit - (continuous ? 0 : variation + jointWidth);
            const center = continuous ? 1 : clamp(0.5 + rim * feather);
            const shoulder = 1 - clamp(rim / bevelWidth);
            let sample;
            if (coverage && mix && d[k] < coverage.maxDistance) {
                centerSample.variation = variation;
                centerSample.amount = center;
                centerSample.edge = shoulder;
                centerSample.bevel = bevelWidth;
                centerSample.mix = mix;
                sample = coverage.sample(col, row, tile, centerSample);
            }
            const amount = sample?.amount ?? center;
            const edge = sample?.edge ?? shoulder;
            let bevel = 0;
            if (edge > 0) {
                const normal = (d[k + stride] - d[k - stride]) * 0.51 + (d[k + 1] - d[k - 1]) * 0.21;
                bevel = edge * (normal * (normal > 0 ? 67 : 30) - 16);
            }
            if (paintPeriod?.(tile, i, x, y, edge, bevel, cloud, rough, fleck, dust, offCenter)) continue;
            const dx = (x - tile.x) / span;
            const u = cast || smalti ? clamp(dx + .5) - .5 : dx;
            const light = (overhead - .06 * offCenter ** 2 + (satin ? .036 : .071) * diffusion.values[col])
                * (shade && !plaster && !wood ? shade(col, y) : 1);
            const edgeDistance = max(-x, x - mosaic.width, -y, y - mosaic.height);
            const patina = clamp((stains.values[col] + 0.03) * 2) * wear;
            let face = (u * tile.tiltX + v * tile.tiltY) * 12 + cloud * 6 + rough * 3;
            let glaze = (1 - 0.65 * v + 0.2 * u) * (glass ? .08 : .2) * reflectionScale;
            if (flush) {
                // A narrow reflection crosses the cream squares above the
                // stripe. Its height shifts a little with each tile's tilt.
                // https://www.nycsubway.org/perl/show?50296
                const ray = y / indSquare - stripe + .76 + .38 * tile.tiltY + .14 * u * tile.tiltX + .075 * cloud;
                const hit = clamp(1 - 7.4 * abs(ray));
                glaze += energy * (.12 + .84 * tile.gloss) * hit ** 2 * (1 - edge);
            } else if (wall) {
                if (strip && (tile.wallSurface === 'glazed' || tile.wallSurface === 'track')) {
                    glaze += strip(tile, x, y, cloud, rough) * (1 - edge);
                }
                if (tile.wallSurface === 'track' && wear) {
                    // Narrow runs of grime descend across the white courses.
                    const drip = noise(3.4 * x + .05 * cloud, .34 * y + 4 * noise(x * .29, y * .087));
                    face -= wear * (278 * clamp((drip - .412) * 12) + 105 * max(0, fleck + rough - .56));
                }
                if (smalti) {
                    // Small facets catch points of light at different angles.
                    const ray = v + tile.tiltY * .7 + u * tile.tiltX + .19 * rough;
                    const spot = clamp(1 - 12 * ray * ray - 4 * u * u);
                    glaze += .73 * tile.gloss ** 5 * spot ** 3 * (1 - edge);
                    face += 29 * (tile.gloss - .34);
                }
                // In 3D the reflected strip follows the actual surface normal.
                const reflection =
                    y + mosaic.inset + 1.54 + 0.24 * cloud + 0.07 * rough + tile.tiltY * 0.82 + u * tile.tiltX;
                face +=
                    (relief ? 0 : clamp((1.06 - abs(reflection)) / 0.56) * 44 * gloss) -
                    5 -
                    (tile.material === 'porcelain' ? 0 : 24 * clamp((mosaic.inset + 0.62 - edgeDistance) * 1.6));
            } else if (large && !caption) {
                face -= 12 * clamp(1 - min(edgeDistance - mosaic.inset + 4, mosaic.inset - edgeDistance) * 1.7);
                if (!reflected && borderLight && y < 0) {
                    const slope = v + .18 * tile.tiltY + .12 * u * tile.tiltX + .09 * cloud;
                    glaze += borderLight * (.19 + tile.gloss) * clamp(1 - abs(slope - .41) * 2.6) ** 2 * (1 - edge);
                }
            } else if (!reflected && !unglazed && glass && tube && y < 18 * unit) {
                // Each small glass face is slightly convex. Where its slope
                // reflects the tube it catches a short, broken ribbon of light.
                // Evaluate it in tile space before a small preview loses the curve.
                const skew = .54 * tile.tiltY + .26 * u * tile.tiltX + .042 * rough + .078 * u * u;
                const ray = v + skew + .012 * (y + mosaic.inset + 1.8) / unit
                    + (unit - 1) * (.24 * cloud + .09 * rough + u * tile.tiltX * .35);
                const spread = unit === 1 ? blur : blurAt(unit);
                const glassLight = (unit === 1 ? energy : tube * Math.sqrt(.14 / spread)) * glassPower;
                const line = clamp(1 - abs(ray) / spread);
                const envelope = clamp(1 - abs(y / unit + 1.2 * cloud - 2.4) * .065);
                glaze += glassLight / unit * envelope ** 2 * (.11 + 1.4 * tile.gloss ** 2)
                    * (.055 + 1.65 * line) * (1 - .9 * edge);
                if (unit > 1) {
                    // The larger faces resolve the reflected fixture at
                    // either side of the stairs and the rounded edges of
                    // each piece. A tilted tile moves its own highlight.
                    const side = x / mosaic.width - .5;
                    const glintX = abs(side + .42 * u + .24 * tile.tiltX) - .43;
                    const glintY = ray + .29 * (y / mosaic.height - .5);
                    const spot = clamp(1 - 15 * glintX * glintX - 8 * glintY * glintY);
                    glaze += glassLight * (unit - 1) * (1 - edge) *
                        (.16 + 1.83 * tile.gloss ** 2) * spot ** 3;
                }
            }
            if (reflected && (!cast || steel) && !unglazed) {
                // Light from the far platform survives a shadow on
                // the wall. Send it to the shader separately from the dye.
                reflected(i, tile, x, y, u, v, cloud, rough, glass,
                    amount * (1 - .86 * edge), (rolled ? 1 : mix) / (pitch * unit), rim);
            } else if (polished && polish && glass && !wall) {
                // A second reflection breaks across the upper part of the
                // polished glass. Each square catches its own strip of it.
                // https://commons.wikimedia.org/wiki/File:IND_96th_Street_Mosaic_Name_Tablet.jpg
                const band = clamp(1 - 3 * abs(y / mosaic.height - reflectionCenter + cloud * .17));
                const ray = v + tile.tiltY * .75 + u * tile.tiltX * .49 + .14 * rough;
                const spot = clamp(1 - 7.2 * ray * ray - 1.92 * u * u);
                glaze += polish * band * tile.gloss ** 2 * (.08 + 1.22 * spot ** 2) * (1 - .77 * edge);
            }
            if (convex && polish && tabletGlass) {
                glaze += convexGlint(tile, x, y, u, v, edge, cloud, rough);
            }
            if (museum && tabletGlass) {
                glaze += museumGlint(tile, y, u, v, edge, cloud, rough);
            }
            if (rowLight && !cast && !caption) {
                glaze += railGlint(tile, x, y, u, v, edge, cloud, rough, fleck, wall, glass);
            }
            if (raised) {
                // The same relief drives the 3D height map and casts a short
                // shadow away from the overhead light in the color pass.
                const above = layer[k - shadowOffset];
                if (above !== grout) face -= 19 * max(0, mosaic.tiles[above].elevation - tile.elevation);
            }
            if (continuous) {
                const surface = shadeSurface(continuous, tile, x, y, v, rim, edge, cloud, rough, fleck, dust, face, bevel);
                face = surface.face;
                bevel = surface.bevel;
                glaze = surface.glaze;
            }
            if (unglazed) {
                glaze = 0;
                bevel *= .25;
                face *= .56;
            } else if (fine) bevel *= .54;
            if (cushioned) {
                // A pale lip rolls into the darker face. Round the
                // reflection across it instead of a sharp white trim.
                face += 17 * edge + 7 * cloud;
                bevel *= .42;
            } else if (satin) {
                if (rolled) glaze = 0;
                // The newer satin squares sit almost flush with their
                // pale joints and have little color variation across a face.
                face *= .45;
                bevel *= .4;
                if (streaked) {
                    // Fine runs in the slip stop at the round lip. Keep
                    // their spacing in wall coordinates, even on a close crop.
                    // https://commons.wikimedia.org/wiki/File:Fulton_Street_NYC_Subway_IND_8th_Avenue_Line_Tiles.jpg
                    const run = noise(x * 2.94 + tile.tiltY * 7 + .09 * cloud, y * .316 + tile.tiltX);
                    const grain = noise(x * 7.82, y * 1.12 + tile.tiltX * 13);
                    face += slipContrast * tile.gloss * (1 - edge) * (16 * run + 14 * grain + 10 * cloud + 7 * rough);
                    face += 9 * edge;
                }
            }
            if (tile.wallSurface === 'granite' || paving) {
                // Coarse mineral grains stay fixed to the stone as the crop grows.
                const grain = 81 * fleck + 59 * rough + 18 * dust + 44 * max(0, cloud - .2);
                face += paving ? grain * .38 * light : grain;
                glaze *= .12;
            } else if (tile.wallSurface === 'curb') {
                // Rain and dirt collect on the lowest inch of the
                // stone. Keep the mark level even as the curb steps up.
                const foot = (tile.shape[2][1] - y) / mosaic.wallTile.height;
                const seam = noise(x * .82 + .33 * cloud, y * .11);
                face += 24 * rough + 11 * fleck + 14 * seam + 23 * cloud;
                face -= 75 * clamp(1.12 - 2.4 * foot + .36 * cloud) + wear * 160 * max(0, seam - .29);
                glaze = 0;
            }
            face -= patina * (tile.material === 'letter' || wall ? 34 : 13);
            // Keep the painted bevels, patina and frame shadow in the
            // color map, including the detail on the smallest glass pieces.
            if (relief) {
                const slope = (u * tile.tiltX + v * tile.tiltY) * (satin || fine ? 18 : large ? 76 : 42);
                const lip = 1 - clamp(rim / lipWidth);
                const crown = 8 * (1 - min(1, u * u + v * v));
                const surface = clay
                    ? 126 + 53 * tile.elevation - (tile.material === 'letter' ? 0 : 39 * edge ** 2) + 7 * cloud + 2 * rough
                    : continuous
                    ? 156 + 43 * tile.elevation + 24 * cloud + 8 * rough + 6 * fleck - (bronze ? 14 * edge : 0)
                    : level + slope + crown - 147 * lip * lip + cloud * 5 + rough;
                const pore = max(0, rough + fleck - .28);
                const mortar = (satin || fine ? 104 : 16) + 8 * cloud - 20 * pore;
                const roughness = clay ? .59 - .101 * gloss + .057 * cloud + .06 * patina - .136 * edge ** 2
                    : polishedWood ? .46 - .15 * gloss + .13 * wear + .04 * cloud
                    : steel ? .396 + .059 * cloud : matte ? .78 : bronze ? .69 - .15 * edge + .09 * cloud
                        : .57 - .15 * gloss - .17 * tile.gloss + .09 * patina + .04 * rough;
                relief.data[2*i] = mortar + amount * max(0, surface - mortar);
                relief.data[2*i+1] = 255 * ((.95 + .1 * fleck) * (1 - amount) + roughness * amount);
            }
            glaze = min(0.92, glaze * gloss);
            const body = amount * (light * exposure * (plaster ? 1 : 1 - 0.14 * edge) - glaze);
            const shine = amount * (face + bevel + glaze * 250);
            const speck = dust * pores;
            const grit = speck * (large ? 4 : 7) + fleck * 5;
            const mortar = (cloud * 29 + rough * 44 + fleck * 45 + speck * 28) * (unglazed ? .35 : 1);
            const ground = light * (1 - amount);
            const common = shine + ground * mortar + grit;
            const rgb = sample?.rgb ?? tile.rgb;
            const printed = pixels[4 * i + 3];
            const r = printed ? pixels[4 * i] : rgb[0];
            const g = printed ? pixels[4 * i + 1] : rgb[1];
            const b = printed ? pixels[4 * i + 2] : rgb[2];
            pixels[4 * i] = r * body + common + ground * (tile.grout?.[0] ?? red);
            pixels[4 * i + 1] = g * body + common + ground * (tile.grout?.[1] ?? green) - patina * 4;
            pixels[4 * i + 2] = b * body + common + ground * (tile.grout?.[2] ?? blue) - patina * 14 + amount * glaze * 19;
            pixels[4 * i + 3] = 255;
        }
    }

    // Keep the less common reflection models outside the main loop.
    // Compiling the grain, every fixture and every material together
    // can stall the first render after a change of station in WebKit.
    function convexGlint(
        tile: Tile, x: number, y: number, u: number, v: number, edge: number, cloud: number, rough: number,
    ) {
        // At Penn the opposite platform lights make little bowed
        // streaks on the glass. Each piece reflects a different
        // part of the same long light, fading towards either edge.
        // https://commons.wikimedia.org/wiki/File:34th_Street_Penn_Station_Mosaic_Tile_005.jpg
        const across = x / mosaic.width - .48;
        const angle = y / mosaic.height - reflectionCenter - .11 * across + .14 * cloud;
        const band = clamp(1 - 3 * abs(angle));
        const ray = v + .42 * tile.tiltY + u * tile.tiltX * .35 + .07 * rough + .28 * u * u;
        const spot = clamp(1 - 12 * ray * ray - 1.84 * u * u);
        const length = clamp(1.1 - 4 * across * across - .14 * noise(x * .11, y * .18));
        return polish * band * length * (1 - .75 * edge)
            * (.22 + tile.gloss * .16 + (.18 + 2.54 * tile.gloss ** 2) * spot ** 2);
    }

    function museumGlint(
        tile: Tile, y: number, u: number, v: number, edge: number, cloud: number, rough: number,
    ) {
        // Across the middle of the polished navy tablet, individual
        // pieces reflect the opposite platform. The glints follow
        // their tilt and gloss, separately from the overhead tube.
        const band = clamp(1 - 2.1 * abs(y / mosaic.height - .56 + cloud * .25));
        const ray = v + tile.tiltY * .92 + u * tile.tiltX * .67 + .23 * rough;
        const spot = clamp(1 - (11 * ray * ray + 2.8 * u * u));
        return band ** 2 * tile.gloss ** 2 * (.04 + .60 * spot ** 3) * (1 - edge);
    }

    function railGlint(
        tile: Tile, x: number, y: number, u: number, v: number, edge: number,
        cloud: number, rough: number, fleck: number, wall: boolean, glass: boolean,
    ) {
        if (!rail) return 0;
        // The rail breaks into separate highlights over the top
        // of the glass. A larger glazed square reflects a longer,
        // rippled strip, with a sharp cutoff at the next joint.
        // https://commons.wikimedia.org/wiki/File:34_Street_IND_wall_vc.jpg
        const course = (y + mosaic.inset) / mosaic.wallTile.height;
        const offset = course - rail.course + (rail.slope ?? 0) * (x - mosaic.width / 2) / mosaic.wallTile.width;
        const band = clamp(1.14 - rail.falloff * abs(offset + .52 * cloud));
        const ripple = .17 * cloud + .077 * rough + .034 * fleck;
        // The ramp's sloping light crosses several large squares
        // before it breaks into spots on the smaller pieces.
        // https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_20_-_IND_Crosstown_Mezzanine.jpg
        const streak = rail.slope && wall;
        const ray = streak ? offset + .19 * tile.tiltY + u * tile.tiltX * .06 + .39 * ripple :
            .77 * v + .87 * tile.tiltY + u * tile.tiltX * .3 + ripple + .13 * u * u;
        const spot = clamp(1.1 - (streak ? 24 : 9.3) * ray * ray - (glass ? 1.68 : .08) * u * u);
        const strength = streak ? .32 + .32 * tile.gloss : .08 + 1.42 * tile.gloss ** 2;
        return rowLight * band * strength * (glass ? .16 + .82 * spot ** 2 : .054 + 2.2 * spot ** 3) * (1 - .85 * edge);
    }

    // Reuse one result for the row loop instead of allocating a
    // color, edge and highlight record at every pixel.
    function coat(face: number, bevel: number, glaze = 0) {
        coating.face = face;
        coating.bevel = bevel;
        coating.glaze = glaze;
        return coating;
    }

    function shadeSurface(
        finish: SolidFinish, tile: Tile, x: number, y: number, v: number, rim: number, edge: number,
        cloud: number, rough: number, fleck: number, dust: number, face: number, bevel: number,
    ) {
        switch (finish) {
            case 'steel': {
                // The brushing runs the length of the metal cover.
                face = 6 * rough + 19 * noise(3.1 * x, .055 * y) + 8 * dust;
                return coat(face, 0);
            }
            case 'faience': {
                // The raised figures share a clay body. Roll each edge
                // into the lower surface without a line of recessed grout.
                // The enamel spans all the strokes of a raised capital.
                const rimLight = tile.material === 'letter' ? 0 : max(0, bevel) / 54;
                const glaze = min(.47, .52 * rimLight ** 2 * (.83 + cloud) + .036 * max(0, 1 - v));
                face += 7 * cloud + 3 * fleck + 6 * noise(x * .31, y * .37);
                bevel *= tile.material === 'letter' ? 0 : .69;
                return coat(face, bevel, glaze);
            }
            case 'bronze': {
                const grain = 21 * rough + 18 * fleck + 20 * cloud + 12 * dust;
                const oxide = clamp((cloud + fleck - .35) * 3) * wear;
                face = grain + 24 * noise(1.7 * x, 1.7 * y) + 14 * noise(.34 * x, .34 * y) - oxide * 24;
                bevel *= .77;
                const glaze = .075 * max(0, grain * .045 + edge - .28);
                return coat(face, bevel, glaze);
            }
            case 'plaster': {
                // Paint on the tunnel piers has a grain even on the broad
                // flat faces. Small pits show through the upper coat.
                face = 12 * dust + 9 * rough + 11 * cloud + 13 * noise(.13 * x, .13 * y)
                    - wear * 136 * max(0, rough + cloud - .34)
                    - wear * 115 * max(0, noise(x * 1.4, y * 15) + noise(x * .29, y * .81) - .5);
                if (tile.wallSurface === 'limewash') face += (ceiling?.(x, y) ?? 0) + limewash(x, y, cloud, rough, wear);
                return coat(face, 0);
            }
            case 'wood': {
                const upright = tile.wallSurface === 'uprightWood';
                face = grain(upright ? y : x, upright ? x : y, wear, rim) + 8 * rough + 12 * dust;
                if (tile.wallSurface === 'matteWood') face = .47 * face + 14 * fleck + 18 * dust;
                if (tile.wallSurface === 'scuffedWood') face = scuffedTimber(x, y, wear, face, fleck);
                if (tile.wallSurface === 'oak') face += oakGrain(x - tile.x, y - tile.y, pitch);
                if (tile.wallSurface === 'rubbedWood' || tile.wallSurface === 'flakedWood') {
                    face += rubbedVarnish(x - tile.x, y - tile.y, wear, tile.wallSurface);
                }
                bevel *= .4;
                if (tile.wallSurface === 'varnishedWood') {
                    face *= .46;
                    return coat(face, bevel, energy * varnish(tile, x, y, wear, rim, pitch));
                }
                return coat(face, bevel);
            }
        }
    }
}
