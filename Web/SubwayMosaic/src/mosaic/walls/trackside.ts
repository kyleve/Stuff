import { rectangle } from '../../rendering/geometry.ts';
import { indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { firedNumber } from './eighth-marker.ts';
import { stoneTop } from './stone.ts';

// Beyond the rails at 175 Street, the wall turns into the openings and
// white tile continues down the back. At Inwood the openings are dark.
// https://commons.wikimedia.org/wiki/File:IND_175th_Street_Platform.jpg
export function trackOpening(context: WallContext, tiled: boolean) {
    const { crop, sign, white, tile } = context;
    const center = sign.x + sign.width / 2;
    const start = sign.x + Math.floor((sign.width / pitch - 8) / 2 + (tiled ? 5 : 0)) * pitch;
    const top = sign.y + sign.height + (tiled ? 4 : 1) * pitch;
    const bottom = stoneTop(context, pitch);
    const period = (tiled ? 24 : 28) * pitch;
    // The same number appears twice between openings. Repeat the
    // edited caption on the wall wherever it fits in a single course.
    if (sign.height === pitch && /^\d+$/.test(context.text) && sign.width + pitch < period / 2) {
        const count = Math.ceil(crop.width / period);
        for (let i = -count; i <= count; i++) {
            if (i) firedNumber(context, context.text, center + i * period / 2, sign.y);
        }
    }
    const first = Math.floor((crop.x - start) / period);
    for (let i = first; start + i * period < crop.x + crop.width; i++) {
        const x = start + i * period;
        if (!tiled) tile(rectangle(x, top, 8 * pitch, bottom - top), '#111116', -1);
        for (let y = top; y < bottom - .01; y += pitch) {
            if (tiled) {
                for (let c = 0; c < 8; c++) tile(rectangle(x + c * pitch, y, pitch, pitch), white, -1);
            }
            for (const offset of [0, 7.55]) {
                tile(rectangle(x + offset * pitch, y, .45 * pitch, pitch), tiled ? '#aaa193' : '#575149', -.45);
            }
        }
        tile(rectangle(x, top, 8 * pitch, .21 * pitch), '#39352e', -.6);
    }
}

export function trackside(id: 'inwood' | 'bridge175', { bounds, sign }: WallSubject): Wall {
    const tiled = id === 'bridge175';
    const y = bounds.y - (tiled ? 3 : 1.5) * pitch;
    return {
        grid: 'square', pitch,
        area: {
            x: bounds.x - 3 * pitch, y, width: bounds.width + 6 * pitch,
            height: bounds.y + bounds.height - y + (tiled ? 6 : 1.5) * pitch,
        },
        draw(context) {
            if (tiled) trackOpening(context, true);
            const top = stoneTop(context, pitch);
            const { crop, tile } = context;
            const first = Math.floor((crop.x - sign.x) / pitch);
            for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
                for (let y = top; y < crop.y + crop.height; y += pitch) {
                    tile(rectangle(sign.x + i * pitch, y, pitch, pitch), '#252324');
                }
            }
        },
    };
}
