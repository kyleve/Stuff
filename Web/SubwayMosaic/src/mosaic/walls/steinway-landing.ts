import { rectangle, type Point } from '../../rendering/geometry.ts';
import { disc, passagePitch as pitch, type WallContext, type WallSubject } from './geometry.ts';
import { jamaicaFlight } from './jamaica-landing.ts';
import { eye } from './perspective.ts';
import { landingPoster } from './steinway-posters.ts';

// The photograph stops partway across the grille. Carry the four openings
// back to a square frame, with the same rim at either side.
// https://www.nycsubway.org/perl/show?130079
export function grilleBounds({ bounds, sign }: WallSubject) {
    const size = 3.46 * pitch;
    return { x: bounds.x - .39 * pitch - size, y: sign.y - 1.06 * pitch, size };
}

function grille(context: WallContext) {
    const { tile, overhang } = context;
    const { x, y, size } = grilleBounds(context);
    const panel = (u: number, v: number, width: number, height: number, color: string, depth: number) =>
        tile(rectangle(x + u * pitch, y + v * pitch, width * pitch, height * pitch), color, depth, 'plaster');
    overhang(rectangle(x, y, size, size), '#484035', .18, { kind: 'ledge', reach: pitch * .26 });
    panel(.045, .045, 3.37, 3.36, '#ac9d7c', .39);
    panel(.09, .17, 3.24, 3.19, '#928366', .48);
    panel(.23, .28, 3, 2.87, '#453d32', .27);
    for (let i = 0; i < 4; i++) {
        const row = .31 + i * .72;
        panel(.31, row, 2.8, .55, '#17141a', .31);
        panel(.31, row, 2.8, .29, '#0d0c12', .35);
        panel(.23, row + .53, 3, .19, '#6b5b46', .56);
        panel(.23, row + .62, 3, .085, '#a89572', .63);
    }
    for (const u of [.13, 3.32]) {
        for (const v of [.17, 3.31]) {
            tile(disc(x + u * pitch, y + v * pitch, .075 * pitch), '#5d523f', .67, 'plaster');
            tile(disc(x + u * pitch, y + v * pitch, .035 * pitch), '#c5b292', .73, 'plaster');
        }
    }
}

// Low concrete slabs above a shallow beam. Repeat whole bays so a
// seam or fixing stays on the same joint as the export grows.
function slabs({ sign, tile, crop }: WallContext, course: number) {
    const edge = sign.y - course * pitch;
    const width = 8 * pitch;
    const origin = sign.x + sign.width / 2 - 1.4 * pitch;
    const first = Math.floor((crop.x - origin) / width);
    for (let i = first; origin + i * width < crop.x + crop.width; i++) {
        const x = origin + i * width;
        for (let y = edge; y > crop.y; y -= width) {
            tile(rectangle(x, y - width, width, width), '#524637', .16, 'plaster');
            tile(rectangle(x + .036 * pitch, y - width, width - .036 * pitch, width - .03 * pitch), '#ada08b', .24, 'plaster');
        }
        for (const offset of [.5, 2.46, 5.24, 7.54]) {
            tile(disc(x + offset * pitch, edge - .51 * pitch, .049 * pitch), '#766955', .26, 'plaster');
        }
    }
}

export function manhattanStairs(context: WallContext) {
    const { sign, tile, crop, overhang } = context;
    grille(context);
    slabs(context, 1.89);
    const width = 8 * pitch;
    const origin = sign.x + sign.width / 2 - 3.84 * pitch;
    const first = Math.floor((crop.x - origin - .12 * pitch) / width);
    for (let i = first; origin + i * width - .12 * pitch < crop.x + crop.width; i++) {
        const x = origin + i * width;
        const band = (y: number, h: number, color: string, depth: number) =>
            tile(rectangle(x, sign.y + y * pitch, width, h * pitch), color, depth, 'plaster');
        band(-1.93, .56, '#635647', .31);
        overhang(rectangle(x, sign.y - 1.56 * pitch, width, .23 * pitch), '#514434', .53,
            { kind: 'soffit', reach: .34 * pitch });
        band(-1.59, .21, '#a58e71', .61);
        band(-1.55, .074, '#ac9670', .66);
        band(-1.97, .31, '#4f473e', .71);
        band(-1.97, .22, '#8a7968', .8);
        band(-1.91, .11, '#a7957b', .87);
        tile(rectangle(x - .085 * pitch, sign.y - 2 * pitch, .19 * pitch, .38 * pitch), '#544938', .92, 'plaster');
        tile(rectangle(x - .05 * pitch, sign.y - 2 * pitch, .074 * pitch, .3 * pitch), '#968875', 1.04, 'plaster');
    }
}

// Both views use the same room. The wider crop reaches from the
// left edge of the poster to the first two posts of the center rail.
export function jamaicaStairs(subject: WallSubject, framing: 'close' | 'full') {
    const flight = jamaicaFlight(subject);
    const poster = subject.bounds.x - (3.66 + 7.55) * pitch;
    const wide = { left: poster - .5 * pitch, right: flight.right, bottom: flight.bottom };
    return {
        ...(framing === 'full' ? wide : {}),
        draw(context: WallContext) {
            jamaicaHall(context, poster);
            flight.draw(context);
        },
    };
}

// Two courses of square tile fit between JAMAICA and the concrete.
// The beam over the first flight starts just above the last A.
// https://www.nycsubway.org/perl/show?130080
function jamaicaHall(context: WallContext, poster: number) {
    const { sign, crop, tile, overhang, fired } = context;
    const right = sign.x + sign.width;
    slabs(context, 2.26);
    const beam = right - 1.4 * pitch;
    const span = 16 * pitch;
    const first = Math.floor((crop.x - beam) / span);
    const edge = sign.y - 2 * pitch;
    const center = sign.x + sign.width / 2;
    for (let i = first; beam + i * span - .71 * pitch < crop.x + crop.width; i++) {
        const x = beam + i * span;
        overhang(rectangle(x, edge - .39 * pitch, span, .39 * pitch), '#827454', .42,
            { kind: 'soffit', reach: .34 * pitch });
        tile(rectangle(x, edge - .33 * pitch, span, .23 * pitch), '#ab9570', .56, 'plaster');
        const rib = (offset: number, w: number, color: string, depth: number) => {
            const a = x + offset * pitch, b = a + w * pitch;
            const project = (u: number, y: number): Point => [u + (u - center) * (edge - y) / ((eye + 2) * pitch), y];
            for (let y = edge; y > crop.y; y -= span) {
                tile([project(a, y), project(b, y), project(b, y - span), project(a, y - span)], color, depth, 'plaster');
            }
        };
        rib(-.71, 1.42, '#645441', .72);
        rib(-.58, 1.06, '#94805e', .82);
        rib(-.52, .77, '#c4ad82', .89);
    }
    if (crop.x < poster + 7.55 * pitch) {
        const x = poster, y = sign.y + .56 * pitch;
        tile(rectangle(x, y, 7.55 * pitch, 10.92 * pitch), '#655748', .23, 'plaster');
        fired(rectangle(x + .1 * pitch, y + .1 * pitch, 7.35 * pitch, 10.72 * pitch), '#b58f4e', landingPoster(), .42);
    }
}
