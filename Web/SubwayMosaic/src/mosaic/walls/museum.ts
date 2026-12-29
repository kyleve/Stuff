import { rectangle } from '../../rendering/geometry.ts';
import { fossil } from './fossils.ts';
import { indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { salamanders } from './salamanders.ts';
import { quail } from './quail.ts';
import { kiwi } from './kiwi.ts';
import { pavingSlabs, stoneTop } from './stone.ts';
import { platformView } from './perspective.ts';
import { vault } from './vault.ts';
import { museumCasts } from './museum-casts.ts';
import { coelophysis } from './coelophysis.ts';
import { lizardWall } from './lizard.ts';
import { museumWalls, type MuseumWall } from './museum-catalog.ts';

export function museumWall(id: MuseumWall, subject: WallSubject): Wall {
    switch (id) {
        case 'museumCast': return coelophysis(subject);
        case 'museumLizard': return lizardWall(subject);
        case 'museumSalamanders': return salamanderWall(subject);
        case 'museumQuail': return quailWall(subject);
        case 'museumKiwi': return kiwiWall(subject);
        case 'museum': return fossilWall(subject);
        case 'museumBand': return lowerPlatform(subject);
        default: return id satisfies never;
    }
}

function salamanderWall({ bounds, sign }: WallSubject): Wall {
    // The pale head normally reaches below the marker. Shift it out
    // to the left if a second line or an extra arrow occupies that space.
    const left = bounds.x - (bounds.height > 2 * pitch ? 2.2 : 0) * pitch;
    const x = left - 7 * pitch, y = sign.y - 3.5 * pitch;
    const right = bounds.x + bounds.width;
    const bottom = Math.max(bounds.y + bounds.height + pitch, sign.y + 10.5 * pitch);
    const area = { x, y, width: right + 11 * pitch - x, height: bottom - y };
    return { area, pitch, grid: 'square', draw(context) {
        band(context, 'upper');
        salamanders(left, right, sign.y, pitch, context.tile);
    } };
}

function quailWall({ bounds, sign }: WallSubject): Wall {
    const x = Math.min(sign.x - 4.7 * pitch, bounds.x - pitch);
    const right = Math.max(sign.x + 5 * pitch, bounds.x + bounds.width) + pitch;
    const y = sign.y - 6.75 * pitch;
    const area = { x, y, width: right - x, height: bounds.y + bounds.height + pitch - y };
    return { area, pitch, grid: 'square', draw(context) {
        band(context, 'perch');
        quail(sign.x, sign.y, pitch, context.tile);
    } };
}

function kiwiWall({ bounds, sign }: WallSubject): Wall {
    // The bird stands left of the arrow on the granite curb. Keep
    // room for it even if the edited tablet is just one letter wide.
    const bird = sign.x + sign.width / 2 - 9.75 * pitch;
    const x = Math.min(bounds.x, bird) - pitch;
    const y = sign.y - 2 * pitch;
    const top = Math.max(sign.y + sign.height + 9 * pitch, bounds.y + bounds.height + 6.5 * pitch);
    const ground = sign.y + Math.ceil((top - sign.y) / pitch - 1e-6) * pitch;
    const area = { x, y, width: bounds.x + bounds.width + pitch - x, height: ground + 2 * pitch - y };
    return { area, pitch, grid: 'square', draw(context) {
        vault(context, museumWalls.museumKiwi.vault);
        kiwi(bird, ground, pitch, context.tile);
        curb(context, ground);
    } };
}

function fossilWall(subject: WallSubject): Wall {
    const { bounds, sign } = subject;
    const y = sign.y - 4 * pitch;
    // Leave room for the tail when both the arrow and the monarch are removed.
    const bottom = Math.max(bounds.y + bounds.height + pitch, sign.y + sign.height + 4 * pitch);
    const area = { x: bounds.x - 10 * pitch, y, width: bounds.width + 20 * pitch, height: bottom - y };
    return { area, pitch, grid: 'square', draw(context) {
        band(context, 'lower');
        // Flank the entire composition, including long arrow strips.
        fossil('left', area.x + 5 * pitch, sign.y + sign.height - pitch, 8.5 * pitch, context);
        fossil('right', area.x + area.width - 5 * pitch, sign.y + 3.5 * pitch, 8.5 * pitch, context);
        curb(context, stoneTop(subject, pitch));
    } };
}

function lowerPlatform(subject: WallSubject): Wall {
    const { bounds, sign } = subject;
    const x = bounds.x - pitch, y = sign.y - 4 * pitch;
    const area = { x, y, width: bounds.width + 2 * pitch, height: bounds.y + bounds.height + pitch - y };
    // The curb runs nineteen courses below the top of the tablet.
    // Leave room for both legs even with only one row of letters.
    const ground = Math.max(sign.y + 19 * pitch, stoneTop(subject, pitch, 0, 10));
    const floor = ground + 2 * pitch;
    const view = platformView(subject, floor, pitch, { distance: 24, paving: '#8a7761', eyeHeight: 10.5 });
    const top = sign.y - 9.25 * pitch;
    const platform = { x: x - 20 * pitch, y: top, width: area.width + 40 * pitch, height: floor + 2 * pitch - top };
    return { area, platform, pitch, grid: 'square', horizon: view.horizon, draw(context) {
        vault(context, museumWalls.museumBand.vault, view.horizon);
        band(context, 'lower');
        curb(context, ground, view);
        museumCasts(context);
    } };
}

// The lower platform's blue tiles are offset by half a tile from the hairline borders.
// https://commons.wikimedia.org/wiki/File:81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg
function band({ area, sign, crop, tile }: WallContext, style: 'lower' | 'upper' | 'perch') {
    const perch = style === 'perch';
    function course(top: number, height: number, color: string, start = sign.x) {
        const first = Math.floor((crop.x - start) / pitch);
        for (let i = perch ? Math.max(0, first) : first; start + i * pitch < crop.x + crop.width; i++) {
            tile(rectangle(start + i * pitch, top, pitch, height), color);
        }
    }
    const q = pitch / 4;
    if (style !== 'lower') {
        // The upper platform has a deeper blue stripe. Its two
        // hairline courses start half a tile in from the end.
        course(sign.y - 2.5 * pitch, q, '#16151a', sign.x + 2 * q);
        course(sign.y - 1.25 * pitch, q, '#16151a', sign.x + 2 * q);
        course(sign.y - 2.25 * pitch, pitch, '#161839');
    } else {
        course(area.y, q, '#17171a');
        course(area.y + 3 * q, q, '#17171a');
        course(area.y + q, pitch / 2, '#221f4b', sign.x + 2 * q);
    }
}

function curb(context: WallContext, ground: number, view?: ReturnType<typeof platformView>) {
    const { crop, sign, tile } = context;
    if (crop.y + crop.height <= ground) return;
    const center = sign.x + sign.width / 2;
    const width = 5.5 * pitch;
    const right = crop.x + crop.width;
    const bottom = crop.y + crop.height;
    for (let i = Math.floor((crop.x - center) / width); center + i * width < right; i++) {
        const x = center + i * width;
        tile(rectangle(x, ground, width, 2 * pitch), '#6d6760', .75, 'granite');
        if (view) continue;
        for (let y = ground + 2 * pitch; y < bottom; y += width) {
            tile(rectangle(x, y, width, width), '#574a3d', .5);
        }
    }
    if (view) pavingSlabs(context, view);
    const span = 13.5 * pitch;
    for (let i = Math.floor((crop.x - center) / span); center + i * span < right; i++) {
        const x = center + i * span;
        tile(rectangle(x, ground + .6 * pitch, .87 * pitch, .92 * pitch), '#bbb4a7', 1);
        tile(rectangle(x + .08 * pitch, ground + pitch, .71 * pitch, .19 * pitch), '#f5e9ca', 1.3);
        for (const offset of [.72, 1.3]) tile(rectangle(x + .39 * pitch, ground + offset * pitch, .1 * pitch, .1 * pitch), '#46392e');
    }
}
