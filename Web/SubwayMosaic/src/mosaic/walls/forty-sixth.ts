import { curve, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { indSquare as pitch, disc, type WallContext } from './geometry.ts';
import type { IndWall } from './ind-catalog.ts';
import { conduit } from './track-pipe.ts';

function positions({ sign }: WallContext) {
    const middle = sign.x + sign.width / 2;
    return (u: number, v: number): Point => [middle + u * pitch, sign.y + v * pitch];
}

function pen(context: WallContext, x: number, y: number, path: Polygon, color: string) {
    const point = positions(context);
    for (let i = 1; i < path.length; i++) {
        const [a, b] = path[i - 1], [c, d] = path[i];
        const r = .011 / Math.hypot(c - a, d - b);
        const u = (b - d) * r, v = (c - a) * r;
        context.stencil([
            point(x + a + u, y + b + v), point(x + c + u, y + d + v),
            point(x + c - u, y + d - v), point(x + a - u, y + b - v),
        ], color);
    }
}

// The two 48th Street arrows have different tiles above the band.
// The left one has a pipe at the fifth joint. On the right an older
// fitting has left a dark stain over the T.
// https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg
// https://www.nycsubway.org/perl/show?130052
export const fortySixth: Partial<Record<IndWall, (context: WallContext) => void>> = {
    fortySixExit(context) {
        const { sign, stencil } = context;
        const point = positions(context);
        const roll = random(4617);
        conduit(context, sign.y, ['silver', 4.79, 9.32, 13.86]);
        // Scrapes and traces of pale grout on the wall below the rim.
        const foot = sign.height / pitch;
        for (const [u, v] of [[-5.42, .24], [-.2, .78], [.97, .56], [7.16, .24], [8.22, .26]]) {
            stencil(disc(...point(u, foot + v), .034 * pitch), '#6a5d57');
        }
        for (let i = 0; i < 23; i++) {
            const x = -.86 + roll() * .09;
            stencil(rectangle(...point(x, -1.16 + roll() * 1.12), (.004 + roll() * .018) * pitch, .141 * pitch), '#bbb1a4');
        }
    },
    fortySixPaired(context) {
        const { stencil } = context;
        const point = positions(context);
        const roll = random(4617);
        for (let i = 0; i < 61; i++) {
            const x = 3.62 + (roll() - .5) * 2.24;
            const y = -5.54 + .3 * roll() - (x - 3.62) ** 2 * .15;
            stencil(disc(...point(x, y), (.044 + .16 * roll()) * pitch), '#d6d3cc');
        }
    },
    fortySixName(context) {
        const { sign, stencil } = context;
        const point = positions(context);
        const roll = random(4617);
        // https://commons.wikimedia.org/wiki/File:46th_Street_Station_Mosaic_Tile_001.jpg
        conduit(context, sign.y, ['iron', 6.48, 4.78, 14]);
        for (let i = 0; i < 34; i++) {
            const x = -2.37 + (roll() - .5) * (i < 25 ? 1.38 : 4.83);
            const y = -4.86 + (roll() - .5) * 1.53;
            stencil(disc(...point(x, y), (.012 + .042 * roll()) * pitch), i % 3 ? '#544d4c' : '#8f867e');
        }
        // A broken ring of white marks and a spray of chips on the band.
        for (let i = 0; i < 27; i++) {
            const a = i * .16, r = .16 + roll() * .04;
            const x = i < 18 ? 2.76 - r * Math.sin(a) : 4.34 + .47 * roll();
            const y = i < 18 ? -1.83 - r * Math.cos(a) : -1.91 + .28 * roll();
            stencil(disc(...point(x, y), (.006 + roll() * .017) * pitch), '#dad3c4', { deposit: .6 });
        }
    },
    fortySixHigh(context) {
        const { sign, stencil } = context;
        const point = positions(context);
        // A tiny penciled arrow and question mark survive above the 4.
        // https://commons.wikimedia.org/wiki/File:46th_Street_Station_Mosaic_Tile_003.jpg
        const x = -sign.width / (2 * pitch) + 2.46;
        const color = '#827a77';
        stencil(rectangle(...point(x, -.64), .021 * pitch, .237 * pitch), color);
        pen(context, x, -.65, [[-.11, .12], [0, 0], [.09, .076]], color);
        pen(context, x + .18, -.63, curve(0, .04, .07, -.056, .11, .01, .015, .094), color);
        stencil(disc(...point(x + .195, -.44), .016 * pitch), color);
    },
    fortySixRight(context) {
        const { sign, stencil } = context;
        const point = positions(context);
        const roll = random(4617);
        // A faint green line loops down the tile beside the complete arrow.
        // https://commons.wikimedia.org/wiki/File:46th_Street_Station_Mosaic_Tile.jpg
        const x = 5.46, y = sign.height / pitch;
        for (let i = 0; i < 7; i++) {
            const r = .13 + .21 * roll();
            pen(context, x + .06 * roll(), y + .84 + .16 * i, curve(-r, 0, .16, -.19, r * 1.7, -.02, -.07, .09), '#c4d7ad');
        }
        pen(context, x, y, [[.16, .25], [-.03, .8], [.12, .58], [.07, .89], [.21, .75]], '#cfd9b1');
        stencil(disc(...point(x - .81, y + .49), .043 * pitch), '#a6c17b');
        pen(context, x, y, [[-.49, 2.37], [-.33, 2.41], [-.1, 2.49], [.06, 2.44]], '#b1a79b');
    },
};
