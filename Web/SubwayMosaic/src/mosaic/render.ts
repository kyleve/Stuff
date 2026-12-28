import { random } from '../rendering/geometry.ts';
import { groutColor, isHistoricTablet, overheadLevel } from './design.ts';
import { hasRim, indFrame } from './ind/frames.ts';
import type { Mosaic, View } from './layout.ts';
import { isTrackWall } from './walls/canarsie-catalog.ts';
import { backgroundFor, isExpressWall, wallInfo, type WallInfo } from './walls/catalog.ts';
import { overheadShade, softenDistance, stripHeight, wallLighting } from './walls/platform-depth.ts';
import { indSquare, plastered, seamless, smaltiPitch, wooden } from './walls/geometry.ts';
import { limewash } from './walls/vault.ts';
import { grain, rubbedVarnish } from './walls/bench.ts';
import { platformGlint, reflectionMap } from './walls/platform-light.ts';
import { bandLight, reflectedStrip } from './walls/band-light.ts';
import { periodFinish } from './walls/period-finish.ts';
import { noise } from '../rendering/noise.ts';

const { abs, min, max, ceil } = Math;
const clamp = (value: number) => min(1, max(0, value));
const grout = 0xffffffff;

// Scan the polygons back to front. Unlike a stroked grid, an ID buffer only
// leaves a joint where two *visible* pieces meet, including around cut tiles.
function rasterize(mosaic: Mosaic, view: View, width: number, height: number, wall: boolean) {
    // Two long lines, a sign strip and wallpaper can exceed 65,535 pieces.
    const ids = new Uint32Array(width * height).fill(grout);
    const pitch = width / view.width;
    const hits: number[] = [];
    // A stencil can span many tiles. Remember just the horizontal runs
    // of pigment, leaving the wall's IDs, bevels and normals intact.
    const stencil: [id: number, start: number, end: number][] = [];
    function span(id: number, start: number, end: number) {
        if (mosaic.tiles[id].stencil) stencil.push([id, start, end]);
        else if (mosaic.tiles[id].wallSurface === 'ink') {
            // Ink goes on after the bevel pass. A later tile can cover
            // the printed square, including when a user swaps the wall.
            for (let i = start; i < end; i++) if (ids[i] < id) ids[i] = id;
        } else ids.fill(id, start, end);
    }
    function fill(id: number) {
        const { shape } = mosaic.tiles[id];
        let top = height,
            bottom = 0,
            left = width,
            right = 0;
        for (const [x, y] of shape) {
            const u = (x - view.x) * pitch,
                v = (y - view.y) * pitch;
            top = min(top, v);
            bottom = max(bottom, v);
            left = min(left, u);
            right = max(right, u);
        }
        if (left >= right || top >= bottom) return;
        for (let row = max(0, ceil(top - 0.5)); row < bottom - 0.5; row++) {
            const y = view.y + (row + 0.5) / pitch;
            hits.length = 0;
            let prev = shape[shape.length - 1];
            for (const pt of shape) {
                if ((pt[1] > y) !== (prev[1] > y)) {
                    const x = pt[0] + ((prev[0] - pt[0]) * (y - pt[1])) / (prev[1] - pt[1]);
                    hits.push(max(0, min(width, ceil((x - view.x) * pitch - 0.5))));
                }
                prev = pt;
            }
            if (hits.length === 2) {
                span(id, row * width + min(hits[0], hits[1]), row * width + max(hits[0], hits[1]));
            } else {
                hits.sort((a, b) => a - b);
                for (let j = 1; j < hits.length; j += 2)
                    span(id, row * width + hits[j - 1], row * width + hits[j]);
            }
        }
    }
    // Fire lettering onto the glazed squares after finding their joints.
    // The same buffer then gives the brush a distinct ID for each stroke.
    const print: number[] = [];
    mosaic.tiles.forEach(({ material, wallSurface }, id) => {
        if (!wall && material === 'wall') return;
        if (material === 'print' || wallSurface === 'ink') print.push(id);
        else fill(id);
    });
    const d = distances(ids, width);
    for (const id of print) fill(id);
    return { ids, d, stencil };
}

