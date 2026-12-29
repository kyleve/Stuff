import { glassTile, random, rectangle } from '../../rendering/geometry.ts';
import { paintedWall, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { irtArea, irtWall } from './irt.ts';
import { stoneTop } from './stone.ts';

const pitch = 4.5;

// Both tablets hang below a band of green glass. In the original
// bay the band widens into the pilasters of the stockade relief.
// https://commons.wikimedia.org/wiki/File:Wall_Street_IRT_003.JPG
// https://commons.wikimedia.org/wiki/File:Wall_Street_Mosaic_Tile_002.jpg
export function wallStreet(id: 'stockade' | 'wallGreen', subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const green = id === 'wallGreen';
    const edge = green ? 12 : 40;
    const top = sign.y - (green ? 9 : 6);
    const area = {
        x: bounds.x - edge, y: top, width: bounds.width + 2 * edge,
        height: bounds.y + bounds.height + 9 - top,
    };
    if (!green) {
        const platform = irtArea(id, subject);
        return { area, grid: 'brick', pitch, platform, draw: context => irtWall(id, { ...context, area: platform }) };
    }
    const y = sign.y - 28;
    const sill = stoneTop(subject, pitch, 9);
    return {
        area, grid: 'brick', pitch,
        platform: { ...area, y, height: sill + 21 - y },
        draw(context) {
            course(context, sign.y - pitch, 5);
            ceiling(context, sign.y - 3 * pitch);
            if (sill >= context.crop.y + context.crop.height) return;
            course(context, sill, 6);
            base(context, sill + 5.4);
        },
    };
}

function course({ crop, sign, tile }: WallContext, top: number, rows: number) {
    const finish = { surface: 'smalti', glass: glassTile(.9, .059) } as const;
    for (let j = 0; j < rows; j++) {
        const start = sign.x + (j % 2) * .46;
        for (let i = Math.floor((crop.x - start) / .96); start + i * .96 < crop.x + crop.width; i++) {
            tile(rectangle(start + i * .96, top + j * .9, .96, .9), '#818769', 0, finish);
        }
    }
}

function ceiling({ sign, crop, tile, overhang, stencil }: WallContext, bottom: number) {
    if (bottom <= crop.y) return;
    const center = sign.x + sign.width / 2;
    const x = crop.x - 1, width = crop.width + 2;
    tile(rectangle(x, crop.y - 1, width, bottom - crop.y + 1), '#c2b8a1', .39, paintedWall);
    const roll = random(187);
    for (const joint of [center - 45, center + 51]) {
        for (let i = 0; i < 18; i++) {
            const a = joint + roll() * 3.12;
            const depth = 2.4 + roll() * 7;
            stencil([[a - .15, bottom], [a + .3, bottom], [a + .42, bottom + depth * .52],
                [a + .19, bottom + depth], [a, bottom + depth * .68]], '#e0d1b6');
        }
        const shift = (joint - center) * .21;
        overhang([[joint - 5 + shift, bottom - 27], [joint + 5 + shift, bottom - 27],
            [joint + 4, bottom], [joint - 4, bottom]], '#a59885', .73, { kind: 'soffit', reach: 12 });
        tile([[joint + shift, bottom - 27], [joint + 4 + shift, bottom - 27],
            [joint + 4, bottom], [joint + 1.1, bottom]], '#857b6a', .86, paintedWall);
    }
}

function base({ sign, crop, tile }: WallContext, top: number) {
    for (let row = 0; top + row * 3.7 < crop.y + crop.height; row++) {
        const origin = sign.x + (row % 2) * 8;
        for (let i = Math.floor((crop.x - origin) / 16); origin + i * 16 < crop.x + crop.width; i++) {
            tile(rectangle(origin + i * 16, top + row * 3.7, 16, 3.7), '#ad733d', .4, 'granite');
        }
    }
}
