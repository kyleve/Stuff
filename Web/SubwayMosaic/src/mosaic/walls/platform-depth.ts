import type { Design } from '../design.ts';
import type { Mosaic } from '../layout.ts';
import { backgroundFor, wallInfo } from './catalog.ts';

export function reflectsTube(design: Design) {
    return wallInfo(design).tubeHeight !== false;
}

// Most walls catch the tube just above the frame. On track walls
// it crosses the color band several courses above the small plate.
export function stripHeight({ design, wallTile }: Mosaic) {
    const { tubeHeight } = wallInfo(design);
    if (tubeHeight === false) return;
    return tubeHeight === undefined ? 1.8 : tubeHeight * wallTile.width;
}

// Project the lower silhouette once per column, including beams that
// sit outside the visible crop. A wide stair soffit cuts off more of
// the ambient light than a shallow pipe against the same wall.
export function overheadShade({ overhangs }: Mosaic, left: number, width: number, pitch: number) {
    if (!overhangs.length) return;
    const margin = Math.ceil(Math.max(...overhangs.map(beam => beam.reach)) * pitch);
    const count = width + 2 * margin;
    const startX = left - margin / pitch;
    const edge = new Float32Array(count).fill(-Infinity);
    const reach = new Float32Array(count);
    for (const { shape, reach: depth } of overhangs) {
        for (let i = 0; i < shape.length; i++) {
            const [x, y] = shape[i], [u, v] = shape[(i + 1) % shape.length];
            if (x === u) continue;
            const start = Math.max(0, Math.ceil((Math.min(x, u) - startX) * pitch - .5));
            const stop = Math.min(count, Math.ceil((Math.max(x, u) - startX) * pitch - .5));
            for (let col = start; col < stop; col++) {
                const t = (startX + (col + .5) / pitch - x) / (u - x);
                const bottom = y + t * (v - y);
                if (bottom > edge[col]) {
                    edge[col] = bottom;
                    reach[col] = depth;
                }
            }
        }
    }
    // A projecting corner also blocks light from the side. Sweep out
    // from the silhouette in both directions so a vertical support
    // doesn't cast a vertical stripe all the way down the wall.
    for (const step of [-1, 1]) {
        for (let i = step > 0 ? 1 : count - 2; i >= 0 && i < count; i += step) {
            const side = i - step;
            if (edge[side] - 1.5 / pitch > edge[i]) {
                edge[i] = edge[side] - 1.5 / pitch;
                reach[i] = reach[side];
            }
        }
    }
    return (x: number, y: number) => {
        const col = x + margin;
        const gap = Math.max(0, y - edge[col]);
        // A short penumbra outside the lip, fading toward the floor.
        if (gap > 3 * reach[col]) return 1;
        const t = gap / reach[col];
        return 1 - .32 * ((1 - t / 3) ** 2 / (1 + .36 * t * t));
    };
}

// Blur one scanline at a time. Restrict each average to an uninterrupted
// run of distant pixels so lettering never bleeds onto the car behind it.
// The picking map, foreground cuts and transparency remain untouched.
export function softenDistance(
    mosaic: Mosaic, ids: Uint32Array, pixels: Uint8ClampedArray, width: number, height: number, pitch: number,
) {
    const { depth } = wallInfo(mosaic.design);
    if (!depth) return;
    const radius = Math.round(pitch * (backgroundFor(mosaic.design) === 'bushwickPier' ? .92 : .38));
    if (!radius) return;
    const far = mosaic.tiles.map(tile => tile.material === 'wall' && tile.elevation < depth);
    const sums = new Uint32Array((Math.max(width, height) + 1) * 3);
    function line(start: number, count: number, step: number) {
        let i = 0;
        while (i < count) {
            if (!far[ids[start + i * step]]) {
                i++;
                continue;
            }
            const first = i;
            while (i < count && far[ids[start + i * step]]) {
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
    for (let y = 0; y < height; y++) line(y * width, width, 1);
    for (let x = 0; x < width; x++) line(x, height, width);
}
