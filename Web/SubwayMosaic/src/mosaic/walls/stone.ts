import { rectangle } from '../../rendering/geometry.ts';
import type { WallContext, WallSubject } from './geometry.ts';

export function stoneTop({ sign, bounds }: WallSubject, pitch: number) {
    const bottom = Math.max(sign.y + sign.height + 8 * pitch, bounds.y + bounds.height + 2 * pitch);
    return sign.y + Math.ceil((bottom - sign.y) / pitch) * pitch;
}

// The wall ends on a stone curb. Tall wallpaper crops can also reveal
// the larger square paving slabs below it.
export function stoneBase(context: WallContext, pitch: number) {
    const top = stoneTop(context, pitch);
    const { crop, sign, tile } = context;
    const floor = crop.y + crop.height;
    if (top >= floor) return;
    const width = 6 * pitch;
    const first = Math.floor((crop.x - sign.x) / width);
    for (let i = first; sign.x + i * width < crop.x + crop.width; i++) {
        const x = sign.x + i * width;
        tile(rectangle(x, top, width, 2 * pitch), '#897f71', 1);
        for (let y = top + 2 * pitch; y < floor; y += width) {
            tile(rectangle(x, y, width, width), '#71665a', .5);
        }
    }
}
