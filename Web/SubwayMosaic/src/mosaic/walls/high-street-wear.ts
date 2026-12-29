import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

export type Wear = 'courses' | 'drips' | 'waterline';

// On the square to the left of the initial H, two short marks
// split at their upper ends. Fine spots remain above the G.
// https://commons.wikimedia.org/wiki/File:IND_High_Street_Tile_Caption.jpg
export function closeMarks({ sign, stencil }: WallContext) {
    const mark = (shape: Polygon, color: string) =>
        stencil(shape.map(([x, y]) => [sign.x + x * pitch, sign.y + y * pitch]), color);
    mark([[-.91, .28], [-.88, .211], [-.78, .166], [-.79, .184], [-.86, .221]], '#604233');
    mark([[-.827, .607], [-.735, .551], [-.752, .573]], '#52332a');
    mark([[-.704, .553], [-.565, .505], [-.598, .528]], '#4b3126');
    mark([[-.549, .498], [-.509, .466], [-.522, .491]], '#533c37');
    for (const [x, y] of [[-.56, -.7], [-.36, -.91], [.74, -.63], [2.74, -.66], [2.85, -.67], [1.24, 1.3]]) {
        mark(disc(x, y, .017), '#a99b92');
    }
}

// Soot stops at the top joint of the lowest course near 820+00.
// Near 818+50 there is a softer brown rim under the pipe. Keep
// each stain on the ceramic behind the cable clips and the pipe.
// https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_014.jpg
function soot({ sign, crop, stencil }: WallContext, foot: number, wear: Wear) {
    if (foot - 4 * pitch > crop.y + crop.height || foot < crop.y) return;
    if (wear === 'courses') {
        const span = 28 * pitch;
        const first = Math.floor((crop.x - sign.x) / span);
        for (let i = first; sign.x + i * span < crop.x + crop.width; i++) {
            const x = sign.x + i * span;
            ['#a8a199', '#c1bdb7', '#d2cfc8', '#d6d3cc'].forEach((color, j) => {
                stencil(rectangle(x, foot - (j + 1) * pitch, span, pitch), color);
            });
        }
        return;
    }
    const first = Math.floor((crop.x - sign.x) / pitch);
    for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
        const x = sign.x + i * pitch, roll = random(10534 + i);
        if (wear === 'drips') stencil(rectangle(x, foot - pitch, pitch, pitch), roll() > .55 ? '#948a89' : '#a99791');
        for (const depth of [.32, .19, .093]) {
            const y = foot - (depth + roll() * .09) * pitch;
            stencil(rectangle(x, y, pitch, foot - y), '#c8c0bc');
        }
        for (let j = 0; j < 7; j++) {
            const u = x + .88 * pitch * roll(), h = (.31 + 3.02 * roll()) * pitch;
            stencil([[u, foot], [u + .06 * pitch, foot - h], [u + .12 * pitch, foot]], '#d3cec8');
        }
    }
}

function dryingLine({ sign, stencil }: WallContext, y: number) {
    // Two uneven water lines straddle a horizontal joint. The tile
    // just below the G in the preceding HIGH has a short dark chip.
    // https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_004.jpg
    const roll = random(9172);
    for (const [top, lo, hi] of [[-.18, -11, 10], [-.05, -15.5, 29], [.12, -17.5, 8]]) {
        const edge = (offset: number) => Array.from({ length: 160 }, (_, j): Point => {
            const u = lo + j * (hi - lo) / 159;
            const v = top + offset + Math.sin(u * .54) * .071 + (roll() - .5) * .069;
            return [sign.x + u * pitch, y + v * pitch];
        });
        stencil([...edge(0), ...edge(.075).reverse()], '#d4c2aa');
    }
    const x = sign.x - 11.5 * pitch;
    stencil([[x, y - .104 * pitch], [x + .67 * pitch, y - .035 * pitch], [x + .61 * pitch, y + .045 * pitch], [x, y]], '#443733');
}

// Long dark drips reach the cable bed. Shape the edges independently
// to leave tiny clear patches of porcelain between them.
function runs({ sign, stencil }: WallContext, foot: number) {
    const roll = random(975);
    for (let i = 0; i < 24; i++) {
        const x = sign.x - (6.83 + roll() * 1.71) * pitch;
        const height = (1 + 11.3 * roll()) * pitch, w = (.013 + .052 * roll()) * pitch;
        const edge = (offset: number) => Array.from({ length: 27 }, (_, j): Point =>
            [x + w * offset + (roll() - .5) * .042 * pitch, foot - height * j / 26]);
        stencil([...edge(0), ...edge(1).reverse()], height > 4 * pitch ? '#d6d3d0' : '#aeaaa4');
    }
}

export function highStreetWear(context: WallContext, foot: number, wear: Wear, clamp: number) {
    const { sign, crop, stencil } = context;
    soot(context, foot, wear);
    if (wear === 'drips') runs(context, foot);
    else if (wear === 'waterline') dryingLine(context, foot - 11 * pitch);
    const mark = (shape: Polygon, color: string) =>
        stencil(shape.map(([x, y]) => [sign.x + x * pitch, foot + y * pitch]), color);
    if (wear === 'courses') {
        mark([[-2.36, -3.4], [-2.34, -3.95], [-1.57, -4.48], [-.81, -4.61],
            [-.31, -4.83], [.52, -5], [-.24, -4.72], [-1.21, -4.41], [-2.26, -3.89]], '#c6c0b9');
        mark([[4.87, -4.35], [5.21, -4.51], [5.5, -4.41], [5.62, -4.09], [5.43, -4.3], [5.24, -4.36]], '#d0a26f');
        mark(disc(-8.15, -3.74, .094), '#39291e');
        mark(disc(5.84, -.52, .112), '#68544d');
        mark(disc(6.09, -.78, .089), '#68544d');
    } else if (wear === 'drips') {
        mark([[-6.22, -4.92], [-5.61, -5.36], [-5.18, -5.5], [-5.23, -5.39]], '#918977');
        mark([[-4.21, -4.33], [-4.03, -4.42], [-3.91, -4.28], [-4.12, -4.1]], '#2d2327');
        mark(disc(-1.83, -7, .078), '#514537');
    } else {
        mark([[9.02, -3.44], [9.39, -3.51], [9.93, -3.46], [9.91, -3.36], [9.11, -3.35]], '#d9a656');
        mark(disc(6.39, -9, .125), '#aa9682');
        mark(disc(6.39, -9, .047), '#442523');
    }
    const first = Math.floor(((crop.x - sign.x) / pitch - clamp - 1) / 14);
    for (let i = first; sign.x + (clamp + i * 14 - 1) * pitch < crop.x + crop.width; i++) {
        const roll = random(i + 8614);
        for (let j = 0; j < 19; j++) {
            const u = clamp + i * 14 + roll() - .5;
            const v = -3.33 - .136 * roll();
            mark(disc(u, v, .019 + .146 * roll()), j % 7 ? '#c8b69b' : '#ad8f6a');
        }
    }
}
