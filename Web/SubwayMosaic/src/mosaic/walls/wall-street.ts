import { brick, glassTile, random } from '../../rendering/geometry.ts';
import { paintedWall, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { brickwork } from './brickwork.ts';
import { ceilingPanels } from './ceiling.ts';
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
            brickwork(context, { x: sign.x, y: sill + 5.4, width: 16, height: 3.7 }, {
                color: '#ad733d', elevation: .4, surface: 'granite',
            });
        },
    };
}

function course({ crop, sign, tile }: WallContext, top: number, rows: number) {
    const finish = { surface: 'smalti', glass: glassTile(.9, .059) } as const;
    for (let j = 0; j < rows; j++) {
        const start = sign.x + (j % 2) * .48;
        for (let i = Math.floor((crop.x - start) / .96); start + i * .96 < crop.x + crop.width; i++) {
            tile(brick(start + i * .96, top + j * .9, .96, .9), '#818769', 0, finish);
        }
    }
}

function ceiling(context: WallContext, bottom: number) {
    // A tight crop can stop below both beams. Their shadows and
    // water stains still reach the glass inside the frame.
    const { sign, tile, overhang, stencil } = context;
    const center = sign.x + sign.width / 2;
    ceilingPanels(context, bottom, '#c2b8a1', .39);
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
