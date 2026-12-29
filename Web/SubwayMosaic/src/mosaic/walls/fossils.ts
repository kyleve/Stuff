import type { Point, Polygon } from '../../rendering/geometry.ts';
import { castRim, eroded } from './bronze.ts';
import type { WallContext, WallTile } from './geometry.ts';

// Original reliefs inspired by the bronze fossil casts on the lower platform.
// https://commons.wikimedia.org/wiki/File:81_Street_wall_vc.jpg
const recess = '#282622';
const bronze = '#54483c';
const patina = '#566057';
const edge = '#928064';

function trilobite(tile: WallTile, rim: (shape: Polygon) => void) {
    // The shield ends in two swept-back spines, free of the rib cage.
    const shield: Polygon = [[0, -15.6], [4, -15], [7.5, -13.5], [9.8, -10.6], [10.7, -7], [10.9, .2],
        [8, -4.9], [7.6, 3], [6.5, 7.9], [4.1, 12.8], [1.4, 15.2], [-1.8, 15.1],
        [-4.3, 12.7], [-6.7, 7.8], [-7.7, 3.2], [-8.1, -4.9], [-11, .6], [-10.5, -7.6],
        [-9.5, -10.7], [-7.6, -13.5], [-4, -15]];
    rim(shield);
    tile(shield, recess, .45);
    for (const side of [-1, 1]) {
        const half: WallTile = (shape, color, height) =>
            tile(shape.map(([x, y]) => [x * side, y]), color, height);
        half([[0, -15.2], [3.6, -14.8], [7.4, -13.2], [9.3, -10.4], [10.1, -7.4],
            [10.5, -1.4], [8.6, -5.7], [5.5, -6.7], [0, -6.2]], bronze, 1);
        half([[0, -15.1], [4, -14.6], [7.2, -13.2], [9.4, -10], [10, -6.2],
            [8.4, -9.9], [6.6, -11.8], [3.2, -13.7], [0, -14.1]], edge, 1.45);
        half([[3.6, -12.2], [5.2, -11.6], [6.4, -9.8], [6, -8.3], [3, -6.8]],
            recess, 1.5);
        half([[4, -11.8], [5.5, -10.5], [5.7, -9], [4.3, -8]], patina, 1.95);
        half([[4.3, -11.3], [5.4, -10.1], [5.1, -8.9]], edge, 2);
        half([[6.3, -8], [6.9, -10.1], [8.8, -7.1], [9.9, -3.8], [8.4, -6.6]],
            '#756452', 1.25);
    }
    tile([[-2.5, -6.2], [-3.6, -10.9], [-3, -13], [-1.3, -14], [1.5, -14],
        [3.2, -12.6], [3.5, -10], [2.4, -6.2]], '#796852', 1.7);
    tile([[-2.5, -8], [-3, -11.8], [-1.7, -13.4], [.8, -13.6], [-1, -12.2]], edge, 2);
    for (const y of [-9.8, -8.2, -6.8]) {
        tile([[-2.6, y - .5], [-1, y - .1], [2.5, y - .4], [1.1, y + .16], [-1.8, y + .2]], bronze, 1.45);
    }
    tile([[-2.9, 12.9], [0, 12], [2.8, 12.8], [1.1, 14.4], [-1, 14.6]], patina, 1.25);

    // As the body tapers the side lobes fan back toward the tail.
    for (let i = 0; i < 13; i++) {
        const t = i / 13;
        const y = -6 + 19 * t;
        const width = 7.7 - 4.6 * t ** 2;
        const spine = 2.5 - 1.3 * t;
        for (const side of [-1, 1]) {
            const point = (u: number, v: number): Point => [
                side * (spine + (width - spine) * u),
                y + 1.35 * v + (1.8 + t) * u ** 2,
            ];
            tile([point(0, 0), point(.55, 0), point(.9, .14), point(1, .93),
                point(.45, 1), point(0, .83)], side < 0 ? '#73634f' : bronze, 1.18);
            tile([point(.06, .1), point(.53, .08), point(.92, .5), point(.48, .53)],
                i % 4 === 1 ? patina : edge, 1.6);
        }
        tile([[-spine, y + .12], [-spine * .63, y - .22], [spine * .64, y - .2], [spine, y + .23],
            [spine * .85, y + 1.15], [-spine * .7, y + 1.1]], bronze, 1.7);
        tile([[-spine, y + .34], [-spine * .55, y - .12], [spine * .7, y], [0, y + .56]],
            edge, 2);
    }
}

function ammonite(tile: WallTile, rim: (shape: Polygon) => void) {
    // Each complete turn meets the previous one. Bow the ribs forward
    // between the inner suture and the scalloped outer edge of the shell.
    const turn = 2 * Math.PI;
    const inner = Math.exp(-.13 * turn);
    const point = (rib: number, across: number): Point => {
        const angle = rib * turn / 26;
        const radius = 18 * Math.exp(.13 * angle) * (inner + (1 - inner) * across);
        const theta = angle + .88 + .16 * Math.sin(Math.PI * across);
        return [-2.6 + radius * Math.cos(theta), radius * Math.sin(theta)];
    };
    rim(Array.from({ length: 53 }, (_, i) => point(i / 2 - 26, 1)));
    // The innermost whorl is too small for individual ridges.
    const core = Array.from({ length: 37 }, (_, i) => point(i - 81, 1));
    tile(core.slice(-26), recess, .45);
    tile([...core, ...Array.from({ length: 37 }, (_, i) => point(-45 - i, .6))], bronze, 1);
    for (let i = -45; i < 0; i++) {
        const p = (u: number, v: number) => point(i + u, v);
        const peak = 1.035 + .02 * Math.sin(2.1 * i);
        tile([p(0, 0), p(.5, 0), p(1, 0), p(1, .5), p(1, 1), p(.51, peak), p(0, 1), p(0, .5)],
            recess, .55);
        tile([p(.26, .03), p(.78, .12), p(.92, .4), p(.92, .69), p(.79, .97), p(.46, peak),
            p(.13, .91), p(.06, .65), p(.06, .4)], i % 5 === 0 ? patina : bronze, 1.12);
        tile([p(.29, .12), p(.57, .31), p(.52, .67), p(.41, .94), p(.2, .78), p(.18, .38)],
            i % 4 === 0 ? '#756849' : edge, 1.8);
    }
}

export function fossil(kind: 'left' | 'right', cx: number, cy: number, size: number, context: WallContext) {
    const angle = kind === 'left' ? .48 : 0;
    const c = Math.cos(angle) * size / 32;
    const s = Math.sin(angle) * size / 32;
    const creature = kind === 'left' ? trilobite : ammonite;
    const cast = (shape: Polygon) => eroded(shape, .072).map(([x, y]): Point =>
        [cx + c * x - s * y, cy + s * x + c * y]);
    creature((shape, color, height) => context.tile(cast(shape), color, height, 'bronze'),
        shape => castRim(context, cast(shape)));
}
