import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import { disc, indSquare as p, type WallContext } from './geometry.ts';
import type { Recess } from './trackside.ts';

// By 1997 most names had been painted out. The three-tile patch
// remains visible at the old twenty-square spacing. The riser is
// immediately to the right of the surviving letters.
// https://www.nycsubway.org/perl/show?759
function paintedNames({ sign, crop, tile }: WallContext) {
    const step = 20 * p;
    const first = Math.floor((crop.x - sign.x) / step);
    for (let i = first; sign.x + i * step < crop.x + crop.width; i++) {
        if (i >= 0 && i * step < sign.width + p) continue;
        const x = sign.x + i * step;
        tile(rectangle(x, sign.y, 3 * p, p), i < 0 ? '#161c28' : '#535f70', 0, 'satin');
        const roll = random(3259 + i);
        for (let j = 0; j < 14; j++) {
            const u = j % 2 ? 2.86 : .37;
            tile(disc(x + (u + .16 * (roll() - .5)) * p, sign.y + roll() * p, .047 * roll() * p), '#bfb8a2', .02, 'plaster');
        }
    }
}

// The small notice, attached with four strips of blue tape, sits
// over the first opening to the right of the pipe. At this scale
// the photograph resolves blocks of ink but no individual words.
function notice({ sign, tile }: WallContext, bottom: number) {
    const x = sign.x + 20.78 * p;
    const y = bottom - 10.81 * p;
    const piece = (u: number, v: number, w: number, h: number, color: string) => {
        const corner = (a: number, b: number): Point => [x + (a - .051 * b) * p, y + (b + .038 * a) * p];
        tile([corner(u, v), corner(u + w, v), corner(u + w, v + h), corner(u, v + h)], color, .17, 'plaster');
    };
    piece(0, 0, 1.8, 2.41, '#ffbad1');
    const roll = random(759);
    for (let i = 0; i < 12; i++) {
        const w = .58 + .91 * roll();
        piece(.9 - w / 2, .323 + i * .151, w, .083 * roll(), '#ad687a');
    }
    for (const [u, v] of [[.43, -.23], [-.37, .86], [1.69, .74], [.51, 2.24]]) {
        piece(u, v, v > 0 && v < 1 ? .45 : .86, v > 0 && v < 1 ? .83 : .42, '#bcc5cd');
    }
}

function redPaint({ stencil }: WallContext, x: number, y: number) {
    const roll = random(Math.round(x * 5747));
    const width = .065 + roll() * .032;
    for (let i = 0; i < 10; i++) {
        const u = x + (i - 5) * width * p;
        stencil(rectangle(u, y + roll() * .25 * p, (width + .009) * p, (.72 + roll() * .41) * p), '#c56448');
    }
}

function bend({ sign, tile, overhang, bounds }: WallContext, bottom: number) {
    const x = Math.max(sign.x + sign.width, bounds.x + bounds.width) + 3.43 * p;
    // Carry the highlight right around the quarter turn.
    const side = (dx: number) => {
        const r = (2.64 + dx) * p;
        const points = Array.from({ length: 24 }, (_, i): Point => {
            const a = i * Math.PI / 46;
            return [x - 2.64 * p + r * Math.cos(a), sign.y - 9.22 * p - r * Math.sin(a)];
        });
        return [[x + dx * p, bottom], ...points, [x - 9.2 * p, sign.y - 9.22 * p - r]] satisfies Point[];
    };
    const body = (left: number, right: number) => [...side(left), ...side(right).reverse()];
    overhang(body(-.604, .604), '#11141c', .89, { kind: 'upright', side: 'right', reach: .81 * p });
    for (const [l, r, color] of [
        [-.51, .56, '#202530'], [-.41, .42, '#2b3038'], [-.13, .27, '#5d6874'],
        [-.373, -.307, '#d2d7c9'], [-.23, -.181, '#9aada7'], [.27, .35, '#080b12'],
    ] as const) tile(body(l, r), color, 1.19, 'plaster');
    const y = sign.y + 6.51 * p;
    tile(rectangle(x - .76 * p, y - .41 * p, 1.79 * p, .82 * p), '#1e232b', 1.27, 'plaster');
    tile(rectangle(x - .74 * p, y - .35 * p, 1.81 * p, .12 * p), '#515456', 1.31, 'plaster');
    tile(disc(x + 1.02 * p, y, .42 * p), '#171a25', 1.4, 'plaster');
    tile(disc(x + 1.07 * p, y - .061 * p, .32 * p), '#454651', 1.5, 'plaster');
}

