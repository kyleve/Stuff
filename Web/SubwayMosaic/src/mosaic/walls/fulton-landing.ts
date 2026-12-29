import { curve, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { fittedMarker } from '../ind-marker.ts';
import { cutSquares } from '../ind/grid.ts';
import { disc, passagePitch as p, type WallContext, type WallSubject } from './geometry.ts';
import { cranberryPipes, hotelPipes, tubeSection } from './passage-pipes.ts';
import { cranberrySign, exhibition, summerPosters } from './passage-posters.ts';

// A light tubular barrier stands in front of the posters in the
// wider shot of the west passage. Both feet sit on the paving.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-08-23)_08.jpg
function barrier({ tile, crop }: WallContext, x: number, y: number) {
    if (crop.y + crop.height < y - .3 * p) return;
    const tube = (path: Polygon, r: number, z: number) => {
        const strip = tubeSection(path, x, y, 'free');
        const coats = ['#534843', '#94898a', '#fff9eb', '#aea291', '#746c68'];
        for (const [i, dye] of coats.entries()) {
            const start = r * (i * .4 - 1);
            tile(strip(start, start + r * .4), dye, z + .1 * Math.sin(i * .68), 'steel');
        }
    };
    for (const u of [0, 19.31]) {
        for (const [dx, dy] of [[1.23, 10.04], [-1.08, 10.57]]) {
            const toe = x + (u + dx) * p, bottom = y + dy * p;
            tile(disc(0, 0, .31).map(([a, b]) => [toe + a * p, bottom + .32 * b * p]), '#342c26', .69, 'plaster');
        }
        tube([[u, 7.34], [u + 1.28, 9.96]], .188, .86);
        tube([[u, 7.23], [u - 1.11, 10.54]], .211, 1.16);
        if (u === 0) {
            tube([[-.32, 7.58], [.66, 10.02]], .144, .86);
            tube([[-.24, 7.64], [-1.69, 10.54]], .173, 1.16);
        }
    }
    for (let i = 1; i <= 15; i++) {
        const u = 19.31 * i / 16;
        tube([[u, 0], [u, 7]], .109, 1.19);
    }
    tube([[0, 8.24], ...curve(0, 1.04, 0, .47, .47, 0, 1.04, 0),
        ...curve(18.27, 0, 18.84, 0, 19.31, .47, 19.31, 1.04), [19.31, 8.24]], .212, 1.42);
    tube([[0, 7.82], ...curve(0, 7.74, 0, 7.15, .3, 6.96, 1.04, 6.96),
        ...curve(18.27, 6.96, 19.01, 6.96, 19.31, 7.15, 19.31, 7.74), [19.31, 7.82]], .183, 1.52);
    for (const u of [0, 19.31]) {
        const end = u < 1 ? -.55 : 19.98;
        for (const v of [1.11, 7.08]) tube([[u, v], [end, v], [end, v + .69]], .078, 1.68);
    }
}

function flake(roll: () => number, x: number, y: number, w: number, h: number) {
    return Array.from({ length: 22 }, (_, i): Point => {
        const a = i * Math.PI / 11;
        const r = .22 + .42 * roll();
        return [x + r * w * Math.cos(a), y + r * h * Math.sin(a)];
    });
}

// The word shapes are pale tile left behind in an older painted
// panel. Break up the edges on the individual glazed squares.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2023-04-17)_06_-_Lower_Mezzanine.jpg
function hotelDirections({ fired, white, tile, stencil }: WallContext, x: number, y: number) {
    const roll = random(419);
    const chips: Polygon[][] = Array.from({ length: 22 }, () => []);
    function chip(shape: Polygon) {
        cutSquares(shape, mark => {
            const u = Math.floor(mark.reduce((sum, a) => sum + a[0], 0) / mark.length);
            const v = Math.floor(mark.reduce((sum, a) => sum + a[1], 0) / mark.length);
            if (u >= 0 && u < 11 && v >= 0 && v < 2) chips[v * 11 + u].push(mark.map(([i, j]) => [i - u, j - v]));
        });
    }
    for (const [name, start, span, top, h] of [
        ['TO', .36, 1.11, .23, .61], ['HOTEL', 1.92, 2.94, .06, .9],
        ['ST', 5.31, 1.27, .11, .82], ['GEORGE', 7.12, 3.56, .14, .78],
    ] as const) {
        for (const shape of fittedMarker(name, start, top, span, h)) chip(shape);
    }
    // Only the first few strokes of the lower line survive.
    for (let i = 0; i < 41; i++) {
        const u = 1.91 + 8.97 * roll();
        const size = .18 + .063 * (u - 2);
        chip(flake(roll, u, 1.45 + .3 * (roll() - .5), .56 + .23 * roll(), size));
    }
    for (let i = 0; i < 79; i++) {
        const u = .29 + 10.29 * roll(), v = .24 + .58 * roll();
        if (u < 1.55 || u > 1.83 && u < 4.85 || u > 5.28 && u < 6.58 || u > 7.17) {
            chip(flake(roll, u, v, .19 * roll(), .08 + .23 * roll()));
        }
    }
    for (const [i, marks] of chips.entries()) {
        const u = i % 11, v = Math.floor(i / 11);
        const color = i < 11 ? '#b69a72' : u < 3 ? '#b08f59' : '#c2a583';
        const scuffs = Array.from({ length: 6 }, () => {
            const r = .015 + roll() * .118;
            return flake(roll, .081 + roll() * .832, .18 + .64 * roll(), r, r * 1.57);
        });
        fired(rectangle(x + u * p, y + v * p, p, p), color,
            [{ color: white, marks }, { color, marks: scuffs }], .019);
    }
    // A ragged channel below the paint ends at two replacement tiles.
    const line = Array.from({ length: 56 }, (_, i) => -.9 + .078 * i);
    const edge = (u: number, h: number): Point => [x + u * p, y + (1.73 - u * .087 + h + .2 * roll()) * p];
    const trench = (h: number) => [...line.map(u => edge(u, -h)), ...[...line].reverse().map(u => edge(u, h))];
    tile(trench(.219), '#8d765e', -.15, 'cement');
    tile(trench(.164), '#b8a38c', -.085, 'cement');
    for (let j = 0; j < 33; j++) {
        const u = roll() * 4.57 - .94;
        stencil(flake(roll, ...edge(u, -.04), .21 * p, .16 * p), '#b8a58d');
    }
    for (const u of [1, 2]) tile(rectangle(x + u * p, y + p * 1.77, p, p), '#d6c9b5', .124, 'satin');
    for (let j = 0; j < 6; j++) {
        const u = -.25 + roll() * .43;
        const v = roll() * .23;
        stencil(flake(roll, x + (3 + u) * p, y - v * p, .48 * p, .39 * p), '#978369');
    }
    const wire: Polygon = [[3, -.09], [2.83, -.58], [2.1, -.86], [1.73, -1.38], [1.76, -1.39],
        [2.135, -.89], [2.9, -.603], [3.035, -.11]];
    tile([[-1.88, .96], [-1.65, 1.19], [-1.79, 1.5], [-1.99, 1.6], [-2, 1.04]]
        .map(([a, b]) => [x + a * p, y + b * p]), '#796249', -.04, 'cement');
    tile(wire.map(([a, b]) => [x + a * p, y + b * p]), '#352819', .55, 'plaster');
    for (const [u, v, r] of [[-1.54, .47, .071], [-1.54, 1.19, .064], [3, -.21, .09], [5.52, 1.77, .036]]) {
        stencil(disc(x + u * p, y + v * p, r * p), '#32221a');
    }
}

function scars({ sign, stencil }: WallContext) {
    const roll = random(138);
    for (const [u, v, r] of [[-1.71, -.22, .14], [-1.34, -.38, .094], [2.12, -1.98, .078],
        [6, -.16, .28], [9.69, -.73, .14], [-.31, 1.31, .054], [8.78, 3.66, .048], [5.46, 5.42, .078]]) {
        const x = sign.x + u * p, y = sign.y + v * p;
        stencil(flake(roll, x, y, 2.21 * r * p, 2.43 * r * p), '#382922');
        for (let i = 0; i < 7; i++) stencil(disc(x + (roll() - .5) * .28 * p, y + (roll() - .5) * .23 * p,
            (.004 + .021 * roll()) * p), '#795535');
    }
    for (let i = 0; i < 115; i++) {
        const x = sign.x + (roll() * 13 - 2.45) * p;
        const y = sign.y - (.14 + .99 * roll()) * p;
        stencil(flake(roll, x, y, (.05 + .32 * roll()) * p, (.03 + .12 * roll()) * p), '#bda995');
    }
    // Dark mortar and oil follow the very edge of the glass.
    for (let i = 0; i < 44; i++) {
        const x = sign.x + (4.88 + 3.77 * roll()) * p;
        const y = sign.y - .12 * roll() * p;
        stencil(flake(roll, x, y, .46 * p, .22 * p), '#bda797');
    }
    const edge = (x: number, y: number): Point => [sign.x + x * p, sign.y + y * p];
    stencil([[3.06, -.71], [3.94, -.64], [4.4, -.48], [4.7, -.41], [5.21, -.47], [5.07, -.29],
        [4.26, -.35], [3.92, -.49], [3.55, -.58]].map(([x, y]) => edge(x, y)), '#73533a');
}

// Each neighboring sign needs two courses, even beside a short
// caption. Anchor the posters and curb below the last occupied row.
// Uneven glass cuts can stray a fraction past their mortar joint.
function lastCourse({ sign, bounds }: WallSubject) {
    const end = Math.max(sign.y + sign.height, bounds.y + bounds.height);
    return sign.y + Math.max(2, Math.ceil((end - sign.y) / p - .05)) * p;
}

export function cranberryLanding(subject: WallSubject) {
    const { sign, bounds } = subject;
    const left = Math.min(bounds.x, sign.x);
    const foot = lastCourse(subject);
    return {
        upperBrick: { bond: 'running' as const, bottom: sign.y, course: .695 * p },
        flush: true, foot,
        platform: (floor: number) => ({
            left: left - 20.6 * p, right: sign.x + sign.width + 3 * p,
            draw: (context: WallContext) => barrier(context, left - 16.83 * p, floor - 9.7 * p),
        }),
        draw(context: WallContext) {
            cranberryPipes(context);
            scars(context);
            cranberrySign(context, left - .61 * p);
            summerPosters(context, left - 11.28 * p, foot + .65 * p);
        },
    };
}

export function hotelLanding(subject: WallSubject) {
    const { sign, bounds } = subject;
    const foot = lastCourse(subject);
    // The replacement tiles share the wall grid even if the user
    // has changed to a tablet with smaller squares.
    const right = Math.max(sign.x + sign.width, bounds.x + bounds.width);
    const start = sign.x + (Math.ceil((right - sign.x) / p - .05) + 2) * p;
    const top = Math.max(sign.y + sign.height, bounds.y + bounds.height);
    return {
        flush: true, foot, right: start + 11.2 * p,
        platform: () => ({ left: Math.min(sign.x - 2.8 * p, start - 12.94 * p), right: start + 11.54 * p }),
        draw(context: WallContext) {
            hotelPipes(context);
            hotelDirections(context, start, sign.y);
            exhibition(context, start - 11.36 * p, foot + .65 * p);
            // Continue the cable above and below the editable glass.
            const u = sign.x + Math.min(5.2 * p, sign.width - .31 * p);
            context.tile([[u - .26 * p, sign.y - .75 * p], [u - .21 * p, sign.y - .75 * p],
                [u, sign.y], [u - .042 * p, sign.y]], '#302117', .84, 'plaster');
            context.tile([[u - .07 * p, top], [u - .019 * p, top], [u - .1 * p, top + .292 * p],
                [u + .167 * p, foot + .61 * p], [u + .117 * p, foot + .61 * p], [u - .157 * p, top + .3 * p]],
                '#32261c', .84, 'plaster');
        },
    };
}
