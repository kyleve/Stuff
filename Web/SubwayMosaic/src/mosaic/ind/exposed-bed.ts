import { noise } from '../../rendering/noise.ts';
import { indSquare } from '../walls/geometry.ts';

// Two shallow gouges and the parallel marks of a trowel cross
// the missing TH and S. Both sides share one continuous bed.
// https://commons.wikimedia.org/wiki/File:46th_Street_Station_Mosaic_Tile_003.jpg
export function exposedBed(dx: number, dy: number, pitch: number, edge: number, grain: number, sand: number) {
    const x = dx / indSquare, y = dy / indSquare;
    const scale = pitch * indSquare;
    const clear = Math.min(1, scale / 40);
    const rake = noise(x * 4.4, y * 26 + .18 * grain);
    const groove = Math.max(0, rake - .235) * clear;
    const pinhole = Math.max(0, sand + .28 * grain - .32) * clear;
    const shadow = Math.max(0, 1 - edge / (.065 * scale));
    let tint = 19 * grain + 15 * sand - 143 * groove - 186 * pinhole - 38 * shadow;
    let height = 85 + 23 * grain + 16 * sand - 61 * groove - 90 * pinhole - 28 * shadow;
    function gouge(cx: number, cy: number, rx: number, ry: number) {
        const u = (x - cx) / rx, v = (y - cy) / ry + .24 * u;
        const rim = 1 - u * u - v * v + 1.48 * grain + .63 * sand + .27 * rake;
        const depth = Math.min(1, Math.max(0, .5 + rim * Math.min(3, ry * scale * .54)));
        const lip = Math.max(0, 1 - 2.8 * Math.abs(rim)) * clear;
        tint += depth * (21 + 26 * v) + lip * (44 * v - 13);
        height -= 38 * depth;
    }
    if (Math.abs(x + .27) < .25 && Math.abs(y + .095) < .23) gouge(-.27, -.095, .16, .096);
    if (Math.abs(x - .23) < .15 && Math.abs(y + .04) < .16) gouge(.23, -.04, .077, .063);
    return { tint, height };
}
