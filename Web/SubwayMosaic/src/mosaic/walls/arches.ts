import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { marker } from './eighth-marker.ts';
import { paintedWall, indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { stoneBase, stoneTop } from './stone.ts';

type Arch = 'overlookArch' | 'fortWashington' | 'heightsExit';

// Deep under Washington Heights the wall is a run of recessed bays.
// Ten white squares across each opening, one above the five-course sign.
// https://commons.wikimedia.org/wiki/File:181_Street_wall_bw_vc.jpg
export function recess({ bounds, sign }: WallSubject, id: Arch): Wall {
    const span = Math.ceil((Math.max(sign.width, bounds.width) - .1) / pitch) + 1;
    const cx = sign.x + sign.width / 2;
    // Include the numbered tiles in the adjoining bays in every crop.
    const width = (span + 23) * pitch;
    const y = sign.y - 5 * pitch;
    const area = { x: cx - width / 2, y, width, height: bounds.y + bounds.height + 2 * pitch - y };
    return { area, pitch, grid: 'square', draw: context => bays(context, id, cx, span) };
}

type Plaster = (shape: Polygon, color: string, level: number) => void;

const rise = 3.55;

// A half arch starts at the crown and ends at the top of a jamb.
// Vertical courses have the same height even as a longer inscription
// widens the bay. Adjacent arches meet over solid plaster piers.
function arch(cx: number, side: number, radius: number, inset: number) {
    return Array.from({ length: 29 }, (_, i): Point => {
        const a = Math.PI * i / 56;
        return [cx + side * (radius - inset) * Math.sin(a), -1 - (rise - inset) * Math.cos(a)];
    });
}

function jamb(put: Plaster, x: number, radius: number, bottom: number) {
    for (const side of [-1, 1]) {
        const edge = x + side * radius;
        const strip = (inset: number, w: number, color: string, level: number) => {
            const outside = arch(x, side, radius, inset);
            const inside = arch(x, side, radius, inset + w);
            const start = edge - side * inset;
            put([...outside, [start, bottom], [start - side * w, bottom], ...inside.reverse()], color, level);
        };
        strip(.05, .52, '#625446', .75);
        strip(.09, .44, '#918577', 1.15);
        strip(.19, .27, '#c1b6a2', 1.5);
        strip(.24, .1, '#e7d8c1', 1.6);
        for (let v = -.9; v < bottom; v += 7) {
            put(rectangle(edge + side * .22, v, -side * .81, .38), '#756450', 1.65);
            put(rectangle(edge + side * .16, v, -side * .68, .27), '#b5a48d', 1.8);
        }
    }
}

function bays(context: WallContext, id: Arch, cx: number, span: number) {
    const { crop, white, sign, tile } = context;
    const bottom = (stoneTop(context, pitch) - sign.y) / pitch + 2;
    const radius = span / 2;
    const left = (crop.x - cx) / pitch, right = left + crop.width / pitch;
    const paint = id === 'overlookArch' ? '#848278' : '#bebbb6';
    const world = (shape: Polygon) => shape.map(([x, v]): Point => [cx + x * pitch, sign.y + v * pitch]);
    const plaster: Plaster = (shape, color, level) => tile(world(shape), color, level, 'plaster');

    stoneBase(context, pitch);
    // Lay all of the tilework first. Each pier covers half of two bays.
    // Resize only the middle bay. The adjacent poster recesses stay
    // ten squares wide even beside a full street name.
    const count = Math.ceil(Math.max(-left, right) / 14) + 1;
    const frames = Array.from({ length: 2 * count + 1 }, (_, i) => {
        const n = i - count;
        const x = n * 14 + Math.sign(n) * (radius - 5);
        return { x, radius: n === 0 ? radius : 5, poster: !!(n % 2) };
    });
    for (const { x, radius: r, poster } of frames) {
        const columns = Math.round(2 * r / .74), w = 2 * r / columns;
        for (let i = 0; i < columns; i++) {
            // The slim upright bricks are staggered by half a length.
            const lengths = i % 2 ? [.75, 1.5, 1.3] : [1.5, 1.5, .55];
            let v = -1;
            for (const length of lengths) {
                v -= length;
                tile(world(rectangle(x - r + i * w, v, w, length)), white);
            }
        }
        if (poster) {
            marker(context, id, cx + x * pitch, sign.y - pitch);
            // At 190 the empty poster frames read as dark boards. The
            // equivalent recesses at 181 were filled with white squares.
            const back = rectangle(x - 4, .5, 8, 11);
            plaster(back, '#1b1716', .66);
            if (id === 'overlookArch') {
                plaster(rectangle(x - 3.87, .63, 7.74, 10.74), '#110e15', .18);
            } else {
                for (let row = 0; row < 11; row++) {
                    for (let col = 0; col < 8; col++) {
                        tile(world(rectangle(x - 4 + col, .5 + row, 1, 1)), white);
                    }
                }
            }
        }
        tile(world(rectangle(x - r, bottom - 2, 2 * r, 2)), '#1b191b');
    }

    const top = -5;
    for (let i = 1; i < frames.length; i++) {
        const { x, radius: r } = frames[i - 1];
        const { x: next, radius: other } = frames[i];
        const pier = (inset: number, color: string, height: number) => {
            tile(world([
                [x, top], ...arch(x, 1, r, inset), [x + r - inset, bottom],
                [next - other + inset, bottom], ...arch(next, -1, other, inset).reverse(), [next, top],
            ]), color, height, inset === 0 ? { surface: 'plaster', edge: 'curve' } : 'plaster');
        };
        pier(.32, '#928574', .06);
        pier(.165, '#74675b', .22);
        pier(.105, '#534a42', .37);
        pier(.058, '#998971', .7);
        pier(0, paint, 1);
        ageEdge(context, x + r, world);
    }
    // Cover the upper edges of all five coats on both adjoining
    // piers. Stop at the crown to keep the curve antialiased.
    for (let i = 1; i < frames.length; i++) {
        const x = frames[i - 1].x;
        for (let y = -1 - rise; y > (crop.y - sign.y) / pitch; y -= 10) {
            tile(world(rectangle(x, y - 10, frames[i].x - x, 10)), paint, 1, paintedWall);
        }
    }
    if (id === 'fortWashington') jamb(plaster, 0, radius, bottom);
}

// Missing flecks and short, broken seams collect next to the older
// plaster. Keep them in the wall coordinates when a crop shows more bays.
function ageEdge({ stencil }: WallContext, edge: number, world: (shape: Polygon) => Polygon) {
    const pick = random(Math.round(edge * 1235) + 329);
    for (const side of [-1, 1]) {
        const jamb = edge + (side === 1 ? 4 : 0);
        for (let i = 0; i < 62; i++) {
            const x = jamb + side * (.14 + .48 * pick() ** 3);
            const y = 13 * pick() - 1, d = .06 * pick() ** 2 + .008;
            stencil(world([[x, y + d], [x + d, y], [x + 1.8 * d, y + d * pick()], [x + d, y + 2 * d]]),
                i % 4 ? '#8e8171' : '#473a28');
        }
    }
}
