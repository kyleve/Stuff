import { rectangle } from '../../rendering/geometry.ts';
import { firedNumber } from './eighth-marker.ts';
import { tubeBays } from './tubes.ts';
import { disc, paintedWall, indSquare as pitch, type WallContext } from './geometry.ts';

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

// The fitting joins directly above the tablet. Each dark socket covers
// the ends of two tubes and the concrete soffit continues above the rail.
// https://commons.wikimedia.org/wiki/File:34_Street_IND_wall_vc.jpg
export function tubeRail(context: WallContext, pitch: number, conduit: boolean) {
    const { crop, tile } = context;
    for (const { x, top, period, gap, radius } of tubeBays(context)) {
        const panel = (u: number, v: number, w: number, h: number, color: string, depth: number) =>
            tile(rectangle(x + u, top + v, w, h), color, depth, 'plaster');
        for (let y = top; y > crop.y; y -= period) {
            tile(rectangle(x, y - period, period, period), '#141216', -.4, paintedWall);
        }
        if (conduit) {
            // At Clinton–Washington two exposed conduits run back
            // into the dark space between the lamps and the vaults.
            for (const y of [-3.14, -2.18]) {
                panel(0, y * pitch, period, .17 * pitch, '#544e48', .21);
                panel(0, y * pitch, period, .079 * pitch, '#dad1bc', .29);
                panel(-.14 * pitch, (y - .04) * pitch, .28 * pitch, .22 * pitch, '#6f635a', .37);
            }
            panel(-.21 * pitch, -3.94 * pitch, .42 * pitch, 3.03 * pitch, '#25221e', .45);
            panel(-.18 * pitch, -3.9 * pitch, .072 * pitch, 2.99 * pitch, '#463e37', .49);
        }
        panel(0, -pitch, period, .31 * pitch, '#302929', -.2);
        panel(0, -.69 * pitch, period, .31 * pitch, '#201c1e', .1);
        panel(0, -.43 * pitch, period, 1.04 * pitch, '#696057', .7);
        panel(0, -.32 * pitch, period, .67 * pitch, '#b9af9f', 1);
        panel(0, .36 * pitch, period, .19 * pitch, '#dfd5c6', 1.3);
        panel(.36 * period, .34 * pitch, .28 * period, .034 * pitch, '#807464', 1.36);
        panel(.21 * period, .6 * pitch, .82 * pitch, .16 * pitch, '#7c6d60', .75);
        panel(gap / 2, -radius, period - gap, 2 * radius, '#cac5ba', 1.7);
        panel(-gap / 2, -1.06 * radius, gap, 2.26 * radius, '#211d1b', 1.4);
        panel(-.122 * pitch, -.94 * radius, .244 * pitch, 2.47 * radius, '#c3b8a6', 1.5);
        panel(-.112 * pitch, -.51 * radius, .224 * pitch, .51 * radius, '#342e2e', 1.64);
        for (const side of [-1, 1]) {
            panel(side * gap * .415 - .066 * pitch, -.018 * pitch, .132 * pitch, .036 * pitch, '#ac997b', 1.7);
        }
        tile(disc(x, top + .46 * radius, .038 * pitch), '#655b50', 1.86, 'plaster');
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
