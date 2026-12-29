import { curve, rectangle, type Point } from '../../rendering/geometry.ts';
import { disc, indSquare as p, paintedWall, type WallContext } from './geometry.ts';
import { warningStripes } from './markings.ts';
import { barrel, tubeSection } from './passage-pipes.ts';
import type { TrackFitting } from './trackside.ts';

// The red pipes bend at different heights in front of the piers.
// Keep the color lanes continuous around the elbows, turning from
// vertical red risers to the brown runs skimming the warning plates.
// https://commons.wikimedia.org/wiki/File:Jay_Street_MetroTech_td_12_-_IND.jpg
function riser({ tile, overhang }: WallContext, x: number, top: number, y: number, front: boolean) {
    const high = (top - y) / p;
    const radius = front ? 1.29 : .85;
    const z = front ? 1.14 : .67;
    const run = front ? 89 : 86;
    const cast = front
        ? ['#321815', '#51241c', '#723025', '#772d1e', '#95412c', '#a3573e', '#933927', '#833122', '#482021']
        : ['#311516', '#492422', '#774334', '#8b523e', '#794235', '#653224', '#401e1b'];
    const box = (u: number, v: number, w: number, h: number) => rectangle(x + u * p, y + v * p, w * p, h * p);
    const turn = 2.21;
    overhang(box(-radius, high, 2 * radius, -high - turn), '#281515', z, { kind: 'upright', reach: 1.62 * p });
    barrel(radius, z, cast,
        (a, b, color, level) => tile(box(a, high, b - a, -high - turn), color, level, paintedWall));
    for (const v of [high + 2.14, -4.21, -2.36]) {
        tile(box(-radius - .12, v, 2 * radius + .23, .38), '#432522', z + .34, paintedWall);
        tile(box(-radius, v + .04, 2 * radius, .21), '#784534', z + .37, paintedWall);
        tile(disc(x + (radius - .18) * p, y + (v + .18) * p, .112 * p), '#271513', z + .41, 'bronze');
    }

    const path = [...curve(0, -turn, 0, -1.02, .74, 0, 2.6, 0), [run, 0] satisfies Point];
    const section = tubeSection(path, x, y, 'free', p);
    const r = radius * .65;
    overhang(section(-r, r), '#1e1416', z, { kind: 'ledge', reach: 1.46 * p });
    barrel(r, z, ['#342325', '#64443b', '#885f4e', '#755343', '#613c32', '#4a241e', '#281413'],
        (a, b, color, level) => tile(section(a, b), color, level, paintedWall));
    for (const u of [4.29, 9.17, 21.51, 31.24, 45.29, 54.17, 70.38, run - .78]) {
        tile(box(u, -r - .09, .54, 2 * r + .18), '#40231f', z + .28, 'bronze');
        tile(box(u + .08, -r, .34, r), '#764739', z + .32, 'bronze');
    }
}

// Smaller covered ducts fill the far end of the exposed bay. From
// the opposite platform only the upper bends catch direct light.
function ducts({ tile, overhang }: WallContext, x: number, y: number) {
    for (let i = 0; i < 6; i++) {
        const u = 1.76 * i;
        const section = tubeSection([[u, 18.5], ...curve(u, 4.23, u, 1.42, u + .76, .21, u + 3.85, 0)], x, y, 'free', p);
        overhang(section(-.68, .68), '#20191c', .32, { kind: 'upright', side: 'right', reach: .82 * p });
        barrel(.674, .4, ['#151315', '#312d2c', '#554f4b', '#494340', '#241f21'],
            (a, b, color, level) => tile(section(a, b), color, level, paintedWall));
    }
    for (const v of [4.5, 6.35, 12.14, 15.68]) {
        tile(rectangle(x - 1.2 * p, y + v * p, 11.12 * p, .33 * p), '#292021', .82, 'steel');
    }
}

export function jayPipes(origin: number, bottom: number): TrackFitting {
    const left = origin + 8.76 * p, right = origin + 133 * p;
    return {
        blocks: (x, width) => x < right && x + width > left,
        draw(context, floor) {
            const { sign, fired, tile, overhang } = context;
            const top = sign.y - 12.14 * p;
            const height = floor - top;
            const at = (column: number) => origin + column * p;
            tile(rectangle(left, top - 1.26 * p, right - left, 1.29 * p), '#181318', .41, paintedWall);
            tile(rectangle(left, top, right - left, height), '#1a1317', -.85, 'plaster');
            for (let i = 0; i < 9; i++) {
                const column = 16.41 + 13.03 * i;
                const x = at(column);
                const face = (u: number, width: number) => rectangle(x + u * p, top, width * p, height);
                overhang(face(0, 2.85), '#433635', -.29, { kind: 'upright', side: 'right', reach: 3.54 * p });
                tile(face(0, 2.85), '#544945', -.32, 'plaster');
                if (i === 2) {
                    tile(face(2.85, 9.21), '#7d6b54', -.91, 'cement');
                } else {
                    for (const [u, width, paint] of [[2.85, 3.95, '#453938'], [6.8, 1.59, '#403437'],
                        [8.39, 1.38, '#372b2f'], [9.77, .85, '#261c20']] as const) {
                        tile(face(u, width), paint, -.67, paintedWall);
                    }
                }
                if (!i) {
                    const box = rectangle(x + 2.85 * p, top, 7.24 * p, sign.y + 3.35 * p - top);
                    overhang(box, '#584f4a', -.12, { kind: 'ledge', reach: 2.08 * p });
                }
                if (i < 3) {
                    const width = 2.85 * p;
                    fired(rectangle(x, bottom, width, 3 * p), '#e8dac3', [
                        { color: '#c43224', marks: warningStripes(width, 2.26, .23) },
                    ], .04);
                }
            }
            const strip = at(54);
            tile(rectangle(strip, bottom, right - strip, floor - bottom), '#4b3c35', .06, 'plaster');
            fired(rectangle(strip, bottom, right - strip, 3 * p), '#eaddc2', [
                { color: '#c43a29', marks: warningStripes(right - strip, 2.63, .17) },
            ], .1);
            ducts(context, at(75), top);
            riser(context, at(12.58), top, bottom - 3.57 * p, false);
            riser(context, at(10.37), top, bottom - 1.66 * p, true);
        },
    };
}
