import { rectangle } from '../../rendering/geometry.ts';
import { disc, passagePitch as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { landingWalls, type LandingWall } from './landing-catalog.ts';
import { tubeBays } from './tubes.ts';

// The running bond starts just above the first row of squares. The
// short ceramic lamp holders descend from a continuous metal channel.
// https://commons.wikimedia.org/wiki/File:Greenpoint_Av_mezzanine_vc.jpg
// https://www.nycsubway.org/perl/show?917
function greenpoint(context: WallContext) {
    const { crop, sign, white, tile } = context;
    const w = pitch * 1.5;
    const origin = sign.x - pitch;
    const first = Math.floor((crop.x - origin) / w);
    for (let i = first; origin + i * w < crop.x + crop.width; i++) {
        tile(rectangle(origin + i * w, sign.y - 1.78 * pitch, w, pitch * .78), white);
    }
    for (const { x, top, period, gap, radius, separation } of tubeBays(context)) {
        const panel = (u: number, v: number, width: number, height: number, color: string, depth: number) =>
            tile(rectangle(x + u, top + v, width, height), color, depth, 'plaster');
        const strip = (y: number, h: number, color: string, depth: number) =>
            panel(0, y * pitch, period, h * pitch, color, depth);
        for (let row = 0; top - row * pitch > crop.y; row++) strip(-row - 1, 1, '#76644e', -.17);
        strip(-.87, .21, '#554532', -.05);
        strip(-.76, .12, '#997958', .17);
        strip(-.66, .43, '#432f25', .41);
        strip(-.56, .22, '#a9967f', .56);
        strip(-.37, .12, '#e3cdaf', .81);
        strip(-.28, .57, '#483528', .62);
        strip(-.28, .055, '#b99e7c', .67);
        strip(.24, .06, '#8b7052', .79);
        panel(-gap / 2, -.45 * pitch, gap, .62 * pitch, '#ab9077', .88);
        panel(-.18 * gap, -.38 * pitch, .36 * gap, .55 * pitch, '#76644e', .93);
        panel(-.13 * gap, -.37 * pitch, .26 * gap, .51 * pitch, '#b8aa85', 1.04);
        for (const side of [-1, 1]) {
            const a = side * (gap / 2 - .11 * pitch);
            panel(a - .13 * pitch, -.37 * pitch, .26 * pitch, .37 * pitch + separation / 2, '#ecdbc5', 1.19);
            panel(a - .13 * pitch, -.37 * pitch, .26 * pitch, .09 * pitch, '#ae9279', 1.21);
            panel(a - .13 * pitch, -.28 * pitch, .26 * pitch, .04 * pitch, '#f7e7d1', 1.22);
        }
        for (const y of [-separation / 2, separation / 2]) {
            panel(gap / 2, y - radius, period - gap, radius * 2, '#c7bfaf', 1.66);
            for (const side of [-1, 1]) {
                const a = side * (gap / 2 - .11 * pitch);
                tile(disc(x + a, top + y, .135 * pitch), '#d8c1a5', 1.27, 'plaster');
                tile(disc(x + a, top + y, .045 * pitch), '#533a2c', 1.36, 'plaster');
                panel(a + side * .08 * pitch - .034 * pitch, y - radius, .068 * pitch, 2 * radius, '#63503f', 1.5);
            }
        }
    }
}

export function landingWall(id: LandingWall, { sign, bounds }: WallSubject): Wall {
    const { above, below } = landingWalls[id];
    const y = Math.min(bounds.y, sign.y - above * pitch);
    const bottom = Math.max(bounds.y + bounds.height, sign.y + sign.height + below * pitch);
    return {
        grid: 'square', pitch,
        area: { x: bounds.x, y, width: bounds.width, height: bottom - y },
        draw: greenpoint,
    };
}
