import { rectangle } from '../../rendering/geometry.ts';
import { indFrame } from '../ind/frames.ts';
import { colorsFor, type Design } from '../design.ts';
import { ribbonPitch as pitch } from '../ribbon.ts';
import type { Wall, WallContext, WallSubject } from './geometry.ts';

export function fifthAvenue(design: Design, { bounds }: WallSubject): Wall {
    const area = { x: bounds.x - 2 * pitch, y: bounds.y - 1.5 * pitch,
        width: bounds.width + 4 * pitch, height: bounds.height + 3 * pitch };
    const stripe = indFrame(design.tablet)?.form === 'ribbon' ? colorsFor(design).field : '#972f2b';
    return { area, pitch, grid: 'square', draw: context => band(context, stripe, design.background === 'fifthUpper') };
}

// The letters are individual, unequal pieces. Thin red courses above
// and below them pick up the regular grid of the surrounding squares.
function band({ crop, sign, tile }: WallContext, stripe: string, upper: boolean) {
    const left = Math.floor((crop.x - sign.x) / pitch);
    const right = Math.ceil((crop.x + crop.width - sign.x) / pitch);
    const top = sign.y - pitch / 4;
    const bottom = sign.y + sign.height;
    for (let i = left; i < right; i++) {
        const x = sign.x + i * pitch;
        tile(rectangle(x, top, pitch, pitch / 4), '#872625');
        tile(rectangle(x, bottom, pitch, pitch / 4), '#872625');
        if (i < 0 || x + pitch > sign.x + sign.width + .01) {
            for (let y = sign.y; y < bottom - .01; y += pitch) {
                tile(rectangle(x, y, pitch, Math.min(pitch, bottom - y)), stripe);
            }
        }
    }
    if (!upper) return;
    // Horizontal slats end immediately above the high red panels.
    const step = .54 * pitch;
    for (let i = Math.floor(left / 9) * 9; i < right; i += 9) {
        const x = sign.x + i * pitch;
        for (let y = top; y > crop.y; y -= step) {
            tile(rectangle(x, y - step, 9 * pitch, step), '#dad6ce', .55);
            tile(rectangle(x, y - .055 * pitch, 9 * pitch, .055 * pitch), '#221f20');
        }
    }
}
