import { rectangle } from '../../rendering/geometry.ts';
import { disc, paintedWall, type WallContext } from './geometry.ts';

// Include a whole socket on either edge. The crop picks which bays
// to draw and never moves a joint or changes the length of a tube.
export function* tubeBays({ sign, crop, fixture }: WallContext) {
    if (fixture?.kind !== 'tubes') return;
    const { height, period, gap, radius, center, separation = 0 } = fixture;
    const top = sign.y - height;
    const first = Math.floor((crop.x - center - gap / 2) / period);
    for (let i = first; center + i * period - gap / 2 < crop.x + crop.width; i++) {
        yield { x: center + i * period, top, period, gap, radius, separation };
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
