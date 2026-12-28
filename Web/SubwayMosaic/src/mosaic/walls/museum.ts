import { rectangle } from '../../rendering/geometry.ts';
import { fossil } from './fossils.ts';
import { indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { kiwi } from './kiwi.ts';
import { stoneBase, stoneTop } from './stone.ts';

type MuseumWall = 'museum' | 'museumBand' | 'museumKiwi';

export function museumWall(id: MuseumWall, subject: WallSubject): Wall {
    const { bounds, sign } = subject;
    if (id === 'museumKiwi') {
        // The bird stands left of the arrow on the granite curb. Keep
        // room for it even if the edited tablet is just one letter wide.
        const bird = sign.x + sign.width / 2 - 9.75 * pitch;
        const x = Math.min(bounds.x, bird) - pitch;
        const y = sign.y - 2 * pitch;
        const top = Math.max(sign.y + sign.height + 9 * pitch, bounds.y + bounds.height + 6.5 * pitch);
        const ground = sign.y + Math.ceil((top - sign.y) / pitch - 1e-6) * pitch;
        const area = { x, y, width: bounds.x + bounds.width + pitch - x, height: ground + 2 * pitch - y };
        return { area, pitch, grid: 'square', draw(context) {
            kiwi(bird, ground, pitch, context.tile);
            curb(context, ground);
        } };
    }

    const cast = id === 'museum';
    const margin = (cast ? 10 : 1) * pitch;
    const y = sign.y - 4 * pitch;
    const bottom = cast ? stoneTop(subject, pitch) + 2 * pitch : bounds.y + bounds.height + pitch;
    const area = { x: bounds.x - margin, y, width: bounds.width + 2 * margin, height: bottom - y };
    return { area, pitch, grid: 'square', draw(context) {
        band(context);
        if (cast) {
            // Flank the entire composition, including long arrow strips.
            fossil('left', area.x + 5 * pitch, sign.y + sign.height - pitch, 8.5 * pitch, context.tile);
            fossil('right', area.x + area.width - 5 * pitch, sign.y + 3.5 * pitch, 8.5 * pitch, context.tile);
        }
        stoneBase(context, pitch);
    } };
}

// The lower platform's blue tiles are offset by half a tile from the hairline borders.
// https://commons.wikimedia.org/wiki/File:81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg
function band({ area, sign, crop, tile }: WallContext) {
    function course(top: number, height: number, color: string, start = sign.x) {
        const first = Math.floor((crop.x - start) / pitch);
        for (let i = first; start + i * pitch < crop.x + crop.width; i++) {
            tile(rectangle(start + i * pitch, top, pitch, height), color);
        }
    }
    const quarter = pitch / 4;
    course(area.y, quarter, '#17171a');
    course(area.y + 3 * quarter, quarter, '#17171a');
    course(area.y + quarter, pitch / 2, '#221f4b', sign.x + pitch / 2);
}

function curb({ crop, sign, tile }: WallContext, ground: number) {
    const center = sign.x + sign.width / 2;
    const width = 5.5 * pitch;
    const right = crop.x + crop.width;
    const bottom = crop.y + crop.height;
    for (let i = Math.floor((crop.x - center) / width); center + i * width < right; i++) {
        const x = center + i * width;
        tile(rectangle(x, ground, width, 2 * pitch), '#6d6760', .75, 'granite');
        for (let y = ground + 2 * pitch; y < bottom; y += width) {
            tile(rectangle(x, y, width, width), '#574a3d', .5);
        }
    }
    const span = 13.5 * pitch;
    for (let i = Math.floor((crop.x - center) / span); center + i * span < right; i++) {
        const x = center + i * span;
        tile(rectangle(x, ground + .6 * pitch, .87 * pitch, .92 * pitch), '#bbb4a7', 1);
        tile(rectangle(x + .08 * pitch, ground + pitch, .71 * pitch, .19 * pitch), '#f5e9ca', 1.3);
        for (const offset of [.72, 1.3]) tile(rectangle(x + .39 * pitch, ground + offset * pitch, .1 * pitch, .1 * pitch), '#46392e');
    }
}
