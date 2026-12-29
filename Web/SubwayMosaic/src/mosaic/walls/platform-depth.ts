import type { LightPool, Overhang, PlatformLight, WallLighting } from './geometry.ts';
import { mosaicLook, type Design } from '../design.ts';
import type { Mosaic, Origin } from '../layout.ts';
import type { PieceMap, PixelGrid } from '../raster.ts';
import { wallInfo, type WallInfo } from './catalog.ts';

export function reflectsTube(design: Design) {
    return wallInfo(design).tubeHeight !== false;
}

// An installation without measured lights still has a cooler reflected
// fill below the tablet. The narrow pair of tubes sits just above the name.
const platform: WallLighting = {
    ambient: .29,
    key: { x: -2.7, y: -3.3, spreadX: 8.2, spreadY: 3.6, color: [.54, .59, .69] },
    fill: { x: .8, y: 6.3, spreadX: 19, spreadY: 4.2, color: [.61, .65, .75] },
};
const tubes: PlatformLight = {
    target: 'platform', tint: [.96, 1, 1.09], nearTubeSeparation: .225,
    main: { course: .28, slope: -.012, power: 2.25, heightScale: 1.15, span: { center: -1.4, radius: 7.4 } },
    second: { course: -.18, slope: -.008, power: 1.44, span: { center: 0, separation: 12, radius: 3.8 } },
};

// A short caption would disappear under a reflection centered on the
// lettering. Put it on the band above, as at the 145 St upper level.
// https://commons.wikimedia.org/wiki/File:145th_Street_Station_001.jpg
const highTubes: PlatformLight = {
    target: 'platform', tint: [.93, 1, 1.09],
    main: { course: -2.9, slope: .012, power: 1.85 },
    second: { course: -1.64, power: .68, span: { center: 1.2, radius: 10 } },
};

// A plate mounted on a post can catch broad light from the platform
// or the sky without a bright line across the glass or metal.
const indirect: WallLighting = {
    ambient: .57,
    key: { x: -5, y: -5.5, spreadX: 7.8, spreadY: 5.3, color: [.64, .69, .76] },
    fill: { x: 4, y: 5, spreadX: 9, spreadY: 5.1, color: [.4, .33, .26] },
};

// An isolated PNG has no wall courses or visible fixtures. Measure
// the soft highlight and reflected fill relative to the tablet itself.
// Leave enough headroom for the joints in Union Square’s ivory frame.
const cutout: WallLighting = {
    ambient: .33,
    key: { x: -.21, y: -.36, spreadX: .34, spreadY: .18, color: [.46, .5, .55] },
    fill: { x: .17, y: .21, spreadX: .58, spreadY: .61, color: [.47, .45, .42] },
};

export function wallLighting(mosaic: Mosaic, view: Origin, wall: WallInfo | null) {
    const look = mosaicLook(mosaic.design, wall);
    // On track walls the strip crosses the band several courses above
    // the caption. Preserve the mount and the slider in both looks.
    const height = wall?.tubeHeight;
    const stripHeight = height === undefined ? 1.8 : height === false ? 0 : height * mosaic.wallTile.width;
    const lights = look === 'realistic' ? stationLights(mosaic, wall) : undefined;
    return {
        look, stripHeight, source: lights?.reflection,
        illumination: lights?.illumination && projectLighting(mosaic, view, lights.illumination, !!wall),
    };
}

function stationLights(mosaic: Mosaic, wall: WallInfo | null): Pick<WallInfo, 'illumination' | 'reflection'> {
    if (!wall) return { illumination: cutout };
    // A measured patch of light need not have a visible reflection.
    if (wall.illumination) return wall;
    if (wall.tubeHeight === false) return { illumination: indirect };
    const short = mosaic.height + 2 * mosaic.inset <= 2 * mosaic.wallTile.height;
    return { illumination: platform, reflection: wall.reflection ?? (short ? highTubes : tubes) };
}

