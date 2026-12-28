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
