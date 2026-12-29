import { glassTile, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { shards } from '../canarsie-panel.ts';
import { montroseLine } from '../dual/montrose-letters.ts';
import { placeLine } from '../lines.ts';
import { canarsieWalls } from './canarsie-catalog.ts';
import { glassBed, paintedWall, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { platformView } from './perspective.ts';
import { stoneBase, stoneTop } from './stone.ts';

const pitch = 7;
const unit = pitch / 6;
const span = 84;
const ivory = '#f6eedd';
const blue = '#76a6b0';
const night = '#251d24';
const wine = '#894839';
const glass = { surface: 'smalti', glass: glassTile(unit, .077) } as const;
type Cut = (piece: Polygon, color: string) => void;

// The corners outside the white keyline are solid turquoise wedges.
// Dark glass follows the two points for another two courses.
// https://commons.wikimedia.org/wiki/File:Montrose_Avenue_Mosaic_Tile_008.jpg
function shield(cut: Cut, name: string, roll: () => number) {
    const blueGlass = ['#2b2d5f', '#352f91', '#413a89', '#242441', night, '#73423f', '#515782'];
    const color = () => blueGlass[Math.floor(roll() * blueGlass.length)];
    for (const s of [-1, 1]) {
        for (const t of [-1, 1]) {
            const point = (x: number, y: number): Point => [x * s, 12 + y * t];
            cut([point(0, 12), point(9, 9), point(9, 12)], blue);
            for (let i = 0; i < 9; i++) {
                const left = 9.81 - i * .34, right = left - .34;
                const edge = (a: number, b: number, shade: string) =>
                    cut([point(i, left + a), point(i + 1, right + a),
                        point(i + 1, right + b), point(i, left + b)], shade);
                edge(.43, 1.41, roll() < .32 ? wine : '#695346');
                edge(1.41, 2.19, roll() < .4 ? night : '#473532');
                edge(0, .43, ivory);
                const count = Math.round(left);
                for (let j = 0; j < count; j++) {
                    const shape = [point(i, left * j / count), point(i + 1, right * j / count),
                        point(i + 1, right * (j + 1) / count), point(i, left * (j + 1) / count)];
                    cut(shape, i === 8 ? ivory : color());
                }
            }
        }
    }
    const line = montroseLine(name);
    placeLine(line, 0, 12, Math.min(.7, 13.84 / line.width),
        (piece, material) => cut(piece, material === 'letter' ? ivory : color()));
}

// A blue bar separates the black courses. Small cobalt squares
// interrupt it below each red diamond in the upper border.
function panel(cut: Cut, index: number, name: string) {
    const roll = random(6007 + index);
    const pick = (colors: string[]) => colors[Math.floor(roll() * colors.length)];
    const body = [night, '#473735', '#29252f', '#674844', '#80645e', '#684039'];
    const big = ['#579cac', '#95c0bd', '#d7a9a3', '#ecd06e', '#ffffed', '#d4b58a', '#eee0a2', '#e1c39f'];
    const initial = index % 3 === 0;
    const first = initial ? 14 : 8;
    const last = span - ((index + 1) % 3 === 0 ? 14 : 8);
    const square = (x: number, y: number, color: string) => cut(rectangle(x, y, 1, 1), color);
    for (let x = -first; x < last; x++) {
        const post = Math.abs(x + .5);
        if (initial && post < 9) continue;
        for (let y = 0; y < 24; y++) {
            const edge = Math.min(y, 23 - y);
            if (edge >= 6 && x >= first) continue;
            if ((y === 2 || y === 3 || y === 20 || y === 21) && x >= first) continue;
            const white = edge >= 5 && (x === first - 1 || x === -first) || edge === 5 && x >= first;
            square(x, y, white ? ivory : pick(body));
        }
    }
    for (const y of [2, 20]) {
        for (let x = first; x < last; x += 2) {
            cut(rectangle(x, y, 2, 2), (x - first) % 16 === 0 ? '#454d94' : blue);
        }
    }
    for (let x = first - 3; x <= last - 3; x += 16) {
        cut(rectangle(x, 1.5, 6, 2.75), '#c89d4f');
        cut([[x, 2.88], [x + 3, 1.5], [x + 6, 2.88], [x + 3, 4.25]], wine);
    }
    for (const x of [-first + 2, first - 4]) {
        for (let y = 6; y < 18; y += 2) cut(rectangle(x, y, 2, 2), blue);
    }
    if (initial) shield(cut, name, roll);
    else {
        const turquoise = '#468b99', gold = '#ebc961', pink = '#d19791', cobalt = '#3e488d';
        cut(rectangle(-1.5, 1.43, 3, 2.79), ivory);
        cut(rectangle(-1.21, 1.71, 2.42, 2.23), cobalt);
        cut(rectangle(-2, 5, 4, 3), index % 3 === 1 ? turquoise : '#a88664');
        cut(rectangle(-2, 8, 2, 1.65), night);
        cut(rectangle(0, 8, 2, 1.65), blue);
        cut([[-2, 9.65], [2, 9.65], [2, 13]], index % 3 === 1 ? gold : pink);
        cut([[-2, 9.65], [2, 13], [-2, 13]], turquoise);
        cut(rectangle(-2, 13, 2, 2), gold);
        cut(rectangle(0, 13, 2, 2), index % 3 === 1 ? '#c28a4c' : night);
        cut([[-2, 15], [2, 15], [-2, 18.46]], pink);
        cut([[-2, 18.46], [2, 15], [2, 18.46]], turquoise);
        cut(rectangle(-2, 20, 2, 2), cobalt);
        cut(rectangle(0, 20, 2, 2), '#465483');
    }
    shards(first, last, roll, piece => cut(piece, pick(big)));
}

// Each initial sits below a ceiling beam. Follow the joints in
// the white squares back to the horizontal pipe and its clamp.
// https://commons.wikimedia.org/wiki/File:Montrose_Av_mosaic_vc.jpg
function cornice({ tile, overhang, crop }: WallContext, x: number, y: number) {
    const width = span * unit;
    const end = y - 2.34 * pitch;
    for (let top = end; top > crop.y; top -= 5 * pitch) {
        tile(rectangle(x, top - 5 * pitch, width, 5 * pitch), '#8b7c66', .1, paintedWall);
    }
    const plate = (u: number, v: number, w: number, h: number) =>
        rectangle(x + u * pitch, y + v * pitch, w * pitch, h * pitch);
    // The shallow arch meets a lower beam directly above each mullion.
    const arch = Array.from({ length: 15 }, (_, u): Point =>
        [x + u * pitch, end + (1.1 - .021 * u * (14 - u)) * pitch]);
    overhang([[x, end - pitch], ...arch, [x + width, end - pitch]], '#897863', .33, { kind: 'soffit', reach: 2.11 * pitch });
    for (let foot = -1.15; y + foot * pitch > crop.y; foot -= 5) {
        tile(plate(-.92, foot - 5, 1.84, 5), '#716354', .45, paintedWall);
        tile(plate(-.67, foot - 5, 1.3, 5), '#b6a087', .52, paintedWall);
    }
    overhang(plate(0, -.78, 14, .35), '#534739', .81, { kind: 'rail', drop: .43 * pitch, penumbra: .29 * pitch });
    tile(plate(0, -.71, 14, .22), '#a28f73', .94, 'plaster');
    tile(plate(0, -.65, 14, .056), '#d4c6a6', 1, 'plaster');
    tile(plate(3.1, -.85, .22, .65), '#48372e', 1.13, 'plaster');
    tile(plate(3.14, -.74, .13, .39), '#a29471', 1.24, 'plaster');
}

// The white tile is chipped at the joints under the name, with
// several larger repairs where adjacent tiles lost their glaze.
// https://commons.wikimedia.org/wiki/File:Montrose_Avenue_Mosaic_Tile_007.jpg
function patches({ sign, stencil }: WallContext) {
    const foot = sign.y + sign.height;
    const roll = random(1919);
    const point = (x: number, y: number): Point => [sign.x + x * pitch, foot + y * pitch];
    for (const [x, y, w, h] of [[5, .02, 3, 2], [9, .02, 2, 2], [17, 2, 3, 1], [23, .02, 6, 2]]) {
        stencil(rectangle(...point(x, y), w * pitch, h * pitch), '#dedde0');
    }
    for (let i = 0; i < 102; i++) {
        const x = Math.floor(roll() * 32) - 1;
        const y = .38 + roll() * 7.9;
        const w = .018 + .056 * roll() ** 5, h = w * (1 + 2.65 * roll());
        stencil([point(x - w, y), point(x - .41 * w, y - h), point(x + w, y - .85 * h),
            point(x + .75 * w, y + .14 * h), point(x, y + 1.12 * h)], i % 5 ? '#aaa69c' : '#6d6057');
    }
    for (const [x, y] of [[14, .92], [19.3, 6.49], [4.5, 2.15], [27.36, 4.58]]) {
        for (let i = 0; i < 24; i++) {
            const a = x + .85 * roll(), b = y + .31 * roll() + .41 * (a - x);
            stencil([point(a, b), point(a + .057, b), point(a - .014, b + .25), point(a - .065, b + .29)], '#d7d6cc');
        }
    }
}

// One unbroken row of white squares separates the two fields. The
// first M is about five squares to the left of the name tablet.
// https://commons.wikimedia.org/wiki/File:Montrose_Avenue_Mosaic_Tile_005.jpg
export function montroseWall(subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const y = sign.y - 5 * pitch;
    const center = sign.x - 5 * pitch;
    const left = Math.min(center - 2.5 * pitch, bounds.x - pitch);
    const base = stoneTop(subject, pitch, 9);
    const floor = base + 2.5 * pitch;
    const view = platformView(subject, floor, pitch, { distance: 40, eyeHeight: 10, paving: '#655442' });
    const top = y - 3.42 * pitch;
    return {
        grid: 'square', pitch, horizon: view.horizon,
        area: { x: left, y: y - .43 * pitch, width: bounds.x + bounds.width + pitch - left,
            height: bounds.y + bounds.height + 2.43 * pitch - y },
        platform: { x: left - 2 * pitch, y: top, width: bounds.x + bounds.width + 12 * pitch - left,
            height: floor + 1.21 * pitch - top },
        draw(context) {
            const { crop, tile, badge } = context;
            const right = crop.x + crop.width;
            const first = Math.floor(((crop.x - center) / unit - 14) / span);
            const last = Math.ceil(((right - center) / unit + 14) / span);
            for (let i = first; i < last; i++) {
                glassBed(context, center + (i * span - 14) * unit, y, span * unit, 24 * unit);
            }
            for (let i = first; i < last; i++) {
                const x = center + i * span * unit;
                if (crop.y < y) cornice(context, x, y);
                if (crop.y >= y + unit * 24 || x + span * unit < crop.x) continue;
                panel((piece, color) => {
                    if (piece.every(([u]) => x + u * unit < crop.x) || piece.every(([u]) => x + u * unit > right)) return;
                    tile(piece.map(([u, v]) => [x + u * unit, y + v * unit]), color, 0, glass);
                }, i, badge || canarsieWalls.montrose.badge);
            }
            patches(context);
            if (base < crop.y + crop.height) {
                for (let i = Math.floor((crop.x - sign.x) / pitch); sign.x + i * pitch < right; i++) {
                    tile(rectangle(sign.x + i * pitch, base, pitch, pitch), '#29374d', .36, 'satin');
                }
                stoneBase(context, pitch, base + pitch, { height: 1.5, granite: '#75644d' }, view);
            }
        },
    };
}
