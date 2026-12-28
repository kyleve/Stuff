import { curve, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { markerLine } from '../ind-marker.ts';
import { ribbonLine } from '../ribbon-letters.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// In the October 2009 bay two paper posters share the left frame.
// These are small graphic studies of the visible subjects and colors.
// The column obscures most of the other rack, leaving just its edges.
// https://www.nycsubway.org/perl/show?107681
export function steinwayPosters({ fired }: WallContext, x: number, y: number, side: 'left' | 'right') {
    const sheet = (offset: number) => rectangle(x + (.14 + offset) * pitch, y + .14 * pitch, 7.34 * pitch, 10.68 * pitch);
    if (side === 'left') {
        fired(sheet(0), '#d1cdda', vote(), .53);
        fired(sheet(7.41), '#15141f', dance(), .53);
    } else {
        fired(sheet(0), '#ded9cc', [
            ink('#a5202a', rectangle(0, 4, 100, 7), [[0, 94], [16, 54], [76, 67], [94, 132], [0, 132]]),
            ink('#273550', rectangle(0, 139, 100, 6), [[8, 125], [3, 42], [14, 72], [26, 132]]),
            ink('#d5ad62', rectangle(0, 31, 88, 6), rectangle(5, 116, 49, 2)),
        ], .53);
        fired(sheet(7.41), '#2e2d2b', [
            ink('#cbc7bc', [[0, 0], [48, 0], [64, 3], [52, 25], [56, 76], [52, 117], [56, 142], [0, 145]]),
        ], .53);
    }
}

// This broken horizontal mark runs between the frames. Its darker
// end is at the left board and a broader, paler area fades at the right.
export function posterTrace({ stencil, sign }: WallContext, from: number, to: number) {
    const roll = random(681);
    const top = sign.y + 9.38 * pitch;
    const count = Math.ceil((to - from) / pitch);
    const step = (to - from) / count;
    const upper: Polygon = [], lower: Polygon = [];
    for (let i = 0; i <= count; i++) {
        const fraction = i / count;
        const x = from + i * step;
        const y = top + (.25 * roll() - .18) * pitch;
        const height = .19 + .17 * fraction;
        upper.push([x, y - height * pitch]);
        lower.push([x, y + (height + .12) * pitch]);
        if (i === count) break;
        for (let j = 0; j < 4; j++) {
            const u = x + .89 * roll() * step;
            const v = y + (.65 * roll() - .24) * pitch;
            const r = (.022 + .072 * roll()) * pitch;
            const color = roll() < .16 - .11 * fraction ? '#928f91' : '#d1d0d4';
            stencil(disc(0, 0, r).map(([a, b]) => [u + 1.5 * a, v + .67 * b]), color);
        }
    }
    stencil([...upper, ...lower.reverse()], '#d8d9dc');
}

// Each sheet is one flat print. All layers use the same 100 × 145 grid.
function ink(color: string, ...shapes: Polygon[]) {
    return { color, marks: shapes.map(shape => shape.map(([x, y]): Point => [x / 100, y / 145])) };
}

function headline(text: string, left: number, top: number, width: number, height: number) {
    const line = markerLine(text);
    return line.letters.flatMap(({ face }) => face.map(mark =>
        mark.map(([u, v]): Point => [left + u * width / line.width, top + v * height])));
}

function vote() {
    const roll = random(107681);
    const lines: Polygon[] = [];
    for (let row = 0; row < 5; row++) {
        for (const x of [8, 59]) {
            const y = 23 + row * 15;
            lines.push(rectangle(x, y, 16 + 12 * roll(), 1.32));
            for (let i = 1; i <= 3; i++) lines.push(rectangle(x, y + 2.88 * i, 19 + 15 * roll(), .67));
        }
    }
    return [
        ink('#827875', rectangle(7, 11, 55, 2), rectangle(12, 15, 53, 1), ...lines),
        ink('#e1d63e', ...headline('VOTE', 1, 102, 98, 38).map(shape =>
            shape.map(([x, y]): Point => [x, y - .084 * x - (x > 26 && x < 53 ? 6 : 0)]))),
        ink('#17161d', [
            ...curve(22, 42, 29, 56, 34, 81, 39, 76),
            ...curve(39, 76, 52, 60, 61, 84, 83, 60),
            ...curve(83, 60, 67, 75, 52, 60, 39, 71),
            ...curve(39, 71, 31, 64, 31, 45, 22, 42),
        ], [
            ...curve(24, 45, 37, 68, 47, 41, 59, 54),
            ...curve(59, 54, 50, 43, 40, 61, 24, 42),
        ], [
            ...curve(42, 76, 63, 45, 76, 76, 91, 48),
            ...curve(91, 48, 81, 63, 50, 45, 42, 76),
        ], [[53, 52], [51, 69], [63, 65], [55, 82], [72, 60], [54, 66]],
            rectangle(7, 129, 84, .85), rectangle(61, 93, 28, 1.8)),
    ];
}

function dance() {
    const title = ribbonLine('morphoses');
    const letters = title.letters.flatMap(letter => letter.face.map(shape => shape.map(([u, v]): Point =>
        [6 + 89 * (letter.x + letter.bearing + u) / title.width, 15 + .22 * v])));
    const lamps = (r: number) => [disc(73, 44, r), disc(66, 54, r), disc(81, 54, r)];
    return [
        ink('#424049', rectangle(0, 0, 100, 21), [[0, 91], [57, 61], [94, 128], [0, 128]]),
        ink('#584943', [[1, 92], [48, 64], [71, 128], [3, 128]], ...lamps(12)),
        ink('#887054', [[52, 58], [62, 59], [96, 128], [80, 128]], ...lamps(9)),
        ink('#b19982', ...lamps(7)),
        ink('#d6baad', ...lamps(5)),
        ink('#fff1e3', ...lamps(3)),
        ink('#100d1a', [
            ...curve(34, 83, 33, 106, 24, 110, 29, 125),
            [31, 120], [35, 107], [39, 105],
            ...curve(39, 105, 39, 98, 42, 87, 45, 84),
        ], [
            ...curve(40, 84, 38, 99, 44, 115, 49, 122),
            ...curve(49, 122, 53, 118, 45, 117, 46, 99),
            [48, 85],
        ], rectangle(48, 86, 52, 2)),
        ink('#93826d', [[33, 69], [45, 67], [55, 85], [53, 89], [45, 86], [41, 90], [30, 87]], disc(34, 47, 4.4)),
        ink('#c8bba6', [[8, 65], [17, 59], [25, 58], [32, 52], [37, 51], [47, 56], [53, 52], [60, 44],
            [61, 48], [54, 57], [45, 59], [44, 65], [46, 71], [34, 72], [35, 64], [31, 58], [19, 62], [10, 67]]),
        ink('#786e67', [[31, 57], [38, 55], [45, 62], [40, 60], [42, 66]], [[34, 69], [45, 67], [44, 70], [34, 72]]),
        ink('#254e8d', rectangle(0, 129, 100, 16)),
        ink('#ddd6c3', ...letters, ...headline('OCT 29 - NOV 1', 52, 106, 44, 4.4),
            rectangle(34, 7, 54, 1.5), rectangle(40, 31, 51, .75),
            rectangle(54, 100, 33, .77), rectangle(80, 115, 15, .65),
            disc(8, 136, 2), rectangle(13, 135, 15, 2), rectangle(31, 135, 42, 1), rectangle(31, 139, 35, .76)),
    ];
}

// Only a little of this poster is in the photograph. Use the dark
// upper field, pale circles and ochre footer for an original print.
// https://www.nycsubway.org/perl/show?130080
export function landingPoster() {
    const roll = random(130080);
    const stars = Array.from({ length: 46 }, () => disc(2 + 96 * roll(), 2 + 61 * roll(), .12 + roll() * .43));
    const orbs = (size: number) => [disc(36, 48, 24 * size), disc(65, 76, 13 * size), disc(90, 91, 7 * size)];
    return [
        ink('#464132', rectangle(0, 0, 100, 104)),
        ink('#1a2428', rectangle(0, 0, 100, 94)),
        ink('#354044', [[0, 0], [24, 0], [100, 89], [100, 94], [15, 94]]),
        ink('#615132', [[2, 52], [85, 78], [100, 103], [2, 97]], ...orbs(1.21)),
        ink('#b08745', ...orbs(1.08), rectangle(0, 98, 100, 47)),
        ink('#21242b', ...orbs(.97), rectangle(77, 107, 20, 6)),
        ink('#e3d4aa', ...stars, ...orbs(.85), rectangle(3, 108, 61, 3), rectangle(81, 109, 12, 1.2),
            rectangle(17, 123, 77, .84), rectangle(17, 126, 66, .84), rectangle(17, 129, 72, .84)),
        ink('#584941', disc(30, 45, 17.5), disc(60, 74, 7), disc(87, 90, 1.93)),
    ];
}
