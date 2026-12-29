import { glassTile, rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { letterCourses } from '../classic.ts';
import { scroll } from '../bleecker.ts';
import { placeLine, typeset } from '../lines.ts';
import { backgrounds } from './catalog.ts';
import { closeBench } from './close-bench.ts';
import { paintedWall, type Wall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';
import { platformView } from './perspective.ts';
import { stoneBase, stoneTop } from './stone.ts';
import { tubeRail } from './tubes.ts';
import { boards } from './wood.ts';

const pitch = 4.5;

// Two thin runs of steel blue and a single row of buff squares
// sit one course of white brick above the later tablet.
// https://commons.wikimedia.org/wiki/File:SpringmosaicDWN.JPG
export function springExit({ sign, bounds }: WallSubject): Wall {
    const top = sign.y - 22.5;
    return {
        area: { x: bounds.x - 9, y: top, width: bounds.width + 18, height: bounds.y + bounds.height + 6 - top },
        pitch, grid: 'brick',
        draw({ crop, tile }) {
            const center = sign.x + sign.width / 2;
            for (const [y, w, h, color] of [
                [0, 6, 3, '#758392'], [3, 12, 12, '#d4c7ac'], [15, 6, 3, '#758392'],
            ] as const) {
                for (let i = Math.floor((crop.x - center) / w); center + i * w < crop.x + crop.width; i++) {
                    tile(rectangle(center + i * w, top + y, w, h), color, 0, 'satin');
                }
            }
        },
    };
}

// The medallions straddle two bays. Space them from the tablet
// ends, allowing for wide captions or additional artwork.
// https://commons.wikimedia.org/wiki/File:NYC,_Spring_St_station,_6_Line.jpg
export function springStreet(subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const { base: { bench, view } } = backgrounds.spring1904;
    const half = Math.max(sign.x + sign.width / 2 - bounds.x, bounds.x + bounds.width - sign.x - sign.width / 2);
    const bay = half + 61;
    const top = sign.y - 12;
    const area = { x: bounds.x - 9, y: top, width: bounds.width + 18, height: bounds.y + bounds.height + 9 - top };
    const base = stoneTop(subject, pitch, 8);
    const curb = base + 10 * pitch;
    const stone = { height: 1.5, granite: '#524739' };
    const floor = curb + pitch * stone.height;
    const projection = platformView(subject, floor, 6.75, view);
    const seat = closeBench(projection, bench.offset, boards[bench.finish], bench.timber);
    const middle = sign.x + sign.width / 2;
    return {
        area, pitch, grid: 'brick', horizon: projection.horizon,
        platform: { x: middle - bay - 36, width: 2 * bay + 72, y: top - 27, height: seat.bottom + 38 - top },
        draw(context) {
            if (context.crop.y < sign.y + pitch) {
                band(context, sign.y);
                cornice(context, middle, bay);
                tubeRail(context, pitch, false);
            }
            if (context.crop.y + context.crop.height < base) return;
            band(context, base, bay);
            wainscot(context, base + 6, curb);
            stoneBase(context, pitch, curb, stone, projection);
            seat.draw(context);
        },
    };
}

function band({ crop, sign, tile }: WallContext, top: number, bay?: number) {
    const glass = { surface: 'smalti', glass: glassTile(1.5) } as const;
    const center = sign.x + sign.width / 2;
    const end = crop.x + crop.width;
    for (let i = Math.floor((crop.x - center) / 1.5); center + i * 1.5 < end; i++) {
        const x = center + i * 1.5;
        const step = bay && Math.abs(Math.abs(x + .75 - center) % (bay * 2) - bay) < 12;
        for (let j = 0; j < (bay ? 4 : 3); j++) {
            tile(rectangle(x, top + j * 1.5 - (step ? 4.5 : 0), 1.5, 1.5), '#677e99', 0, glass);
        }
    }
}

function wainscot({ crop, sign, tile }: WallContext, top: number, bottom: number) {
    const height = (bottom - top) / 12;
    for (let row = 0; row < 12; row++) {
        const w = row < 2 ? 38 : 15.5;
        const start = sign.x + (row % 2) * w / 2;
        for (let i = Math.floor((crop.x - start) / w); start + i * w < crop.x + crop.width; i++) {
            tile(rectangle(start + i * w, top + row * height, w, height), '#975f33', .58);
        }
    }
}

function cornice({ crop, sign, tile, overhang, badge }: WallContext, middle: number, bay: number) {
    const top = sign.y - 19.5, end = crop.x + crop.width;
    if (crop.y < top) tile(rectangle(crop.x - 1, crop.y - 1, crop.width + 2, top - crop.y + 1), '#6e6557', .24, paintedWall);
    const width = 2 * bay / Math.round(2 * bay / 20);
    for (let i = Math.floor((crop.x - middle) / width); middle + i * width < end; i++) {
        const x = middle + i * width;
        tile(rectangle(x, top, width, 10.5), '#705534', .88);
        tile(rectangle(x, top + .15, width, .71), '#c1a877', 1.18);
        const put: PlaceTile = (shape, color, depth) => tile(
            shape.map(([u, v]) => [x + u * width / 20, top + v]),
            color === 'rim' ? '#c1aa80' : '#91805e', depth);
        acanthus(put);
        overhang(rectangle(x, top + 9.38, width, 1.12), '#d2c29d', 1.23, { kind: 'soffit', reach: 3.7 });
    }
    for (let i = Math.floor((crop.x - middle + bay - 18) / (bay * 2)); middle + (2 * i - 1) * bay - 18 < end; i++) {
        const center = middle + (2 * i - 1) * bay;
        if (center + 18 >= crop.x) medallion(tile, center, top, badge ?? 'S');
    }
}

// Each block has a single trailing stem. Both sides of the
// scroll end at the same heights at the next construction joint.
// https://commons.wikimedia.org/wiki/File:Spring_Street_IRT_005.jpg
function acanthus(tile: PlaceTile) {
    const path = (offset: number): Point[] => Array.from({ length: 41 }, (_, i) =>
        [i / 2, 5.12 + offset - 3.42 * Math.sin(i * Math.PI / 20)]);
    tile([...path(-.78), ...path(.78).reverse()], 'accent', 1.14);
    tile([...path(-.32), ...path(.12).reverse()], 'rim', 1.49);
    for (const side of [-1, 1]) {
        const put: PlaceTile = (shape, color, depth) => tile(
            shape.map(([x, y]) => side === 1 ? [x + 10, y] : [10 - x, 10.24 - y]), color, depth);
        put([[.1, 5.12], [2.22, 6.63], [5.44, 7.49], [7.33, 6.87], [6.56, 7.88],
            [4.86, 8.69], [3.12, 8.22], [1.45, 7.18]], 'rim', 1.56);
        put([[2.14, 6.18], [1.46, 3.1], [.21, 1.9], [2.15, 2.3], [3.31, 3.8],
            [4.63, 2.96], [4.01, 4.52], [4.3, 5.79], [3.47, 5.33]], 'accent', 1.22);
        put([[.21, 1.9], [1.67, 2.14], [2.88, 3.49], [2.51, 4.84], [2.23, 3.72]], 'rim', 1.67);
        scroll(put, 5.88, 4.85, 2.29, -.63, 1);
    }
}

// The raised S ends in two square serifs. A user-supplied badge
// uses the same space between the blue leaves.
// https://commons.wikimedia.org/wiki/File:Spring_Street_003.JPG
function initial(place: PlaceTile) {
    const { curve, face } = letterCourses('S', 1, 0, true);
    curve([4.1, -4.61, 2.78, -3.83],
        [[1.16, -7.16, 1.69, -5.63], [-4.24, -6.25, -2.83, -5.43], [-4.24, -2.48, -2.83, -2.66]],
        [[-4.24, 1.85, -2.83, -.02], [3.2, -.22, 4.62, -2.01], [3.2, 3.03, 4.62, 2.71]],
        [[3.2, 5.86, 4.62, 6.72], [-1.78, 5.47, -1.4, 7.3], [-3.46, 2.75, -4.12, 4.34]]);
    place(face[0], 'letter');
    place(rectangle(3.35, -6.18, .84, 3.18), 'letter');
    place(rectangle(-4.46, 2.45, 1.05, 3.78), 'letter');
}

function medallion(tile: WallTile, x: number, y: number, badge: string) {
    const profile = (r: number): Point[] => Array.from({ length: 37 }, (_, i) => {
        const t = i * Math.PI / 36;
        return [x + r * Math.cos(t), y + 9 + r * Math.sin(t)];
    });
    tile(rectangle(x - 16.6, y, 33.2, 19.5), '#a18962', 1);
    tile(rectangle(x - 12.75, y + 19.5, 25.5, 6.73), '#b09c78', 1);
    for (const [r, color, depth] of [[16.8, '#55442c', 1.32], [16.24, '#d6ba84', 1.79],
        [15.43, '#9e885b', 1.49], [14.84, '#483a28', 1.27], [14.26, '#294566', 1.25]] as const) {
        const top = y + 16.8 - r;
        tile([[x - r, y + 8.8], [x - r * .7, y + 4], [x - r * .54, top + .86], [x, top],
            [x + r * .54, top + .86], [x + r * .7, y + 4], [x + r, y + 8.8], ...profile(r)], color, depth);
    }
    for (const side of [-1, 1]) {
        const gold: PlaceTile = shape => tile(shape.map(([u, v]) => [x + u * side, y + v]), '#ddc493', 2.25);
        scroll(gold, 12.79, 7.49, 3.02, .11);
        scroll(gold, 4.04, 2.41, 2.09, -.94);
        scroll(gold, 2.63, 22.18, 2.21, 1.42, -1);
        const leaf: PlaceTile = (shape, color) => tile(shape.map(([u, v]) => [x + u * side, y + v]),
            color === 'rim' ? '#6a8090' : '#192e47', 1.86);
        scroll(leaf, 8.21, 6.57, 1.22, 1.34);
        leaf([[3.8, 22.5], [7.66, 18.5], [9.41, 14.4], [9.69, 11], [8.19, 8.81],
            [11.7, 10.18], [13.01, 10.05], [10.16, 16.16], [7.18, 20.1]], 'accent');
        for (const [a, b] of [[6, 20.53], [8.46, 17.04], [9.71, 13.25]]) {
            leaf([[a, b], [a - .77, b - 2.49], [a - 2.18, b - 3.45], [a - .34, b - 2.95],
                [a + .46, b - 1.76], [a + .4, b - .57]], 'rim');
        }
    }
    const detail: PlaceTile = shape => tile(shape.map(([a, b]) => [x + a, y + 12.16 + b]), '#ead8a8', 2.46);
    if (badge === 'S') initial(detail);
    else {
        const line = typeset(badge, 'dual', true);
        placeLine(line, 0, 0, Math.min(12 / 16, 16 / line.width), detail);
    }
}
