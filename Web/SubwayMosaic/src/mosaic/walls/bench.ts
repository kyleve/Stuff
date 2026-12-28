import { rectangle } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import type { View } from '../layout.ts';
import type { WallContext } from './geometry.ts';

// The MTA's six-seat bench is 127 by 20 by 31 inches. In the
// view across the tracks the ends span about 30 wall squares.
// https://wnyc.org/story/286491-buy-your-own-authentic-wooden-subway-benches
// https://www.nycsubway.org/perl/show?97213
export function benchFrame(center: number, curb: number, pitch: number): View {
    return { x: center - 15 * pitch, y: curb - 4.5 * pitch, width: 30 * pitch, height: 7.25 * pitch };
}

export function woodenBench({ tile, overhang }: WallContext, frame: View) {
    const p = frame.width / 30;
    function cut(x: number, y: number, w: number, h: number) {
        return rectangle(frame.x + x * p, frame.y + y * p, w * p, h * p);
    }
    function board(x: number, y: number, w: number, h: number, dye: string, height: number) {
        tile(cut(x, y, w, h), dye, height, w < h ? 'uprightWood' : 'wood');
    }
    for (const x of [5.16, 24.06]) {
        overhang(cut(x - .05, 7.16, .88, .11), '#140e0a', 1.26, { kind: 'ledge', reach: .23 * p });
        board(x, 4.1, .78, 3.15, '#453427', 1.48);
        board(x, 4.1, .14, 3.15, '#241912', 1.52);
    }
    // The front plank stands proud of the stone. Its shadow
    // crosses the joints in the curb, continuing onto the floor.
    overhang(cut(.87, 4.06, 28.26, .32), '#211710', 1.34, { kind: 'ledge', reach: 3.43 * p });
    overhang(cut(1.05, 2.21, 27.9, .16), '#25170b', 1, { kind: 'ledge', reach: 1.1 * p });
    board(1.05, 0, 27.9, 2.34, '#946235', 1.16);
    board(1.05, 0, 27.9, .085, '#c19867', 1.19);
    board(1.05, 2.18, 27.9, .16, '#452813', 1.04);
    board(.8, 3.1, 28.4, .59, '#835329', 1.46);
    board(.8, 3.1, 28.4, .16, '#48301b', 1.43);
    board(.8, 3.62, 28.4, .72, '#674123', 1.87);
    board(.8, 3.62, 28.4, .1, '#af8652', 1.92);
    for (let i = 1; i < 6; i++) {
        const x = 1.05 + i * 4.65;
        board(x - .22, 2.08, .44, 1.45, '#3f2717', 1.72);
        board(x - .22, 3.19, .44, .34, '#2b190f', 1.83);
        board(x - .22, 2.08, .08, 1.1, '#855733', 1.76);
    }
    for (const x of [.56, 28.83]) {
        board(x, 1.31, .61, 2.47, '#351d0d', 1.24);
    }
    for (const x of [0, 29.16]) {
        board(x, 1.31, .84, 3.03, '#402816', 1.94);
        board(x, 1.31, .84, .13, '#795029', 1.98);
        board(x, 1.42, .13, 2.9, '#2b1a0c', 1.97);
    }
}

// Bend the grain around darker knots and let wear expose
// pale streaks of wood under the varnish.
export function grain(along: number, across: number, wear: number) {
    const knot = noise(along * .18, across * .87);
    const v = across + .68 * knot + .21 * noise(.078 * along, .56 * across);
    const rings = noise(.088 * along, 1.68 * v);
    const lines = noise(.48 * along, 6.3 * v);
    const scuff = Math.max(0, lines + rings + .1 * knot - .26);
    return 48 * rings + 26 * lines + 18 * knot - 315 * Math.max(0, knot - .32) + 196 * wear * scuff;
}
