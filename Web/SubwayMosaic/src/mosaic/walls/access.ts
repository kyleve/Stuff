import { rectangle } from '../../rendering/geometry.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// The small hinged doors face each other across the gap between
// the two covers. The screws pass through a wider sheet of metal.
// https://www.nycsubway.org/perl/show?911
// https://commons.wikimedia.org/wiki/File:Classon_Avenue_-_Queens_Bound_Platform.jpg
export function accessCovers({ crop, tile, overhang }: WallContext, center: number, top: number, spacing: number) {
    for (const side of [-1, 1]) {
        const x = center + side * spacing * pitch / 2;
        if (x + 3.8 * pitch < crop.x || x - 3.8 * pitch > crop.x + crop.width) continue;
        const box = (u: number, v: number, w: number, h: number) =>
            rectangle(x + (-side * u - w / 2) * pitch, top + v * pitch, w * pitch, h * pitch);
        const face = (u: number, v: number, w: number, h: number, color: string, depth: number) =>
            tile(box(u, v, w, h), color, depth, 'plaster');
        const bolt = (u: number, v: number, size: number, color: string) =>
            tile(disc(x - side * u * pitch, top + v * pitch, size * pitch), color, .52, 'plaster');
        overhang(box(0, 0, 7.15, 6.5), '#625951', .2, { kind: 'ledge', reach: .22 * pitch });
        face(0, .06, 7.08, 6.4, '#c6c1be', .3);
        face(0, -.065, 7.34, .15, '#3f3630', .48);
        face(0, -.038, 7.28, .06, '#ddd9cc', .54);
        for (const u of [-2.29, 0, 2.29]) {
            for (const v of [.38, 6.15]) bolt(u, v, .055, '#4e4237');
        }
        for (const u of [-3.26, 3.26]) {
            for (const v of [1.2, 3.25, 5.3]) bolt(u, v, .05, '#4e4237');
        }
        face(1.54, 1.46, 1.57, 3.56, '#797371', .35);
        face(1.56, 1.478, 1.517, 3.50, '#beb9b7', .43);
        for (const hinge of [.67, 2.4]) {
            for (const y of [1.89, 3.85]) {
                face(hinge, y, .31, .83, '#766958', .48);
                face(hinge, y + .03, .21, .75, '#d8d3cb', .56);
                face(hinge, y + .06, .077, .68, '#eee6d4', .62);
            }
        }
        bolt(-1.65, 3.2, .161, '#efdfca');
        bolt(-1.65, 3.17, .14, '#2e2321');
        bolt(1.2, 3.27, .069, '#564637');
    }
}
