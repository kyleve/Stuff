import { rectangle } from '../../rendering/geometry.ts';
import type { Projection } from './perspective.ts';
import { disc, type WallContext, type WallSubject } from './geometry.ts';

// Measure the nearest cover from the center of the tablet. The top
// course can rise or drop under the stripe while the floor stays level.
export interface PlatformStone {
    sockets?: { offset: number; spacing: number; face?: 'covered' | 'open' };
    height?: number;
    granite?: string;
    step?: { after: number; direction: 'up' | 'down' };
}

export function stoneTop({ sign, bounds }: WallSubject, pitch: number, courses = 8, clearance = 2) {
    const bottom = Math.max(sign.y + sign.height + courses * pitch, bounds.y + bounds.height + clearance * pitch);
    // Division can put a complete course just past its joint.
    // Round up only when the artwork truly reaches the next row.
    return sign.y + Math.ceil((bottom - sign.y) / pitch - 1e-6) * pitch;
}

// The slabs with the paired slots stand about half a course
// taller than the plain base. Seats and stairs stand on the paving.
export function curbHeight(stone?: PlatformStone) {
    return stone ? stone.height ?? 2.45 : 2;
}

// The wall ends on a stone curb. Tall wallpaper crops can also reveal
// the larger square paving slabs below it.
export function stoneBase(
    context: WallContext, pitch: number, top = stoneTop(context, pitch), stone?: PlatformStone, view?: Projection,
) {
    const { crop, sign, tile } = context;
    const floor = crop.y + crop.height;
    if (top - pitch >= floor) return;
    const paving = top + curbHeight(stone) * pitch;
    if (stone) graniteCurb(context, pitch, top, paving, stone);
    if (top >= floor) return;
    const width = 6 * pitch;
    const first = Math.floor((crop.x - sign.x) / width);
    for (let i = first; sign.x + i * width < crop.x + crop.width; i++) {
        const x = sign.x + i * width;
        if (!stone) tile(rectangle(x, top, width, 2 * pitch), '#897f71', 1);
        if (view) continue;
        for (let y = paving; y < floor; y += width) {
            tile(rectangle(x, y, width, width), '#71665a', .5);
        }
    }
    if (view && floor > paving) pavingSlabs(context, view);
}

export function pavingSlabs({ crop, tile }: WallContext, view: Projection, start = 0, height = 0) {
    const { middle, horizon, pitch, project, distance } = view;
    const bottom = crop.y + crop.height;
    const width = 6 * pitch;
    const paving = project(0, height, 0)[1];
    const left = crop.x - middle, right = left + crop.width;
    for (let row = 1, y = project(0, height, start)[1]; y < bottom; row++) {
        const depth = start + 6 * row;
        // A slab that crosses the eye plane recedes beyond the
        // image. Keep the same finite polygon in every crop so
        // its glaze and joints stay fixed when the margin changes.
        const end = depth >= distance
            ? Math.max(bottom, horizon + 128 * (paving - horizon))
            : project(0, height, depth)[1];
        const far = width * (y - horizon) / (paving - horizon);
        const near = width * (end - horizon) / (paving - horizon);
        // A narrow portrait can put the vanishing point outside
        // the frame. A slab can enter the crop at its near edge even
        // when the whole far edge lies beyond the right or left side.
        const first = Math.floor(Math.min(left / far, left / near));
        const last = Math.ceil(Math.max(right / far, right / near));
        for (let i = first; i < last; i++) {
            const x = middle + i * far, u = middle + i * near;
            tile([[x, y], [x + far, y], [u + near, end], [u, end]], view.paving, .5, 'paving');
        }
        y = end;
    }
}

// At Spring St the bored holes in the stone run up to the
// landing. Continue away from the opening without crossing it.
export function roundSockets({ crop, tile }: WallContext, pitch: number, floor: number, first: number, side: number) {
    for (let x = first; side < 0 ? x > crop.x - pitch : x < crop.x + crop.width + pitch; x += side * 14 * pitch) {
        tile(disc(x, floor - .86 * pitch, .24 * pitch), '#372d26', .94, 'plaster');
        tile(disc(x, floor - .9 * pitch, .14 * pitch), '#0f0c0e', .99, 'plaster');
    }
}

// A wide socket interrupts the granite every few slabs. The two
// bright horizontal slots are visible even across the tracks.
// https://commons.wikimedia.org/wiki/File:Clinton–Washington_Avenues_IND_Crosstown_1297.JPG
function graniteCurb(
    { sign, crop, tile }: WallContext, pitch: number, top: number, floor: number, { sockets, step, granite }: PlatformStone,
) {
    const edge = sign.x + sign.width + (step?.after ?? 0) * pitch;
    const level = (x: number) => !step || x < edge ? top : top + (step.direction === 'up' ? -pitch : pitch);
    const width = 8 * pitch;
    const last = crop.x + crop.width;
    // Put a full vertical seam at the step, even if a wallpaper
    // crop reveals another slab beyond the end of the color stripe.
    for (let i = Math.floor((crop.x - edge) / width); edge + i * width < last; i++) {
        const x = edge + i * width, y = level(x);
        tile(rectangle(x, y, width, floor - y), granite ?? '#978568', .76, 'curb');
        tile(rectangle(x, floor - .12 * pitch, width, .16 * pitch), '#382b20', .82, 'plaster');
    }
    if (!sockets) return;
    const { offset, spacing } = sockets;
    const period = spacing * pitch;
    const center = sign.x + sign.width / 2 + offset * pitch;
    const first = Math.ceil((crop.x - center - pitch) / period);
    for (let i = first; center + i * period < last + pitch; i++) {
        const x = center + i * period;
        const y = Math.max(floor - .79 * pitch, level(x) + .49 * pitch);
        const cut = (w: number, h: number, v = 0) =>
            rectangle(x - w * pitch / 2, y + (v - h / 2) * pitch, w * pitch, h * pitch);
        // The dark hole in the 2007 view has a gray slotted
        // cover by 2022. The middle cover sits at a slight angle.
        if (sockets.face === 'open') {
            tile(disc(x, y, .26 * pitch), '#453b32', .86, 'plaster');
            tile(disc(x, y, .215 * pitch), '#191417', .9, 'plaster');
            continue;
        }
        if (sockets.face === 'covered') {
            const plate = (w: number, h: number, v = 0) => cut(w, h, v)
                .map(([u, z]): [number, number] => [u, z - .31 * pitch - (i ? 0 : .13 * (u - x))]);
            tile(plate(1, .92), '#796e61', .88, 'plaster');
            for (const v of [-.16, .1]) {
                tile(plate(.62, .14, v), '#494039', .91, 'plaster');
                tile(plate(.56, .031, v + .07), '#a89681', .96, 'plaster');
            }
            continue;
        }
        tile(cut(.95, .91), '#514236', .86, 'plaster');
        tile(cut(.86, .84, -.03), '#342b25', .94, 'plaster');
        for (const v of [-.16, .13]) {
            tile(cut(.62, .155, v), '#8f7960', 1, 'plaster');
            tile(cut(.53, .091, v - .036), '#f4e6c6', 1.04, 'plaster');
        }
        tile(disc(x, y, .049 * pitch), '#c5a880', 1.12, 'plaster');
    }
}