// Alongside the utility box new white squares stop abruptly. The
// narrow upper bricks and the older, duller purple show between the
// two runs. Move the right boundary out with a longer inscription.
// https://www.nycsubway.org/perl/show?761
function retile({ sign, bounds, crop, tile, overhang, stencil, customWall }: WallContext, bottom: number) {
    const left = Math.floor((Math.min(sign.x, bounds.x) - sign.x) / p) - 5;
    const right = Math.round((Math.max(sign.x + sign.width, bounds.x + bounds.width) - sign.x) / p) + 12;
    const last = Math.min(bottom, crop.y + crop.height);
    const grout = [205, 199, 214] as const;
    const white = { surface: 'satin', grout } as const;
    const stripe = { surface: 'glazed', grout } as const;
    for (let i = Math.floor((crop.x - sign.x) / p); sign.x + i * p < crop.x + crop.width; i++) {
        if (i >= left && i < right) continue;
        const x = sign.x + i * p;
        const top = -5;
        const end = i >= right + 5 ? 0 : -1;
        const patch = (j: number, h: number, color: string) =>
            tile(rectangle(x, sign.y + j * p, p, h * p), color, 0, j < top || j >= end ? white : stripe);
        for (let j = -10; sign.y + j * p < last; j++) {
            if (j < top || j >= end) patch(j, 1, customWall ?? '#e4e2ef');
        }
        patch(top, .5, '#0e0814');
        patch(end - .5, .5, '#0e0814');
        for (let j = top + .5; j < end - .5; j++) patch(j, 1, '#291c2d');
    }
    const edge = sign.x + left * p;
    overhang(rectangle(edge - .08 * p, sign.y - 10 * p, .15 * p, bottom - sign.y + 10 * p),
        '#443a46', .42, { kind: 'upright', reach: .24 * p });
    const joint = edge - 12 * p;
    tile(rectangle(joint, sign.y - 10 * p, .17 * p, bottom - sign.y + 10 * p), '#201820', .14, 'plaster');

    // Runoff below the old fasteners stains individual joints. The
    // worst loss of glaze runs down the exposed jamb on the left.
    const roll = random(298);
    const drip = (u: number, v: number, w: number, h: number, color: string) => {
        const x = sign.x + u * p;
        const y = sign.y + v * p;
        const side = (offset: number) => Array.from({ length: 16 }, (_, i): Point =>
            [x + w * p * (offset + (roll() - .5) * .56), y + h * p * (i + roll() * .83) / 16]);
        stencil([...side(0), ...side(1).reverse()], color);
    };
    for (let i = 0; i < 43; i++) {
        const u = left + 1.62 * roll() ** 2;
        drip(u, 5.72 + roll() * 6, .048 + .109 * roll(), 3.73 * roll(), i % 7 ? '#d6c9b4' : '#9c8a79');
    }
    for (let i = 0; i < 74; i++) {
        const u = left + 1 + (right - left - 2) * roll();
        const v = roll() * 12;
        drip(u, v, .041 + .16 * roll(), 2.08 * roll(), i % 3 ? '#d7cfc6' : '#ccc2c1');
    }
    for (const [u, v] of [[-3.72, -10.2], [-3.25, -9.54], [-3.59, -8.63]]) {
        drip(u, v, .16, 1.61, '#d5613b');
    }
    for (const [u, v] of [[left + .36, -8.68], [8.62, -9.34], [8.56, 8.27]]) {
        const chip = Array.from({ length: 47 }, (_, i): Point => {
            const a = i * Math.PI * 2 / 47, r = .864 + .286 * roll();
            const dx = Math.cos(a), dy = Math.sin(a);
            return [sign.x + (u + .814 * r * Math.cbrt(dx)) * p, sign.y + (v + 1.09 * r * Math.cbrt(dy)) * p];
        });
        tile(chip, '#6a5e65', -.53, 'cement');
        tile(chip.map(([x, y]) => [sign.x + u * p + (x - sign.x - u * p) * .907,
            sign.y + v * p + (y - sign.y - v * p) * .906]), '#9a8c91', -.39, 'cement');
    }
    for (let i = 0; i < 46; i++) {
        const x = sign.x + (8.52 + roll() * 1.74 - .87) * p;
        const y = sign.y + (7.14 + Math.floor(roll() * 2) * 2.22 + .22 * (roll() - .5)) * p;
        tile(disc(x, y, roll() * .093 * p), i % 2 ? '#605457' : '#b7ac98', -.33, 'cement');
    }
    for (const [u, v] of [[5.17, -.63], [5.11, 2.73], [6.26, 5.69], [11.3, -2.13]]) {
        tile(disc(sign.x + u * p, sign.y + v * p, .11 * p), '#2c1a21', -.36, 'cement');
    }
}

