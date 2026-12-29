import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { curve } from '../ind/print-curves.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// Thin rust comes through the yellow paint at the clips. On one
// wall a second, heavier iron pipe sits two courses above.
// https://www.nycsubway.org/perl/show?114078
// https://commons.wikimedia.org/wiki/File:Fulton_St_wall_vc.jpg
const metal = {
    yellow: ['#432907', '#7a4c14', '#b9880f', '#e3ae0e', '#f7cb2b', '#ca8f07', '#694316'],
    bronze: ['#302421', '#49342a', '#66471c', '#896a2c', '#bd9552', '#9c7444', '#413123'],
    silver: ['#362c27', '#5e473b', '#a0846e', '#c6afa0', '#ecd8bd', '#aa9382', '#4a3835'],
    iron: ['#302424', '#473536', '#5e4f4f', '#403333', '#332729', '#342526', '#291e1f'],
};

// Support centers on the two pipes are staggered. Measure the
// height up from the last course and the first clamp from the name.
type Run = readonly [finish: keyof typeof metal, rise: number, clamp: number, interval: number, socket?: number];

// On the yellow pipe a curved neck joins the band to a round
// wall plate. In the oblique 1990 and 2010 photographs you can
// see the wall through the bend. The iron collar sits flush.
// https://commons.wikimedia.org/wiki/File:Fulton_St_wall_vc.jpg
// https://www.nycsubway.org/perl/show?108105
function wallPlate({ tile }: WallContext, x: number, y: number, iron: boolean, offset: number, size: number) {
    const part = (shape: Polygon, color: string, elevation: number) =>
        tile(shape.map(([u, v]) => [x + u * size, y + v * size]), color, elevation, 'plaster');
    const round = (u: number, v: number, r: number, color: string, elevation: number) =>
        part(disc(u, v, r), color, elevation);
    if (iron) {
        part([[-.17, 0], [.17, 0], [.13, .744], [.075, .829], [-.074, .829], [-.129, .747]], '#2f2220', .46);
        part([[-.119, .33], [.142, .33], [.119, .705], [.052, .788], [-.055, .788], [-.108, .723]], '#463733', .55);
    } else {
        round(offset, .519, .364, '#382316', .28);
        round(offset, .533, .327, '#896022', .38);
        round(offset + .013, .496, .16, '#50321b', .45);
        const neck = [
            ...curve([-.069, .175], [-.1, .583], [offset - .052, .49], [offset, .539]),
            ...curve([offset + .052, .419], [offset, .39], [.057, .47], [.063, .169]),
        ];
        part(neck, '#301b11', .54);
        part(neck.map(([u, v]) => [u, .196 + .87 * (v - .177)]), '#654426', .57);
        round(offset, .485, .064, '#563723', .6);
    }
}

export function conduit(
    context: WallContext, bottom: number, [finish, rise, clamp, interval, socket = -.105]: Run, from = -Infinity, to = Infinity,
) {
    const y = bottom - rise * pitch;
    const { sign, crop, overhang, tile } = context;
    if (y > crop.y + crop.height + pitch || y < crop.y - 2 * pitch) return;
    const iron = finish === 'iron' || finish === 'silver';
    const size = finish === 'silver' ? .5 * pitch : pitch;
    const step = interval * pitch;
    const origin = sign.x + clamp * pitch - step / 2;
    const r = (iron ? .329 : .236) * size;
    // Include joints just off screen if they can shade the crop.
    const reach = .152 * pitch;
    const first = Math.floor((crop.x - reach - origin) / step);
    const colors = metal[finish];
    for (let i = first; origin + i * step < crop.x + crop.width + reach; i++) {
        const x = origin + i * step;
        const left = Math.max(x, from), right = Math.min(x + step, to);
        if (right <= left) continue;
        const mount = x + step / 2;
        const supported = mount > left && mount < right;
        if (supported) wallPlate(context, mount, y, iron, socket, size);
        // The pipe hugs the tile. Only a thin, diffuse shadow shows
        // under each edge, even where the iron and yellow runs overlap.
        overhang(rectangle(left, y - r, right - left, 2 * r), colors[0], .63,
            { kind: 'ledge', light: 'diffuse', reach });
        for (let j = 1; j < colors.length; j++) {
            // Stack the lit lanes down the barrel. The lowest face
            // turns away from the lamp and falls back into shadow.
            const top = y + (j / colors.length * 2 - 1) * r;
            tile(rectangle(left, top, right - left, y + r - top), colors[j], .74 + .03 * j, 'plaster');
        }
        if (finish === 'iron') tile(rectangle(left, y - .31 * r, right - left, .071 * r), '#7c6865', .98, 'plaster');
        if (!supported) continue;
        const strap = (radius: number) => [
            [-.74, -1.09], [0, -1.16], [.73, -1.09], [1, -.75], [1, .6], [.86, .97],
            [.52, 1.16], [-.54, 1.16], [-.81, 1], [-1, .65], [-1, -.77],
        ].map(([u, v]): Point => [mount + u * radius * size, y + v * r]);
        tile(strap(.17), iron ? '#2d2122' : '#3b2416', 1.1, 'plaster');
        tile(strap(.124), iron ? '#3d3032' : '#694423', 1.13, 'plaster');
        tile(rectangle(mount - .109 * size, y - .29 * r, .044 * size, r * .82),
            iron ? '#625456' : '#9d763c', 1.18, 'plaster');
    }
}
