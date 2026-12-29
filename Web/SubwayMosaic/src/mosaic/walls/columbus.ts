import { random, rectangle } from '../../rendering/geometry.ts';
import type { Wall, WallContext, WallSubject } from './geometry.ts';
import { ceilingPanels } from './ceiling.ts';
import { stoneTop } from './stone.ts';

const course = 4.5;

// The subway brick meets a rounded stone cap seven courses below
// the panel. An added exit can push that joint further down the wall.
// https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg
export function columbusWall(subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const low = bounds.y + bounds.height;
    const sill = stoneTop(subject, course, 7);
    const area = { x: bounds.x - 9, y: sign.y - course, width: bounds.width + 18, height: low - sign.y + 3 * course };
    return {
        area, pitch: course, grid: 'brick',
        platform: { ...area, y: sign.y - 40, height: sill + 54 - sign.y },
        draw(context) {
            cap(context, sill);
            beam(context);
        },
    };
}

function cap({ crop, sign, tile, stencil }: WallContext, y: number) {
    const bottom = crop.y + crop.height;
    if (bottom < y) return;
    const start = sign.x + sign.width / 2 - 20;
    const span = 54;
    for (let i = Math.floor((crop.x - start) / span); start + i * span < crop.x + crop.width; i++) {
        const left = start + i * span;
        const roll = random(405 + i);
        tile(rectangle(left, y, span, 6.02), '#998e7e', .76, 'granite');
        for (let j = 0; j < 72; j++) {
            const x = left + roll() * (span - 7);
            const d = roll() * 2.6, a = 1.3 + 3.3 * roll();
            stencil([[x, y + 6], [x + a, y + 2.41], [x + a + d, y + 1.5],
                [x + a * .61, y + 4.8]], roll() < .53 ? '#a4a19f' : '#cacaca');
        }
        tile(rectangle(left, y + .02, span, 1.64), '#aea599', .91, 'granite');
        tile(rectangle(left, y + 1.54, span, .38), '#d6cebb', 1.1, 'plaster');
        tile(rectangle(left, y + 6, span, .54), '#644a33', .93, 'plaster');
    }
    for (let row = 0; y + 6.54 + row * course < bottom; row++) {
        const offset = start + (row % 2) * 8;
        for (let i = Math.floor((crop.x - offset) / 16); offset + i * 16 < crop.x + crop.width; i++) {
            tile(rectangle(offset + i * 16, y + 6.54 + row * course, 16, course), '#6b3c23', .48);
        }
    }
}

// The projecting beam shades the middle of the name. At its right
// joint the brown streaks continue onto the first white courses.
// https://commons.wikimedia.org/wiki/File:2026-11-18_10_57_06_The_tile_sign_next_to_the_platform_of_the_59th_Street_-_Columbus_Circle_stop_on_the_IRT_Broadway_-_Seventh_Avenue_Line_in_Manhattan,_New_York_City,_New_York.jpg
function beam(context: WallContext) {
    const { crop, tile, overhang, stencil, sign } = context;
    const cx = sign.x + sign.width / 2;
    const lip = sign.y - 6.2;
    const roll = random(125);
    const cut = (x: number, y: number, w: number, h: number) => rectangle(cx + x, lip + y, w, h);
    for (let i = 0; i < 19; i++) {
        const x = cx + (i < 5 ? 41.06 : 46.12) + 2.4 * roll();
        const reach = 1.13 + roll() * 5.54;
        stencil([[x - .08, lip - 1], [x + .14, lip - 1], [x + .08, lip + reach * .47],
            [x + .12, lip + reach], [x, lip + reach - .09]], i % 3 ? '#dacea8' : '#d6ba93');
    }
    overhang([[cx - 61, lip - 11], [cx + 64, lip - 11], [cx + 50, lip], [cx - 46, lip]],
        '#9b8871', 1.25, { kind: 'soffit', reach: 17.1 });
    tile(cut(-46, -.37, 96, .62), '#534130', 1.31, 'steel');
    tile([[cx - 38, lip - 10], [cx - 37.26, lip - 10], [cx - 34, lip], [cx - 34.32, lip]],
        '#665540', 1.34, 'plaster');
    // The stain fans out along the underside rather than continuing
    // vertically. Thin, broken washes retain the grain of the concrete.
    for (let i = 0; i < 53; i++) {
        const h = .35 + roll() * 7.91;
        const x = cx + 46 + h - (roll() + roll() - .83) * 6.89;
        stencil([[x, lip - h], [x - .68, lip - h - .11], [x + roll() * .86, lip - h - .65],
            [x + roll() * 2, lip - h - 1.04], [x + .62, lip - h - roll() * .48]],
            i % 3 ? '#d8be95' : '#b58457');
    }
    const pipes = [1.87, 2.69, 4.31].map((diameter, row) => ({ diameter, top: -22 - row * 4.1 }));
    ceilingPanels(context, lip - 20, '#30281e', .1, (x, width) => {
        const span = (y: number, height: number) => rectangle(x, lip + y, width, height);
        tile(span(-20, 11.2), '#4f4436', 1.44, 'steel');
        tile(span(-20, 1.94), '#211b16', 1.56, 'plaster');
        tile(span(-9.27, .55), '#958b74', 1.64, 'steel');
        for (const { diameter, top } of pipes) {
            tile(span(top - .7, diameter + 1.08), '#282018', 1.7, 'plaster');
            tile(span(top, diameter), '#706254', 1.78, 'steel');
            tile(span(top + diameter * .51, diameter * .31), '#928374', 1.88, 'plaster');
        }
    });
    tile(cut(56, -9.02, 5.7, 2.68), '#302823', 1.81, 'steel');
    tile(cut(57, -7.09, 3.54, 1.72), '#211814', 1.85, 'steel');
    tile(cut(57.51, -6.09, 2.17, .48), '#755e48', 1.89, 'steel');
    for (const { diameter, top } of pipes) {
        const start = 17 + Math.floor((crop.x - cx - 17) / 54) * 54;
        for (let x = start; x < crop.x + crop.width - cx; x += 54) {
            tile(cut(x, top - .42, 2.15, diameter + .97), '#453a32', 1.95, 'steel');
            tile(cut(x + .25, top - .32, 1.12, diameter + .84), '#998776', 1.99, 'steel');
        }
    }
}