// Anchor the pools to the tablet so each export section sees the same
// light on the same tile. Widen the pools to cover long custom names.
function projectLighting(mosaic: Mosaic, view: Origin, illumination: WallLighting, wallVisible: boolean) {
    const w = wallVisible ? Math.max(mosaic.wallTile.width, mosaic.bounds.width / 20) : mosaic.bounds.width;
    const h = wallVisible ? Math.max(mosaic.wallTile.height, mosaic.bounds.height / 10) : mosaic.bounds.height;
    const project = (light: LightPool) => ({
        x: mosaic.width / 2 - view.x + light.x * w,
        y: mosaic.height / 2 - view.y + light.y * h,
        spreadX: light.spreadX * w, spreadY: light.spreadY * h, color: light.color,
    });
    return {
        ambient: illumination.ambient, key: project(illumination.key), fill: project(illumination.fill),
        bounce: illumination.bounce && project(illumination.bounce),
        shade: illumination.shade && {
            y: mosaic.height / 2 - view.y + illumination.shade.y * h,
            radius: illumination.shade.radius * h, transmission: illumination.shade.transmission,
        },
    };
}

// A tilted plate can move farther across the wall than the length
// of its shadow. Find its outer edge where this scanline crosses it.
// Extend the endpoints just far enough for the soft falloff at each end.
function uprightEdge(shape: Overhang['shape'], row: number, direction: number) {
    let side = -Infinity;
    for (let i = 0; i < shape.length; i++) {
        const [x, y] = shape[i], [u, v] = shape[(i + 1) % shape.length];
        if (y === v || row < Math.min(y, v) || row > Math.max(y, v)) continue;
        const at = x + (u - x) * ((row - y) / (v - y));
        side = Math.max(side, at * direction);
    }
    return side;
}

type ShadowView = Pick<PixelGrid, 'x' | 'y' | 'columns' | 'pitch'>;

export function overheadShade({ overhangs }: Pick<Mosaic, 'overhangs'>, view: ShadowView) {
    const { x: left, pitch } = view;
    if (!overhangs.length) return;
    // A seat and its back cast shadows at different heights in
    // the same column. Preserve both edges, even in a narrow crop.
    const edges = overhangs.flatMap(({ shape, shadow }) => {
        if (shadow.kind !== 'ledge' && shadow.kind !== 'upright') return [];
        // Rotate the coordinates for an upright. Its left edge
        // projects across the wall just as a shelf casts down it.
        const upright = shadow.kind === 'upright';
        const direction = upright && shadow.side === 'right' ? 1 : -1;
        const across = shape.map(([x, y]) => upright ? y : x);
        const low = Math.min(...across), high = Math.max(...across);
        const bottom = Math.max(...shape.map(([x, y]) => upright ? direction * x : y));
        return [{
            center: (low + high) / 2, half: (high - low) / 2, reach: shadow.reach,
            bottom, upright, direction, shape, low, high, floor: upright ? undefined : shadow.floor, diffuse: !upright && shadow.light === 'diffuse',
        }];
    });
    const shade = projectedShade(overhangs.filter(o => o.shadow.kind === 'soffit' || o.shadow.kind === 'rail'), view);
    if (!edges.length) return shade;
    const uprights = edges.filter(edge => edge.upright);
    let lastRow: number;
    return (col: number, y: number) => {
        if (uprights.length && lastRow !== y) {
            for (const edge of uprights) {
                const row = Math.max(edge.low, Math.min(y, edge.high));
                edge.bottom = uprightEdge(edge.shape, row, edge.direction);
            }
            lastRow = y;
        }
        let light = shade?.(col, y) ?? 1;
        const x = left + (col + .5) / pitch;
        for (const { center, half, reach, bottom, upright, direction, floor, diffuse } of edges) {
            // Beneath a deep seat the wall stays in shadow down
            // to the paving. The penumbra falls across the floor.
            const down = upright ? direction * x : y;
            const distance = Math.max(0, down - (floor ?? bottom));
            if (down < bottom || distance > reach) continue;
            const side = Math.abs((upright ? y : x) - center) - half;
            // A long fluorescent tube softens the shadow at both
            // ends of the seat. Across its width the source is
            // much narrower, leaving a crisp line on the floor.
            const spread = floor === undefined ? .24 * reach + .27 * distance : 2.8 * reach;
            const u = Math.max(0, Math.min(1, .6 - side / spread));
            const v = distance / reach;
            // With light arriving from across the tracks, the darkest
            // part is at the foot of the wall. The floor brightens
            // well before the front edge of the bench.
            const falloff = diffuse ? (1 - v) ** 4 :
                floor === undefined ? (1 - v * v) ** 2 : Math.min(1, (1 - v) * 19);
            const opacity = upright ? .34 : diffuse ? .59 : .67;
            light *= 1 - opacity * (u * u * (3 - 2 * u)) * falloff;
        }
        return light;
    };
}

