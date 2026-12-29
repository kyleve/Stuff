import { noise } from '../../rendering/noise.ts';
import { indSquare } from '../walls/geometry.ts';

// Where a whole course has fallen away, the corners of the
// pressed mortar crumble first. Each surviving pad has a rounded
// shoulder, a darker margin and pits that also break up its relief.
export function cement(x: number, y: number, elevation: number, pitch: number, edge: number, grain: number, sand: number) {
    // Where the mortar was spread thickly one imprint almost runs
    // into the next. Lines from the trowel remain visible across both.
    const pressure = Math.max(0, .81 + 1.62 * noise(.137 * x, .132 * y) + .59 * noise(.68 * x, .37 * y));
    const radius = .49 + .46 * grain + .38 * sand;
    const lip = Math.max(0, 1 - edge / (radius * pitch)) * pressure;
    const chalk = noise(.47 * x + .74 * grain, .53 * y + .51 * sand);
    const pit = Math.max(0, grain + .78 * sand - .26);
    const scrape = noise(.21 * x, 4.4 * y + .29 * x + .42 * chalk);
    const grit = 27 * grain + 38 * sand + 62 * chalk - 88 * pit + 15 * scrape;
    return {
        tint: grit - 27 * lip,
        height: 156 + 43 * elevation + .77 * grit - 38 * lip,
    };
}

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
