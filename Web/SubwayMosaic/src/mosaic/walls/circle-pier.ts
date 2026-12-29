import { brick, random, rectangle, type Point } from '../../rendering/geometry.ts';
import { bandLine } from '../ind-band.ts';
import { backgrounds } from './catalog.ts';
import { ceilingPanels } from './ceiling.ts';
import type { Wall, WallContext, WallSubject } from './geometry.ts';
import { stoneTop } from './stone.ts';

const course = 4.5;
const olive = '#474e39';
const ochre = '#996f32';

// The straight view gives the spacing above and below the glass.
// In the view along the platform the number interrupts the molding
// to the left. Leave room for it even beside an added pair of arrows.
// https://commons.wikimedia.org/wiki/File:Columbus_Circle_IRT_003.JPG
// https://commons.wikimedia.org/wiki/File:Columbus_Circle_IRT_004.JPG
export function circlePier(subject: WallSubject): Wall {
    const { bounds, sign } = subject;
    const pier = Math.min(sign.x - 14 * course, bounds.x - 8 * course);
    const top = sign.y - 4.12 * course;
    const sill = stoneTop(subject, course, 6);
    const area = {
        x: pier - course, width: bounds.x + bounds.width - pier + 3 * course,
        y: top, height: bounds.y + bounds.height - top + 3 * course,
    };
    return {
        area, pitch: course, grid: 'brick',
        platform: { ...area, y: top - 4 * course, height: sill - top + 11 * course },
        draw(context) {
            molding(context, top);
            marble(context, sill);
            number(context, pier, top, sill);
        },
    };
}

function molding(context: WallContext, top: number) {
    const { crop, sign, tile } = context;
    if (crop.y > sign.y) return;
    ceilingPanels(context, top, '#e0d7bd', .24);
    if (crop.y < top) {
        // The ends of two beams stand out from the ceiling over
        // the name. Their undersides narrow toward the wall.
        for (const side of [-1, 1]) {
            const x = sign.x + sign.width / 2 + side * 10 * course;
            const cornice = (dx: number, dy: number): Point => [x + side * dx, top - dy];
            tile([cornice(-8, 4), cornice(7, 4), cornice(27, 36), cornice(7, 36)], '#c1b394', .44, 'plaster');
            tile([cornice(-6, 6), cornice(6, 6), cornice(27, 36), cornice(7, 36)], '#8c826f', .61, 'plaster');
            tile([cornice(-6, 6), cornice(7, 36), cornice(7, 48), cornice(-6, 15)], '#bcb49b', .54, 'plaster');
        }
    }
    const width = 4.18 * course;
    const start = sign.x - .44 * course;
    for (let i = Math.floor((crop.x - start) / width); start + i * width < crop.x + crop.width; i++) {
        const x = start + i * width;
        tile(rectangle(x, top, width, 3.58 * course), olive, .68, 'satin');
        for (const lip of [top, top + 2.92 * course]) {
            tile(rectangle(x, lip, width, .66 * course), '#2d3024', .82, 'faience');
            tile(rectangle(x, lip + .53, width, .98), '#505041', 1.12, 'faience');
            tile(rectangle(x, lip + 1.78, width, .71), '#414436', 1.09, 'faience');
        }
    }
}

function marble({ crop, sign, tile, stencil }: WallContext, y: number) {
    const bottom = crop.y + crop.height;
    if (bottom <= y) return;
    const origin = sign.x + sign.width / 2 - 2.63 * course;
    const slab = 12 * course;
    for (let i = Math.floor((crop.x - origin) / slab); origin + i * slab < crop.x + crop.width; i++) {
        const x = origin + i * slab;
        const roll = random(635 + i);
        tile(rectangle(x, y, slab, 9.44), '#b8b8b5', .78, 'granite');
        for (let j = 0; j < 72; j++) {
            const left = x + roll() * (slab - 12);
            const h = roll() * 6, u = .47 + roll() * 3;
            stencil([[left, y + h + 3], [left + 3, y + h + 1.69], [left + 6 + u, y + h],
                [left + 4.41, y + h + 1.04]], j % 5 ? '#b9bfca' : '#8b8c8f');
        }
        tile(rectangle(x, y, slab, .5), '#d5d1c7', 1, 'granite');
        tile(rectangle(x, y + 9.44, slab, .63), '#54341c', .71, 'plaster');
    }
    const width = 3.8 * course;
    for (let row = 0; y + 10 + row * 3.4 < bottom; row++) {
        const start = origin + (row % 2) * width / 2;
        for (let i = Math.floor((crop.x - start) / width); start + i * width < crop.x + crop.width; i++) {
            tile(brick(start + i * width, y + 10 + row * 3.4, width, 3.4), ochre, .4, 'satin');
        }
    }
}

function number({ crop, tile, badge }: WallContext, x: number, top: number, sill: number) {
    const width = 6.5 * course, height = 7.24 * course;
    if (x + width < crop.x || x > crop.x + crop.width) return;
    const foot = top + height;
    // The same yellow brick runs across the base below the stone.
    const heightToBase = sill + 10 - foot;
    const rows = Math.round(heightToBase / 3.4);
    const step = heightToBase / rows;
    for (let row = 0; row < rows && foot + row * step < crop.y + crop.height; row++) {
        const at = foot + row * step;
        const half = width / 3;
        tile(brick(x + row % 2 * half, at, 2 * half, step), '#c7a46b', .65, 'satin');
        tile(rectangle(row % 2 ? x : x + 2 * half, at, half, step), '#cfac78', .65, 'satin');
    }
    tile(rectangle(x, top, width, height), '#272b21', 1.36, 'faience');
    tile(rectangle(x + .4, top + .32, width - .8, height - 2.18), '#7d866f', 1.53, 'plaster');
    tile(rectangle(x + .4, foot - 1.81, width - .8, 1.72), '#66684b', 1.5, 'faience');

    const { letters, width: span } = bandLine(badge || backgrounds.columbus.badge);
    const run = span + .26 * (letters.length - 1);
    const scale = width * Math.min(.082, .84 / run);
    const left = x + (width - run * scale) / 2;
    for (const [i, { glyph, x: start }] of letters.entries()) {
        for (const shape of glyph.face) {
            const piece = shape.map(([u, v]): Point =>
                [left + (start + .26 * i + u) * scale, top + (1.69 + v * .592) * course]);
            tile(piece.map(([u, v]) => [u + .61, v + .42]), '#3d3b31', 1.59, 'plaster');
            tile(piece, '#fffdee', 1.96, 'faience');
        }
    }
}
