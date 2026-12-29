import { glassTile, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { letterCuts } from '../ind-cuts.ts';
import { firedNumber } from './eighth-marker.ts';
import { ironGate } from './iron-gate.ts';
import { midtownWalls } from './midtown-catalog.ts';
import { platformView, type Projection } from './perspective.ts';
import { stoneBase, stoneTop } from './stone.ts';

export function chelseaWall(subject: WallSubject): Wall {
    const ground = stoneTop(subject, pitch, 11);
    return { area: subject.bounds, grid: 'square', pitch, draw(context) {
        traces(context, ground);
        stoneBase(context, pitch, ground, { height: 1.5, granite: '#272223' });
    } };
}

// Pale tide marks follow the bottom of the gold border. Below the
// arrow there are many tiny chips, particularly close to the floor.
// https://commons.wikimedia.org/wiki/File:IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg
// https://commons.wikimedia.org/wiki/File:Mosaic_at_23rd_Street_station_(8th_Ave),_June_12_2026.jpg
function traces({ sign, stencil }: WallContext, ground: number) {
    const roll = random(2308);
    const foot = sign.y + sign.height;
    const center = sign.x + sign.width / 2;
    const point = (u: number, v: number): Point => [center + u * pitch, foot + v * pitch];
    for (const [x, y, width] of [[-8.62, -2.88, .38], [-6.02, .1, .72], [-4.45, .05, .66], [-3, .19, .95],
        [-3.67, 1.57, .36], [-.35, 2.98, .47], [1.66, .9, .48], [3.38, 1.49, .19], [9.14, -3.43, .74]]) {
        const rim = Array.from({ length: 20 }, (_, i) => {
            const t = Math.PI * i / 19;
            return point(x + width * Math.cos(t), y + width * (.1 * Math.sin(3 * t) + .19 * Math.sin(t) + .16 * roll()));
        });
        const inner = rim.map(([a, b]): Point => [a, b - (.047 + .071 * roll()) * pitch]);
        stencil([...rim, ...inner.reverse()], '#e1cdbc');
    }
    const depth = Math.min(10, (ground - foot) / pitch - .12);
    for (let i = 0; i < 218; i++) {
        const x = roll() * 42 - 21;
        const y = .21 + (depth - .21) * roll() ** .62;
        const r = .009 + .04 * roll() ** 5;
        stencil([point(x - r, y), point(x - r, y - r), point(x + .83 * r, y - .61 * r),
            point(x + 1.15 * r, y + r), point(x, y + 1.49 * r)], i % 4 ? '#999290' : '#5c4330');
    }
}

// The small tablet runs from the right post to the eighth column
// of white squares. More gold has worn off nearest the gate.
// https://commons.wikimedia.org/wiki/File:23rd_St_IND_Eighth_Av_td_(2018-11-23)_07_-_Women%27s_Bathroom.jpg
function smallTablet({ sign, tile }: WallContext, x: number) {
    const roll = random(2018);
    const unit = 2 * pitch / 11;
    const glass = { surface: 'smalti', glass: glassTile(unit, .073) } as const;
    const place = (shape: Polygon, color: string) =>
        tile(shape.map(([u, v]) => [x + u * unit, sign.y + v * unit]), color, 0, glass);
    for (let j = 0; j < 11; j++) {
        for (let i = 0; i < 44; i++) {
            const fade = roll() + .45 * (i / 44) - .09 * (j / 11);
            place(rectangle(i, j, 1, 1), fade > .69 ? '#b77c30' : fade > .48 ? '#b19768' : '#bbaa8c');
        }
    }
    const { face, box, slash, stroke } = letterCuts();
    slash(1, 2, 3.24, 9, 1);
    slash(3.24, 9, 5, 3.1, 1);
    slash(5, 3.1, 6.76, 9, 1);
    slash(6.76, 9, 9, 2, 1);
    stroke(21, 1, t => {
        const a = 2 * Math.PI * t;
        const point = (r: number): Point => [14 + r * Math.cos(a), 5.5 + r * Math.sin(a)];
        return [point(2.5), point(3.5)];
    });
    box(19, 2, 1, 7);
    slash(19, 2, 22, 9, 1);
    slash(22, 9, 25, 2, 1);
    box(25, 2, 1, 7);
    box(28, 2, 1, 7);
    box(29, 2, 5, 1);
    box(29, 5, 4, 1);
    box(29, 8, 5, 1);
    box(35, 2, 1, 7);
    slash(35, 2, 41, 9, 1);
    box(41, 2, 1, 7);
    for (const piece of face) place(piece, '#e9e0d4');
}

function doorway(context: WallContext, right: number, floor: number) {
    const { sign, tile, stencil } = context;
    const bottom = (floor - sign.y) / pitch;
    const point = (u: number, v: number): Point => [right + u * pitch, sign.y + v * pitch];
    const plate = (u: number, v: number, w: number, h: number, color: string, z: number) =>
        tile(rectangle(...point(u, v), w * pitch, h * pitch), color, z, 'plaster');

    // The dark slats and the recessed door show through the bars.
    plate(-9.8, -1, 9.8, bottom + 1, '#28221b', -.9);
    plate(-9.22, -.21, 8.58, bottom - .05, '#837356', -.7);
    plate(-8.58, .07, 7.9, bottom - .43, '#b5ab90', -.56);
    plate(-6.13, 2.59, 5.21, 3.42, '#17151a', -.48);
    for (let i = 0; i < 12; i++) plate(-6, 2.72 + i * .27, 4.95, .074, '#a0988c', -.28);
    plate(-9.8, -.8, 9.72, .36, '#876344', .08);
    const roll = random(2318);
    for (const [v, length] of [[1.93, 8.69], [10.86, 4.5]]) {
        for (let i = 0; i < 31; i++) {
            const u = .11 + .92 * roll();
            const end = v + (.03 + roll() ** 3) * length;
            stencil([point(u - .12, v), point(u, v), point(u + .12, end), point(u, end - .06)],
                i % 6 ? '#d7cac0' : '#b69678');
        }
    }
    ironGate(context, right, bottom);
    plate(-.97, 8.26, 1.03, 1.55, '#252321', 1.74);
    for (const u of [-.64, -.4]) plate(u, 8.72, .082, .4, '#c9c4af', 1.82);
    plate(-.7, 8.99, .5, .49, '#908978', 1.9);
    plate(-.67, 9.04, .41, .31, '#efe4cb', 2);
}

// The short outlet turns back toward the left corner of the name.
// https://commons.wikimedia.org/wiki/File:23rd_St_IND_Eighth_Av_td_(2018-11-23)_06.jpg
function conduits({ sign, tile, crop, overhang }: WallContext, view: Projection) {
    const center = sign.x + sign.width / 2;
    const world = (shape: Polygon) => shape.map(([u, v]): Point => [center + u * pitch, sign.y + v * pitch]);
    const metal = (shape: Polygon, color: string, z: number) => tile(world(shape), color, z, 'plaster');
    const plate = (u: number, v: number, w: number, h: number, color: string, z: number) =>
        metal(rectangle(u, v, w, h), color, z);
    const run = 10.1;
    const first = Math.floor(((crop.x - center) / pitch - 1.3) / run);
    const top = (view.horizon - sign.y) / pitch;
    const far = (crop.y - sign.y) / pitch;
    for (let u = first * run + 1.3; center + u * pitch < crop.x + crop.width; u += run) {
        overhang(world(rectangle(u, -12.32, run, 6)), '#181417', .42, { kind: 'soffit', reach: .85 * pitch });
        for (let v = -12.32; v > far; v -= 6) plate(u, v - 6, run, 6, '#181417', .42);
        const project = (x: number, scale: number): Point => [x * scale, top - (6.32 + top) * scale];
        metal([[u - 1, -6.32], [u, -6.32], project(u, 1.4), project(u - 1, 1.4)], '#4e4437', .52);
        plate(u, -7.25, run, .23, '#665e52', .61);
        plate(u, -7.19, run, .06, '#a29889', .69);
        overhang(world(rectangle(u, -6.83, run, .48)), '#48423d', .9,
            { kind: 'rail', drop: .35 * pitch, penumbra: .19 * pitch });
        plate(u, -6.74, run, .28, '#999385', 1);
        plate(u, -6.65, run, .078, '#d1caba', 1.14);
        plate(u - .13, -6.94, .26, .77, '#413b36', 1.25);
        plate(u - .08, -6.88, .16, .53, '#938978', 1.34);
    }
    function edge(r: number): Point[] {
        const bend = Array.from({ length: 13 }, (_, i): Point => {
            const angle = i * Math.PI / 24;
            return [-3.4 + r * Math.cos(angle), -4.14 + r * Math.sin(angle)];
        });
        return [[-3.4 + r, -6.42], ...bend, [-7.1, -4.14 + r]];
    }
    plate(-7.18, -3.04, .69, .81, '#665c4e', .68);
    plate(-7.11, -2.99, .6, .57, '#b6a999', .77);
    metal([...edge(1.22), ...edge(1.56).reverse()], '#413931', 1.4);
    metal([...edge(1.25), ...edge(1.47).reverse()], '#ac9f8c', 1.47);
    metal([...edge(1.31), ...edge(1.37).reverse()], '#ece4cd', 1.55);
    for (const u of [-6.31, -3.86]) {
        plate(u, -2.98, .18, .64, '#484138', 1.61);
        plate(u + .05, -2.92, .09, .35, '#c3b699', 1.7);
    }
}

// https://commons.wikimedia.org/wiki/File:23rd_St_IND_Eighth_Av_td_(2018-11-23)_05.jpg
export function gatedWall(subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const ground = stoneTop(subject, pitch, 11);
    const floor = ground + 1.5 * pitch;
    // Keep the little tablet clear of even a long custom caption.
    const post = Math.min(-16, Math.floor((bounds.x - sign.x) / pitch) - 11);
    const x = sign.x + post * pitch;
    const view = platformView(subject, floor, pitch, { distance: 28, eyeHeight: 10.5, paving: '#392d28' });
    const close = sign.y - 1.1 * pitch;
    const top = sign.y - 8.4 * pitch;
    const left = x - 14 * pitch;
    return {
        area: { x: bounds.x - pitch, y: close, width: bounds.width + 2 * pitch,
            height: bounds.y + bounds.height + .52 * pitch - close },
        platform: { x: left, y: top, width: bounds.x + bounds.width + 7 * pitch - left, height: floor + 1.6 * pitch - top },
        grid: 'square', pitch, horizon: view.horizon,
        replacement(column, row) {
            if (row >= -5 && row < 0 && column >= post && column < post + 5) {
                return { color: '#f6f3f3', surface: { surface: 'satin', grout: [68, 57, 51] } };
            }
        },
        draw(context) {
            traces(context, ground);
            stoneBase(context, pitch, ground, { height: 1.5, granite: '#695d4c' }, view);
            conduits(context, view);
            if (context.crop.x < x + 8.25 * pitch) {
                smallTablet(context, x + .23 * pitch);
                doorway(context, x, floor);
                firedNumber(context, context.badge || midtownWalls.chelseaGate.badge, x - 11 * pitch, sign.y + pitch);
            }
        },
    };
}
