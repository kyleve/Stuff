import { rectangle, type Point } from '../../rendering/geometry.ts';
import { crosstownInk } from '../ind/crosstown-ink.ts';
import { disc, indSquare as p, paintedWall, type WallContext } from './geometry.ts';

// Two small signal diagrams on the sign over the next inscription.
// Use the graphic arrangement without guessing at the fine print.
// https://commons.wikimedia.org/wiki/File:Jay_Street_Metrotech_Station_002.jpg
export function jayNotice({ tile, overhang, sign }: WallContext) {
    const x = sign.x + 21.16 * p;
    const y = sign.y - 3.81 * p;
    const box = (u: number, v: number, w: number, h: number) => rectangle(x + u * p, y + v * p, w * p, h * p);
    const paint = (u: number, v: number, w: number, h: number, color: string) =>
        tile(box(u, v, w, h), color, .48, paintedWall);
    overhang(box(0, 0, 4.74, 3.75), '#56443a', .21, { kind: 'ledge', reach: .21 * p });
    paint(.052, .048, 4.63, 3.62, '#e3decd');
    paint(.109, .104, 4.52, 1.28, '#e8ae57');
    paint(2.35, 1.4, .036, 2.22, '#998e82');
    Array.from('ATTENTION').forEach((key, i) => {
        for (const shape of crosstownInk(key) ?? []) {
            const mark = shape.map(([a, b]): Point => [x + (.176 + (i + a) * .484) * p, y + (.199 + b * 1.09) * p]);
            tile(mark, '#352116', .54, paintedWall);
        }
    });
    for (const u of [1.23, 3.52]) {
        paint(u - .45, 1.55, .9, .086, '#7e766e');
        paint(u - .18, 1.77, .36, 1.39, '#2b302c');
        paint(u - .98, 3.312, 1.96, .061, '#938579');
        for (const v of [2.23, 2.74]) {
            const lit = u > 2 && v > 2.4;
            tile(disc(x + u * p, y + v * p, .118 * p), lit ? '#e9a856' : '#638575', .57, paintedWall);
        }
    }
}
