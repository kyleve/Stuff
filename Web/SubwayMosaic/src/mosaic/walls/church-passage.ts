import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import { disc, indSquare as p, type WallContext } from './geometry.ts';
import type { ChurchPassage } from './church-catalog.ts';
import { oculus } from './oculus.ts';

// Four white squares separate each eye from the sign. Leave room
// for longer text and additional directions below the name.
// https://www.nycsubway.org/perl/show?813
function margins({ sign, bounds }: WallContext) {
    const extra = (width: number) => Math.max(0, Math.ceil(width / p - .05));
    const mid = sign.x + sign.width;
    return {
        left: sign.x - (7 + extra(sign.x - bounds.x)) * p,
        right: mid + (4 + extra(bounds.x + bounds.width - mid)) * p,
        y: sign.y + 3.5 * p,
    };
}

// The junction box is still present in April. The horizontal
// conduit and a length of wire hanging from it have disappeared.
// https://www.nycsubway.org/perl/show?760
export function churchPassage(context: WallContext, curb: number, detail: ChurchPassage) {
    const { sign, crop, tile, overhang } = context;
    const { left, right, y } = margins(context);
    const top = sign.y;
    const x = sign.x;
    const part = (u: number, v: number, w: number, h: number, color: string, lift = .61) =>
        tile(rectangle(x + u * p, top + v * p, w * p, h * p), color, lift, 'plaster');
    part(-.15, -3.36, .22, 2.44, '#443e47');
    part(-.1, -3.33, .095, 2.39, '#989094');
    if (detail === 'eyes') {
        tile(disc(x, top - 1.25 * p, .204 * p), '#55474a', .63, 'plaster');
        tile(disc(x - .068 * p, top - 1.26 * p, .109 * p), '#d4c4b9', .82, 'plaster');
        oculus(context, left, y, 'left');
        oculus(context, right, y, 'right');
        return;
    }

    // Retain the portions of the wire above and below the tablet
    // without obscuring the editable cuts through the letter A.
    const clamp = Math.min(6, sign.width / p - .27);
    const across = (crop.x - x) / p;
    const end = across + crop.width / p;
    const pipe = (a: number, b: number, u: number, v: number) => {
        for (const [off, h, color] of [[0, .214, '#39323c'], [.02, .116, '#ccc1bb'], [.043, .06, '#f0e7d9']] as const) {
            const base = top + off * p;
            const start = x + a * p, stop = x + u * p;
            tile([[start, base + b * p], [stop, base + v * p], [stop, base + (v + h) * p],
                [start, base + (b + h) * p]], color, .76, 'plaster');
        }
    };
    // The surface texture depends on the endpoints. Cut fixed lengths
    // outwards from the box so a larger export adds complete runs.
    for (let u = 0; u > across; u -= 12) pipe(u - 12, -.83, u, -.83);
    pipe(0, -.83, clamp, -1.89);
    for (let u = clamp; u < end; u += 12) pipe(u, -1.89, u + 12, -1.89);
    for (const u of [-.65, .48, clamp - .11]) {
        const v = u > 1 ? -1.93 : -.906;
        part(u, v, .19, .34, '#504a4f', .8);
        part(u + .035, v + .031, .12, .234, '#c1b5af', .91);
    }
    const block = (d: number): Point[] => [
        [-.5, -1.44], [-.32, -1.64], [.377, -1.64], [.54, -1.39],
        [.54, -.78], [.33, -.56], [-.31, -.56], [-.5, -.78],
    ].map(([a, b]) => [x + a * p * d, top + (-1.1 + (b + 1.1) * d) * p]);
    overhang(block(1), '#544d55', .88, { kind: 'ledge', reach: .27 * p });
    tile(block(.9), '#a69d9a', 1.22, 'plaster');
    for (const u of [-.33, .33]) tile(disc(x + u * p, top - 1.11 * p, .062 * p), '#645e61', 1.29, 'plaster');
    for (const [u, color] of [[clamp, '#4a3939'], [clamp + .041, '#fcf9c9']] as const) {
        part(u, -1.94, .046, 1.94, color);
        part(u, sign.height / p, .046, (curb - top - sign.height) / p, color);
    }

    const roll = random(760);
    context.stencil(rectangle(right + .24 * p, y + .17 * p, 2.64 * p, 1.81 * p), '#a78c90');
    for (let i = 0; i < 28; i++) {
        const h = (1.79 - .154 * roll() - .003 * i) * p;
        context.stencil(rectangle(right + (.27 + i * .094) * p, y + (.13 + .116 * roll()) * p, .102 * p, h), '#a34658');
    }
    tile(rectangle(right + 1.32 * p, y + .72 * p, .62 * p, .61 * p), '#d8c4a7', .08, 'cement');
    tile(disc(right + 1.63 * p, y + 1.02 * p, .141 * p), '#663439', .14, 'cement');
}