// The cabinet obscures the H in the photograph. Keep its right
// edge just left of the editable name and any wider exit below it.
function cabinetX({ sign, bounds }: WallContext) {
    return Math.min(bounds.x, sign.x) - 1.01 * p;
}

function cabinet(context: WallContext, end: number) {
    const { sign, tile, overhang } = context;
    const x = cabinetX(context);
    const block = (u: number, v: number, w: number, h: number, color: string) =>
        tile(rectangle(x + u * p, sign.y + v * p, w * p, h * p), color, 1.17, 'plaster');
    block(-.43, 5, .86, (end - sign.y) / p - 5, '#1e1620');
    block(-.27, 5, .27, (end - sign.y) / p - 5, '#51404a');
    overhang(rectangle(x - 1.08 * p, sign.y - 1.26 * p, 1.95 * p, 6.83 * p),
        '#17121b', 1.13, { kind: 'upright', reach: .56 * p });
    block(-.98, -1.21, 1.22, 6.63, '#483a47');
    block(-.9, -1.15, .78, 6.52, '#645664');
    block(.21, -1.1, .48, 6.53, '#201521');
    block(-.96, 1.43, 1.28, .12, '#97868a');
    block(.38, 3.65, .32, 1.53, '#aea597');
    block(.49, 3.91, .086, .92, '#28191c');
    block(-1.31, .83, .25, .91, '#281922');
}

function peeling({ tile }: WallContext, { top, right }: Recess) {
    const roll = random(170);
    for (let i = 0; i < 24; i++) {
        const x = right - (.13 + roll() * 7.72) * p;
        const y = top + (7.48 + roll() * 4.1) * p;
        const flake = Array.from({ length: 14 }, (_, j): Point => {
            const a = j / 7 * Math.PI, r = roll() * p;
            return [x + .53 * r * Math.cos(a), y + .6 * r * Math.sin(a)];
        });
        tile(flake, i % 3 ? '#a29888' : '#5f5660', -.33, 'cement');
    }
}

export const hudsonPrune = {
    wall(context: WallContext, bottom: number) {
        paintedNames(context);
        const x = context.sign.x;
        for (const u of [-23.24, -13.62, 5.06, 8.27, 16.64, 26.53]) redPaint(context, x + u * p, bottom - 7.33 * p);
        notice(context, bottom);
        bend(context, bottom);
    },
    inside: peeling,
};

export const hudsonRetile = {
    wall(context: WallContext, bottom: number) {
        retile(context, bottom);
        for (const u of [-3.85, 5.92]) redPaint(context, context.sign.x + u * p, bottom - 6.98 * p);
        cabinet(context, bottom);
    },
    inside(context: WallContext, bay: Recess) {
        peeling(context, bay);
        const x = cabinetX(context);
        const riser = (u: number, width: number, color: string) =>
            context.tile(rectangle(x + u * p, bay.top, width * p, 18.65 * p), color, .73, 'plaster');
        riser(-.43, .86, '#140f17');
        riser(-.29, .21, '#443642');
        riser(.126, .079, '#4b4540');
        const y = bay.top + 3.65 * p;
        context.tile(rectangle(x - 1.19 * p, y, 2.35 * p, .35 * p), '#171017', .84, 'plaster');
    },
};
