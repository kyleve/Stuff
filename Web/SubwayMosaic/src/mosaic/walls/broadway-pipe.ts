import { rectangle } from '../../rendering/geometry.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// On the northbound wall the pipe hides the top green course.
// One strap hangs just left of the name's center.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Broadway_Mosaic.jpg
// https://commons.wikimedia.org/wiki/File:Broadway_-_Crosstown_Queens_Bound_Platform.jpg
export function broadwayPipe({ sign, crop, tile, overhang }: WallContext, top: number) {
    const start = sign.x + sign.width / 2 - .85 * pitch;
    const span = 27;
    const step = span * pitch;
    const first = Math.floor((crop.x - start + 3.8 * pitch) / step);
    for (let n = first; start + n * step < crop.x + crop.width + 3.87 * pitch; n++) {
        const x = start + n * step;
        const cut = (u: number, v: number, w: number, h: number) =>
            rectangle(x + u * pitch, top + v * pitch, w * pitch, h * pitch);
        const metal = (u: number, v: number, w: number, h: number, color: string, depth: number) =>
            tile(cut(u, v, w, h), color, depth, 'plaster');
        overhang(cut(-3.8, .06, span, 1.12), '#160f14', .83, { kind: 'ledge', reach: 1.02 * pitch });
        metal(-3.8, .32, span, .65, '#27212b', 1.12);
        metal(-3.8, .39, span, .28, '#2b2b33', 1.23);
        metal(-3.8, .4, span, .06, '#45414a', 1.28);
        metal(-3.8, .74, span, .33, '#100e15', 1.16);
        metal(-3.87, -.03, 1.01, 1.26, '#171117', 1.34);
        metal(-3.8, .19, .86, .63, '#201c23', 1.49);
        metal(-.043, -3, .085, 3, '#251b15', .56);
        metal(-.17, -.79, .34, 1.98, '#210f10', 1.54);
        metal(-.115, -.76, .23, 1.85, '#321c1d', 1.69);
        for (const row of [-.48, .67]) {
            tile(disc(x, top + row * pitch, .067 * pitch), '#120d10', 1.81, 'plaster');
        }
    }
}
