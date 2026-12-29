import { random, rectangle } from '../../rendering/geometry.ts';
import type { Projection } from './perspective.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// The deposits are concentrated along the front of the seat and
// beside a foot plate. Project them before drawing the timber so
// the legs hide the paving, including in an expanded wallpaper.
export function benchFloor({ stencil }: WallContext, { project }: Projection, year: 2007 | 2022) {
    const roll = random(year);
    for (let i = 0; i < 244; i++) {
        const x = i < 120 ? (roll() - .5) * 38 : (year === 2022 ? 7 : -8) + (roll() - .5) * 7;
        const depth = .73 + 6.15 * roll();
        const radius = .024 + .16 * roll() ** 3;
        const stain = disc(x, depth, radius).map(([u, v]) => project(u, 0, v + .064 * roll()));
        stencil(stain, i % 5 ? '#998d7c' : '#504138');
    }
}

// The riser cuts through the second joint in the small name.
// In 2007 the pipe was painted white up to the beam. The 2022
// view shows the dark barrel, two bright straps and a hose fitting.
// https://commons.wikimedia.org/wiki/File:46th_Street_Station_by_David_Shankbone.jpg
// https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_07.jpg
export function servicePipe(
    { sign, tile, overhang, stencil }: WallContext, center: number, ceiling: number, paving: number, finish: 'iron' | 'ivory',
) {
    const dark = finish === 'iron';
    const metal = (x: number, y: number, w: number, h: number, color: string, level: number) =>
        tile(rectangle(center + x * pitch, sign.y + y * pitch, w * pitch, h * pitch), color, level, 'plaster');
    const bolt = (x: number, y: number, r: number, color: string) =>
        tile(disc(center + x * pitch, sign.y + y * pitch, r * pitch), color, 1.73, 'plaster');
    const foot = (paving - sign.y) / pitch;
    if (dark) {
        // A narrow stain runs down several courses behind the straps.
        // Let the ceramic joints and glaze show through the pigment.
        const roll = random(460);
        for (let i = 0; i < 42; i++) {
            const x = center - (.49 + .3 * roll()) * pitch;
            const y = sign.y + (2 + (foot - 3) * roll()) * pitch;
            const w = (.026 + .063 * roll()) * pitch;
            const end = Math.min(paving, y + (.22 + 3.54 * roll()) * pitch);
            stencil([[x - w, y], [x + w, y], [x, end]], i % 3 ? '#b69970' : '#60442d');
        }
    }
    // Extend both ends under the collars. The joint can rise
    // across the width of the pipe near the side of the arch.
    const top = (ceiling - sign.y) / pitch - .18;
    const length = foot + .13 - top;
    overhang(rectangle(center - .26 * pitch, sign.y + top * pitch, .52 * pitch, length * pitch),
        dark ? '#151317' : '#736d60', 1.13, { kind: 'upright', reach: (dark ? .89 : .44) * pitch });
    metal(-.21, top, .34, length, dark ? '#262629' : '#e9e7d6', 1.27);
    metal(-.09, top, .19, length, dark ? '#34343a' : '#fffced', 1.31);
    metal(.11, top, .09, length, dark ? '#242125' : '#c8c4b0', 1.24);
    for (const y of [top + .17, foot + .04]) {
        metal(-.36, y - .14, .72, .21, dark ? '#181616' : '#bab1a0', 1.36);
        metal(-.33, y - .14, .66, .046, dark ? '#413732' : '#e4dbbd', 1.39);
    }
    if (!dark) return;
    for (const y of [5, foot - 3.8]) {
        metal(-1.08, y - .12, 1.9, .26, '#32281e', 1.42);
        metal(-1.06, y - .09, 1.84, .12, '#c8b490', 1.46);
        metal(-.47, y - .19, .94, .36, '#241d17', 1.53);
        metal(-.31, y - .16, .62, .24, '#766b4e', 1.58);
        metal(-.24, y - .15, .19, .23, '#f2ecd7', 1.63);
        metal(.15, y - .16, .08, .23, '#d8d3c0', 1.62);
        for (const x of [-.87, -.56, .55]) bolt(x, y, .079, '#160e0a');
    }

    const tap = foot - 4.72;
    metal(-.32, tap - .39, .64, .78, '#19161a', 1.39);
    metal(-.31, tap - .35, .62, .09, '#39383c', 1.45);
    metal(.21, tap - .23, .35, .42, '#1b1717', 1.38);
    metal(.54, tap - .13, .23, .26, '#302c2b', 1.42);
    metal(.66, tap - .16, .09, .32, '#100f11', 1.44);
    bolt(-.11, tap, .158, '#0b090a');
    bolt(-.11, tap, .1, '#b5aa91');
}