// Project the lower silhouette once per column, including beams that
// sit outside the visible crop. A wide stair soffit cuts off more of
// the ambient light than a shallow pipe against the same wall.
function projectedShade(overhangs: Overhang[], { x: left, y: top, columns: width, pitch }: ShadowView) {
    if (!overhangs.length) return;
    // The silhouette rises toward the sides. A beam well outside a column
    // can still shade its top row, especially in a tall view. Trace the
    // slope back from that row through the entire falloff below the beam.
    const slope = 1.5, falloff = 3;
    let railSpan = 0, reachBelow = 0, bottom = top;
    for (const { shadow, shape } of overhangs) {
        if (shadow.kind === 'rail') railSpan = Math.max(railSpan, 1.5 * shadow.drop);
        else {
            reachBelow = Math.max(reachBelow, falloff * shadow.reach);
            for (const [, y] of shape) bottom = Math.max(bottom, y);
        }
    }
    const margin = Math.ceil(Math.max(railSpan, (bottom - top + reachBelow) / slope) * pitch);
    const count = width + 2 * margin;
    const startX = left - margin / pitch;
    const silhouette = () => ({
        edge: new Float32Array(count).fill(-Infinity),
        depth: new Float32Array(count),
    });
    const ceiling = silhouette();
    // A handrail needs a separate silhouette. Its low edge must
    // never extend the shadow of the ceiling down to waist height.
    let rail: ReturnType<typeof silhouette> | undefined;
    let penumbra: Float32Array | undefined;
    for (const { shape, shadow } of overhangs) {
        const profile = shadow.kind === 'rail' ? rail ??= silhouette() : ceiling;
        const depth = shadow.kind === 'rail' ? shadow.drop : shadow.reach;
        const blur = shadow.kind === 'rail' ? shadow.penumbra : undefined;
        if (blur) penumbra ??= new Float32Array(count);
        for (let i = 0; i < shape.length; i++) {
            const [x, y] = shape[i], [u, v] = shape[(i + 1) % shape.length];
            if (x === u) continue;
            const start = Math.max(0, Math.ceil((Math.min(x, u) - startX) * pitch - .5));
            const stop = Math.min(count, Math.ceil((Math.max(x, u) - startX) * pitch - .5));
            for (let col = start; col < stop; col++) {
                const t = (startX + (col + .5) / pitch - x) / (u - x);
                const bottom = y + t * (v - y);
                if (bottom > profile.edge[col]) {
                    profile.edge[col] = bottom;
                    profile.depth[col] = depth;
                    if (penumbra && profile === rail) penumbra[col] = blur ?? 0;
                }
            }
        }
    }
    const { edge, depth: reach } = ceiling;
    const opacity = rail && new Float32Array(count).fill(1);
    // A projecting corner also blocks light from the side. Sweep out
    // from the silhouette in both directions so a vertical support
    // doesn't cast a vertical stripe all the way down the wall.
    for (const step of [-1, 1]) {
        let distance = Infinity;
        for (let i = step > 0 ? 1 : count - 2; i >= 0 && i < count; i += step) {
            // The bar curves back toward its socket. Light reaches
            // around the end, softening the shadow on the last tile.
            if (rail && opacity) {
                const drop = rail.depth[i];
                distance = drop ? distance + 1 / pitch : 0;
                if (drop) opacity[i] = Math.min(opacity[i], distance / (1.5 * drop));
            }
            const side = i - step;
            if (edge[side] - slope / pitch > edge[i]) {
                edge[i] = edge[side] - slope / pitch;
                reach[i] = reach[side];
            }
        }
    }
    return (x: number, y: number) => {
        const col = x + margin;
        // A suspended channel and the vault behind it can both
        // shade the same tile. Keep the ceiling through the penumbra.
        let transmission = 1;
        if (rail?.depth[col] && opacity) {
            const d = rail.depth[col];
            const distance = Math.abs(y - rail.edge[col] - d);
            // At the landing the reflected source is broader than
            // the shaft. Light reaches it from both sides, even in
            // the middle of the shadow.
            const softness = Math.max(.5 / pitch, penumbra?.[col] || d * .09);
            const t = Math.max(0, Math.min(1, .5 + (.41 * d - distance) / (2 * softness)));
            const opposite = penumbra?.[col] ? Math.max(0, .5 - (.41 * d + distance) / (2 * softness)) : 0;
            if (t) transmission -= .36 * (t * t * (3 - 2 * t) - opposite * opposite * (3 - 2 * opposite)) * opacity[col];
        }
        const gap = Math.max(0, y - edge[col]);
        // A short penumbra outside the lip, fading toward the floor.
        if (gap > falloff * reach[col]) return transmission;
        const t = gap / reach[col];
        return transmission * (1 - .32 * ((1 - t / falloff) ** 2 / (1 + .36 * t * t)));
    };
}

