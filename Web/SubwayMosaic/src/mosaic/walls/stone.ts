import { rectangle } from '../../rendering/geometry.ts';
import { disc, type WallContext, type WallSubject } from './geometry.ts';

// Measure the nearest cover from the center of the tablet. The top
// course can rise or drop under the stripe while the floor stays level.
export interface PlatformStone {
    offset: number;
    spacing: number;
    step?: { after: number; direction: 'up' | 'down' };
}

export function stoneTop({ sign, bounds }: WallSubject, pitch: number, courses = 8, clearance = 2) {
    const bottom = Math.max(sign.y + sign.height + courses * pitch, bounds.y + bounds.height + clearance * pitch);
    return sign.y + Math.ceil((bottom - sign.y) / pitch) * pitch;
}

// The slabs with the paired slots stand about half a course
// taller than the plain base. Seats and stairs stand on the paving.
export function platformFloor(curb: number, pitch: number, stone?: PlatformStone) {
    return curb + (stone ? 2.45 : 2) * pitch;
}

// The wall ends on a stone curb. Tall wallpaper crops can also reveal
// the larger square paving slabs below it.
export function stoneBase(context: WallContext, pitch: number, top = stoneTop(context, pitch), stone?: PlatformStone) {
    const { crop, sign, tile } = context;
    const floor = crop.y + crop.height;
    if (top - pitch >= floor) return;
    const paving = platformFloor(top, pitch, stone);
    if (stone) graniteCurb(context, pitch, top, paving, stone);
    if (top >= floor) return;
    const width = 6 * pitch;
    const first = Math.floor((crop.x - sign.x) / width);
    for (let i = first; sign.x + i * width < crop.x + crop.width; i++) {
        const x = sign.x + i * width;
        if (!stone) tile(rectangle(x, top, width, 2 * pitch), '#897f71', 1);
        for (let y = paving; y < floor; y += width) {
            tile(rectangle(x, y, width, width), '#71665a', .5);
        }
    }
}

// A wide socket interrupts the granite every few slabs. The two
// bright horizontal slots are visible even across the tracks.
// https://commons.wikimedia.org/wiki/File:Clinton–Washington_Avenues_IND_Crosstown_1297.JPG
function graniteCurb(
    { sign, crop, tile }: WallContext, pitch: number, top: number, floor: number, { offset, spacing, step }: PlatformStone,
) {
    const edge = sign.x + sign.width + (step?.after ?? 0) * pitch;
    const level = (x: number) => !step || x < edge ? top : top + (step.direction === 'up' ? -pitch : pitch);
    const width = 8 * pitch;
    const last = crop.x + crop.width;
    // Put a full vertical seam at the step, even if a wallpaper
    // crop reveals another slab beyond the end of the color stripe.
    for (let i = Math.floor((crop.x - edge) / width); edge + i * width < last; i++) {
        const x = edge + i * width, y = level(x);
        tile(rectangle(x, y, width, floor - y), '#978568', .76, 'curb');
        tile(rectangle(x, floor - .12 * pitch, width, .16 * pitch), '#382b20', .82, 'plaster');
    }
    const period = spacing * pitch;
    const center = sign.x + sign.width / 2 + offset * pitch;
    const first = Math.ceil((crop.x - center - pitch) / period);
    for (let i = first; center + i * period < last + pitch; i++) {
        const x = center + i * period;
        const y = Math.max(floor - .79 * pitch, level(x) + .49 * pitch);
        const cut = (w: number, h: number, v = 0) =>
            rectangle(x - w * pitch / 2, y + (v - h / 2) * pitch, w * pitch, h * pitch);
        tile(cut(.95, .91), '#514236', .86, 'plaster');
        tile(cut(.86, .84, -.03), '#342b25', .94, 'plaster');
        for (const v of [-.16, .13]) {
            tile(cut(.62, .155, v), '#8f7960', 1, 'plaster');
            tile(cut(.53, .091, v - .036), '#f4e6c6', 1.04, 'plaster');
        }
        tile(disc(x, y, .049 * pitch), '#c5a880', 1.12, 'plaster');
    }
}
