import { rectangle } from '../../rendering/geometry.ts';
import { firedNumber } from './eighth-marker.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// In this section of the old wall the silver conduit crosses the first
// red course. The clamps alternate above and below the pipe.
// https://www.nycsubway.org/perl/show?693
export function pennConduit({ sign, crop, tile }: WallContext, bandTop: number) {
    const y = bandTop + .38 * pitch;
    const step = 12 * pitch;
    const first = Math.floor((crop.x - sign.x) / step);
    for (let n = first; sign.x + n * step < crop.x + crop.width; n++) {
        const x = sign.x + n * step;
        const metal = (u: number, v: number, w: number, h: number, color: string, depth: number) =>
            tile(rectangle(x + u * pitch, y + v * pitch, w * pitch, h * pitch), color, depth, 'plaster');

        metal(0, -1.18, 12, .16, '#332e32', .65);
        metal(0, -1.13, 12, .05, '#887970', .82);
        metal(0, -1.01, 12, .05, '#675452', .5);
        metal(0, -.045, 12, .16, '#191924', .6);
        metal(0, -.065, 12, .115, '#65727c', .8);
        metal(0, -.048, 12, .046, '#e6f7fb', 1.1);
        metal(4.5, -.09, .26, .17, '#3d3d47', 1.2);
        metal(4.5, -.066, .26, .055, '#a6aab1', 1.3);

        for (let i = 0; i < 4; i++) {
            const u = 3 * i;
            const v = i % 2 ? .18 : -.18;
            metal(u - .055, Math.min(0, v) - .068, .11, .316, '#414348', 1.45);
            metal(u - .044, -.05, .088, .06, '#9ba6b7', 1.6);
            tile(disc(x + u * pitch, y + v * pitch, .048 * pitch), '#bcc2bd', 1.72, 'plaster');
        }
    }
}

export function pennNumbers(context: WallContext, badge: string, badgeRow: number) {
    const { sign } = context;
    const text = context.badge || badge;
    const distance = (10 + (text.length % 2) / 2) * pitch;
    const y = sign.y + badgeRow * pitch;
    firedNumber(context, text, sign.x - distance, y, 'indPennNumber');
    firedNumber(context, text, sign.x + sign.width + distance, y, 'indPennNumber');
}