export function blurRadius({ blur }: WallInfo, pitch: number) {
    return Math.round(pitch * (blur?.radius ?? 0));
}

// Blur one scanline at a time. Restrict each average to an uninterrupted
// run of distant pixels so lettering never bleeds onto the car behind it.
// The picking map, foreground cuts and transparency remain untouched.
export function softenDistance(
    mosaic: Mosaic, field: PieceMap, pixels: Uint8ClampedArray, width: number, height: number, pitch: number,
) {
    const wall = wallInfo(mosaic.design);
    const radius = blurRadius(wall, pitch);
    if (!wall.blur || !radius) return;
    const { below } = wall.blur;
    const far = mosaic.tiles.map(tile => tile.material === 'wall' && tile.elevation < below);
    const sums = new Uint32Array((Math.max(width, height) + 1) * 3);
    // The camera colors are tightly packed. IDs still have the padding
    // that the distance field needs on both sides of each row.
    function line(start: number, count: number, step: number, startID: number, idStep: number) {
        let i = 0;
        while (i < count) {
            if (!far[field.ids[startID + i * idStep]]) {
                i++;
                continue;
            }
            const first = i;
            while (i < count && far[field.ids[startID + i * idStep]]) {
                const at = (i - first) * 3, pixel = (start + i * step) * 4;
                sums[at + 3] = sums[at] + pixels[pixel];
                sums[at + 4] = sums[at + 1] + pixels[pixel + 1];
                sums[at + 5] = sums[at + 2] + pixels[pixel + 2];
                i++;
            }
            for (let j = first; j < i; j++) {
                const begin = Math.max(first, j - radius), end = Math.min(i, j + radius + 1);
                const left = (begin - first) * 3, right = (end - first) * 3;
                const pixel = (start + j * step) * 4;
                for (let c = 0; c < 3; c++) pixels[pixel + c] = (sums[right + c] - sums[left + c]) / (end - begin);
            }
        }
    }
    for (let y = 0; y < height; y++) line(y * width, width, 1, field.first + y * field.stride, 1);
    for (let x = 0; x < width; x++) line(x, height, width, field.first + x, field.stride);
}