// A two-pass chamfer distance transform gives a height field for the grout
// and beveled edges. Distances beyond the bevel don't affect the shading.
function distances(ids: Uint32Array, width: number) {
    const d = new Float32Array(ids.length);
    d.fill(64);
    for (const direction of [1, -1]) {
        const step = direction * width;
        for (let i = direction === 1 ? 0 : ids.length - 1; i >= 0 && i < ids.length; i += direction) {
            const id = ids[i];
            const x = i % width;
            const before = x - direction >= 0 && x - direction < width;
            const after = x + direction >= 0 && x + direction < width;
            let v = d[i];
            if (before) v = min(v, id === ids[i - direction] ? d[i - direction] + 1 : 0.5);
            const adjacent = i - step;
            if (adjacent >= 0 && adjacent < ids.length) {
                v = min(v, id === ids[adjacent] ? d[adjacent] + 1 : 0.5);
                if (before) v = min(v, id === ids[adjacent - direction] ? d[adjacent - direction] + 1.414 : 0.707);
                if (after) v = min(v, id === ids[adjacent + direction] ? d[adjacent + direction] + 1.414 : 0.707);
            }
            d[i] = v;
        }
    }
    return d;
}

// The red channel drives displacement and bump shading. Green is the
// roughness channel Three.js expects, so one texture can carry both.
export function tileRelief(
    mosaic: Mosaic, view: View, width: number, height: number, wall: WallInfo | null = wallInfo(mosaic.design),
) {
    const heightAbove = wall ? stripHeight(mosaic, wall) : 1.8;
    const fixture = wall ? mosaic.fixture : undefined;
    const power = heightAbove ? overheadLevel(mosaic.design) / .35 : 0;
    const source = wall?.reflection;
    const reflection = source?.target === 'platform' && power > 0 && mosaic.design.gloss !== 0
        ? reflectionMap(source, width * height) : undefined;
    return {
        data: new Uint8ClampedArray(width * height * 2),
        pitch: width / view.width,
        top: view.y + mosaic.inset,
        illumination: wall ? wallLighting(mosaic, view, wall) : undefined,
        band: source?.target === 'band' ? bandLight(mosaic, view, source) : undefined,
        stripHeight: heightAbove ?? 0,
        // The wall and glass shaders were calibrated at 35% power.
        // Changing the preset must not rescale manually chosen levels.
        stripPower: power, reflection,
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
    const wall = wallVisible ? wallInfo(mosaic.design) : null;
    const relief = tileRelief(mosaic, view, width, height, wall);
    return { ...paintTiles(mosaic, view, width, wall, height, relief), relief };
}

export function renderProof(mosaic: Mosaic, view: View, width: number, wallVisible: boolean, height: number) {
    return paintTiles(mosaic, view, width, wallVisible ? wallInfo(mosaic.design) : null, height, undefined);
}

function paintTiles(
    mosaic: Mosaic, view: View, width: number, backdrop: WallInfo | null, height: number, relief: TileRelief | undefined,
) {
    const wallVisible = backdrop !== null;
    const pitch = width / view.width;
    const { ids, d, stencil } = rasterize(mosaic, view, width, height, wallVisible);
    const pixels = new Uint8ClampedArray(width * height * 4);
    // The vector file contains the colored polygons, without the
    // sunbeams and depth of field of the photographed platform.
    const shade = relief && wallVisible && overheadShade(mosaic, view.x, width, pitch);
    const finish = relief && periodFinish(mosaic, pixels, relief);
    const dice = random(104);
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
    const plaque = mosaic.design.motif === 'beaver' || mosaic.design.motif === 'stockade';
    const track = wallVisible && isTrackWall(backing);
    const historic = isHistoricTablet(mosaic.design.tablet);
    const raised = historic || plaque || (wallVisible && !!mosaic.design.background);
    const ceramic = historic && mosaic.design.tablet !== 'broadway' && mosaic.design.tablet !== 'panel';
    const shadow = Math.max(1, Math.round(pitch * 0.48));
    // At preview size a piece can be only three pixels wide. Broaden
    // the reflected line as it shrinks, reducing its peak at the same time.
    const blurAt = (unit: number) => .14 + .45 / (pitch * unit);
    const tube = relief?.stripPower ?? 0;
    const blur = blurAt(1);
    const energy = tube * Math.sqrt(.14 / blur);
    const glassPower = ind ? .5 : .26;
    const polish = min(1, 1.6 * energy) * gloss ** 2;
    const convex = profile?.finish === 'convex';
    const fineGlass = profile?.finish === 'fine';
    const polished = fineGlass || profile?.finish === 'polished';
    const ceramicRim = hasRim(profile);
    const ceiling = backdrop?.vault && limewash(backdrop.vault, mosaic.width / 2, -mosaic.inset, wear);
    const source = backdrop?.reflection;
    const rail = relief && source?.target === 'rail' ? source : undefined;
    const glints = relief?.reflection;
    const platform = glints && source?.target === 'platform' ? platformGlint(mosaic, source, energy, glints) : undefined;
    const strip = relief && reflectedStrip(mosaic, view, relief, energy);
    // A close fitting concentrates its reflected light in a few rows
    // of glass. At Penn the same glow spreads across the whole border.
    const rowLight = rail ? energy / (.49 + energy) * Math.sqrt(rail.falloff / .33) : 0;
    const reflectionCenter = rowLight ? .16 : mosaic.design.line2 ? .47 : .26;
    const borderLight = energy * (ind ? .36 : .16);
    for (let row = 0, i = 0; row < height; row++) {
        const y = view.y + (row + 0.5) * scale;
        const overhead = 1.01 - 0.0033 * min(25, max(-25, y - mosaic.height / 2));
        for (let col = 0; col < width; col++, i++) {
            const x = view.x + (col + 0.5) * scale;
            const dust = dice() - 0.5;
            // Uneven cuts can leave a gap between courses. No tile, including
            // the first wall tile, should contribute its glaze to that gap.
            if (ids[i] === grout) {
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
            const tile = mosaic.tiles[ids[i]];
            const wall = tile.material === 'wall' || tile.material === 'porcelain';
            const caption = tile.material === 'caption' || tile.material === 'print';
            // Smalti are small pieces of colored glass inset in the wall.
            // Give them a glass joint while keeping them on the wall layer.
            const smalti = tile.wallSurface === 'smalti';
            const flush = inlaid && (tile.material === 'wall' ? express :
                tile.material === 'field' || tile.material === 'outer' || tile.material === 'letter');
            const large = caption || flush || (wall && !smalti) || (tile.material === 'outer' && style !== 'irt')
                || (tile.material === 'rim' && ceramicRim);
            // A whole plaque can span dozens of ordinary tiles. Limit the
            // glaze gradient across a casting to keep both ends illuminated.
            const cast = tile.elevation > 0 || (!wall && (ceramic || (plaque && y > mosaic.height + mosaic.inset)));
            const cloud = noise(x * 0.83, y * 0.83);
            const rough = noise(x * 6.74, y * 6.74);
            const fleck = noise(x * 17 + 19, y * 17 + 73);
            const offCenter = min(1.8, abs((x - lightCenter) * falloff));
            const chip = wear * max(0, rough + fleck - 0.39) * 0.29;
            const glass = !large && !cast;
            const satin = tile.wallSurface === 'satin';
            const fine = fineGlass && !!tile.glassPitch;
            const joint = (tile.glassJoint !== undefined ? tile.glassJoint / 2 : satin ? .028 : flush ? .034 : glass ? .044 : large ? .06 : .03)
                + rough * .028 + fleck * .016 + cloud * .012 + chip;
            const unit = tile.glassPitch ?? (smalti ? smaltiPitch : 1);
            const bronze = tile.wallSurface === 'bronze';
            const plaster = plastered(tile.wallSurface);
            const wood = wooden(tile.wallSurface);
            const continuous = seamless(tile.wallSurface);
            const rim = d[i] * scale / unit - (continuous ? 0 : joint);
            const amount = continuous ? 1 : clamp(0.5 + rim * min(49, pitch * unit * 1.03));
            const edge = 1 - clamp(rim / (cast ? 0.25 : large ? 0.125 : fine ? .045 : 0.065));
            let bevel = 0;
            if (edge > 0 && col > 0 && col + 1 < width && row > 0 && row + 1 < height) {
                const normal = (d[i + width] - d[i - width]) * 0.51 + (d[i + 1] - d[i - 1]) * 0.21;
                bevel = edge * (normal * (normal > 0 ? 67 : 30) - 16);
            }
            if (finish?.(tile, i, x, y, edge, bevel, cloud, rough, fleck, dust, offCenter)) continue;
            const dx = (x - tile.x) / (cast ? 24 : large ? 6 : unit);
            const dy = (y - tile.y) / (cast ? 16 : large ? 4 : unit);
            const u = cast || smalti ? clamp(dx + .5) - .5 : dx;
            const v = cast || smalti ? clamp(dy + .5) - .5 : dy;
            const light = (overhead - .06 * offCenter ** 2 + (satin ? .036 : .071) * noise(x * 0.078, y * 0.089))
                * (shade && !plaster && !wood ? shade(col, y) : 1);
            const edgeDistance = max(-x, x - mosaic.width, -y, y - mosaic.height);
            const patina = clamp((noise(x * 0.22 - 21, y * 0.21) + 0.03) * 2) * wear;
            let face = (u * tile.tiltX + v * tile.tiltY) * 12 + cloud * 6 + rough * 3;
            let glaze = (1 - 0.65 * v + 0.2 * u) * (glass ? .08 : .2) * clamp((tile.gloss - 0.77) / 0.23) ** 4;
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
                } else if (tile.wallSurface === 'glazed' && source?.target !== 'band') {
                    // Fine ripples in the fired glaze break up the reflection
                    // from across the tracks. Tilt shifts it on each square.
                    // https://commons.wikimedia.org/wiki/File:145th_Street_Station_001.jpg
                    const level = (y + mosaic.inset) / mosaic.wallTile.height;
                    const ray = level + 1.08 * tile.tiltY + u * tile.tiltX * .39 + .27 * cloud + .22 * rough + .068 * fleck;
                    const reflection = clamp(1.2 - 2.5 * abs(ray + 2.9));
                    const line = clamp(1.1 - 5.2 * abs(ray + 1.64));
                    const shine = .12 + .74 * tile.gloss ** 2;
                    glaze += shine * (.076 + .75 * reflection ** 3 + .27 * line ** 2) * (1 - edge);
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
                if (!platform && borderLight && y < 0) {
                    const slope = v + .18 * tile.tiltY + .12 * u * tile.tiltX + .09 * cloud;
                    glaze += borderLight * (.19 + tile.gloss) * clamp(1 - abs(slope - .41) * 2.6) ** 2 * (1 - edge);
                }
            } else if (!platform && glass && tube && y < 18 * unit) {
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
            if (platform && !cast) {
                // Light from the far platform survives a shadow on
                // the wall. Send it to the shader separately from the dye.
                platform(i, tile, x, y, u, v, cloud, rough, glass, amount * (1 - .86 * edge));
            } else if (polished && polish && glass) {
                // A second reflection breaks across the upper part of the
                // polished glass. Each square catches its own strip of it.
                // https://commons.wikimedia.org/wiki/File:IND_96th_Street_Mosaic_Name_Tablet.jpg
                const band = clamp(1 - 3 * abs(y / mosaic.height - reflectionCenter + cloud * .17));
                const ray = v + tile.tiltY * .75 + u * tile.tiltX * .49 + .14 * rough;
                const spot = clamp(1 - 7.2 * ray * ray - 1.92 * u * u);
                glaze += polish * band * tile.gloss ** 2 * (.08 + 1.22 * spot ** 2) * (1 - .77 * edge);
            }
            if (convex && polish && tile.glassPitch) {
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
                glaze += polish * band * length * (1 - .75 * edge)
                    * (.22 + tile.gloss * .16 + (.18 + 2.54 * tile.gloss ** 2) * spot ** 2);
            }
            if (museum && tile.glassPitch) {
                // Across the middle of the polished navy tablet, individual
                // pieces reflect the opposite platform. The glints follow
                // their tilt and gloss, separately from the overhead tube.
                const band = clamp(1 - 2.1 * abs(y / mosaic.height - .56 + cloud * .25));
                const ray = v + tile.tiltY * .92 + u * tile.tiltX * .67 + .23 * rough;
                const spot = clamp(1 - (11 * ray * ray + 2.8 * u * u));
                glaze += band ** 2 * tile.gloss ** 2 * (.04 + .60 * spot ** 3) * (1 - edge);
            }
            if (rail && rowLight && !cast && !caption) {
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
                glaze += rowLight * band * strength * (glass ? .16 + .82 * spot ** 2 : .054 + 2.2 * spot ** 3) * (1 - .85 * edge);
            }
            if (raised && row >= shadow && col >= shadow / 3) {
                // The same relief drives the 3D height map and casts a short
                // shadow away from the overhead light in the color pass.
                const above = ids[i - width * shadow - Math.floor(shadow / 3)];
                if (above !== grout) face -= 19 * max(0, mosaic.tiles[above].elevation - tile.elevation);
            }
            if (bronze) {
                const grain = 21 * rough + 18 * fleck + 20 * cloud + 12 * dust;
                const oxide = clamp((cloud + fleck - .35) * 3) * wear;
                face = grain + 24 * noise(1.7 * x, 1.7 * y) + 14 * noise(.34 * x, .34 * y) - oxide * 24;
                bevel *= .77;
                glaze = .075 * max(0, grain * .045 + edge - .28);
            }
            if (plaster) {
                // Paint on the tunnel piers has a grain even on the broad
                // flat faces. Small pits show through the upper coat.
                face = 12 * dust + 9 * rough + 11 * cloud + 13 * noise(.13 * x, .13 * y)
                    - wear * 136 * max(0, rough + cloud - .34)
                    - wear * 115 * max(0, noise(x * 1.4, y * 15) + noise(x * .29, y * .81) - .5);
                if (ceiling && tile.wallSurface === 'vault') face += ceiling(x, y, cloud, rough);
                bevel = 0;
                glaze = 0;
            }
            if (wood) {
                const upright = tile.wallSurface === 'uprightWood';
                face = grain(upright ? y : x, upright ? x : y, wear, rim) + 8 * rough + 12 * dust;
                if (tile.wallSurface === 'rubbedWood') face += rubbedVarnish(x - tile.x, y - tile.y, wear);
                bevel *= .4;
                glaze = 0;
            }
            if (fine) bevel *= .54;
            if (satin) {
                // The newer satin squares sit almost flush with their
                // pale joints and have little color variation across a face.
                face *= .45;
                bevel *= .4;
            }
            if (tile.wallSurface === 'granite') {
                // Coarse mineral grains stay fixed to the stone as the crop grows.
                face += 81 * fleck + 59 * rough + 18 * dust + 44 * max(0, cloud - .2);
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
            // color map. Many of these details are smaller than a mesh cell.
            if (relief) {
                // Anchor each piece to its position, independent of how many
                // wall tiles were added when framing the wallpaper.
                const bed = noise(tile.x * 3.1, tile.y * 3.1);
                const slope = (u * tile.tiltX + v * tile.tiltY) * (satin || fine ? 18 : large ? 76 : 42);
                const lip = 1 - clamp(rim / ((large ? .16 : fine ? .043 : glass ? .058 : .095) * (1 + .65 * bed)));
                const crown = 8 * (1 - min(1, u * u + v * v));
                // The white squares at the back of a track recess
                // keep their ceramic bevel even below the wall plane.
                const level = (cast ? 158 : wall || flush ? 159 : 206) + 44 * tile.elevation;
                const surface = continuous
                    ? 156 + 43 * tile.elevation + 24 * cloud + 8 * rough + 6 * fleck - (bronze ? 14 * edge : 0)
                    : level + (cast ? 12 : 44) * bed + slope + crown - 147 * lip * lip + cloud * 5 + rough;
                const pore = max(0, rough + fleck - .28);
                const mortar = (satin || fine ? 104 : 16) + 8 * cloud - 20 * pore;
                // The ceiling girders are painted iron. Only the glass and
                // porcelain below them can reflect the overhead tube.
                const matte = plaster || wood || (track && wall && cast) ||
                    tile.wallSurface === 'granite' || tile.wallSurface === 'curb';
                const roughness = matte ? .78 : bronze ? .69 - .15 * edge + .09 * cloud : .57 - .15 * gloss - .17 * tile.gloss + .09 * patina + .04 * rough;
                relief.data[2*i] = mortar + amount * max(0, surface - mortar);
                relief.data[2*i+1] = 255 * ((.95 + .1 * fleck) * (1 - amount) + roughness * amount);
            }
            glaze = min(0.92, glaze * gloss);
            const body = amount * (light * exposure * (plaster ? 1 : 1 - 0.14 * edge) - glaze);
            const shine = amount * (face + bevel + glaze * 250);
            const grit = dust * (large ? 4 : 7) + fleck * 5;
            const mortar = cloud * 29 + rough * 44 + fleck * 45 + dust * 28;
            const ground = light * (1 - amount);
            const common = shine + ground * mortar + grit;
            pixels[4 * i] = tile.rgb[0] * body + common + ground * red;
            pixels[4 * i + 1] = tile.rgb[1] * body + common + ground * green - patina * 4;
            pixels[4 * i + 2] = tile.rgb[2] * body + common + ground * blue - patina * 14 + amount * glaze * 19;
            pixels[4 * i + 3] = 255;
        }
    }
    for (const [id, first, end] of stencil) {
        const pigment = mosaic.tiles[id].rgb;
        for (let i = first; i < end; i++) {
            if (mosaic.tiles[ids[i]]?.material !== 'wall') continue;
            const x = view.x + (i % width + .5) * scale;
            const y = view.y + (Math.floor(i / width) + .5) * scale;
            const fleck = noise(x, y) + .62 * noise(x * 8, y * 8);
            const fade = clamp(wear * (.45 + fleck + 8 * max(0, fleck - .35)));
            const opacity = (1 - fade) * clamp((d[i] * scale - .05) * 9);
            for (let c = 0; c < 3; c++) pixels[4*i+c] *= 1 - opacity * (1 - pigment[c] / 226);
        }
    }
    if (finish && wallVisible) softenDistance(mosaic, ids, pixels, width, height, pitch);
    return { pixels, width, height, ids };
}
