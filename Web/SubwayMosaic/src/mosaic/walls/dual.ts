import { glassTile, rectangle } from '../../rendering/geometry.ts';
import { brickwork } from './brickwork.ts';
import { backgrounds } from './catalog.ts';
import { closeBench } from './close-bench.ts';
import { platformView, type Projection } from './perspective.ts';
import { prince } from './prince-frieze.ts';
import { pedestrians } from './prince-inlays.ts';
import { stoneBase, stoneTop } from './stone.ts';
import { boards } from './wood.ts';
import {
    diamond, friezePanels, glassBed, jointOverlap, limewashed, paintedWall, type Wall, type WallContext, type WallSubject, type WallTile,
} from './geometry.ts';

// Each repeat is measured in that station's own frieze tesserae. Leave
// enough white courses below the frieze for any pendant to clear the name.
const bands = {
    prince: { unit: .75, columns: 111, rows: 24, gap: 9, draw: prince },
    cypress: { unit: 2.25, columns: 36, rows: 10, gap: 9, draw: cypress },
};
type DualWall = keyof typeof bands;
const pitch = 4.5;

export function dualWall(id: DualWall | 'princeBench', subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const { unit, rows, gap } = bands[id === 'cypress' ? 'cypress' : 'prince'];
    const y = sign.y - gap - rows * unit;
    const bottom = bounds.y + bounds.height + (id === 'cypress' ? 4.5 : 10);
    const area = { x: bounds.x - gap, y, width: bounds.width + 2 * gap, height: bottom - y };
    if (id === 'cypress') return { area, grid: 'square', pitch: 9, draw: context => frieze(id, context) };

    // Below the white surround, twelve brick courses reach the blue
    // stripe. Two more sit between the stripe and the stone base.
    // https://commons.wikimedia.org/wiki/File:Prince_Street_Station_Mosaic_Tile_001.jpg
    const band = stoneTop(subject, pitch, 12, 6);
    const base = band + 6 + 2 * pitch;
    const stone = { height: 2, granite: '#887d6a' };
    const platform = backgrounds[id].base;
    const bench = 'bench' in platform ? platform.bench : undefined;
    const floor = base + stone.height * pitch;
    const projection = platformView(subject, floor, pitch, platform.view);
    const seat = bench && closeBench(projection, bench.offset, boards[bench.finish], bench.timber);
    const span = bands.prince.columns * unit;
    const center = sign.x + sign.width / 2;
    // Leave the paired initial plaques, one and a half repeats
    // from the center, inside the narrowest full platform crop.
    const clearance = bench ? 22 * pitch : gap;
    const left = Math.min(bounds.x - clearance, center - span * 1.78);
    const right = Math.max(bounds.x + bounds.width + clearance, center + span * 1.78);
    const top = y - 4.55 * pitch;
    return {
        area, grid: 'brick', pitch, horizon: projection.horizon,
        platform: { x: left, y: top, width: right - left, height: (seat?.bottom ?? floor + 2 * pitch) + 1.5 * pitch - top },
        draw(context) {
            // The diamond pendants interrupt the white mitered frame.
            princeFrame(context, id);
            princeCeiling(context, span, projection, floor);
            frieze('prince', context);
            princeBand(context, band);
            stoneBase(context, pitch, base, stone, projection);
            if (seat && context.crop.y + context.crop.height >= seat.top - jointOverlap) seat.draw(context);
        },
    };
}

function frieze(id: DualWall, context: WallContext) {
    const { crop, area, sign, tile } = context;
    const { unit, columns, draw } = bands[id];
    const span = unit * columns;
    const glass = id === 'prince' ? { surface: 'smalti', glass: glassTile(unit, .132) } as const : undefined;
    const start = sign.x + sign.width / 2;
    const panels = friezePanels(crop, start, span);
    if (id === 'prince') {
        for (const { left } of panels) glassBed(context, left, area.y, span, bands.prince.rows * unit);
    }
    for (const { left, index: i } of panels) {
        draw((shape, color, level, finish) => {
            if (shape.every(([x]) => left + x * unit < crop.x) ||
                shape.every(([x]) => left + x * unit > crop.x + crop.width)) return;
            tile(shape.map(([x, y]) => [left + x * unit, area.y + y * unit]), color, level, finish ?? glass);
        }, i, context.badge);
    }
}

// Prince St, nycsubway.org/perl/show?127025. White corner joints run at
// 45 degrees into the tablet. The checked line is a separate inlay below.
function princeFrame(context: WallContext, id: 'prince' | 'princeBench') {
    const { tile, crop, sign, bounds, white } = context;
    const { x, y, width, height } = sign;
    const h = pitch;
    const across = Math.round(width / (2 * h)), down = Math.round(height / (2 * h));
    for (const side of [-1, 1]) {
        const row = side < 0 ? y : y + height;
        const col = side < 0 ? x : x + width;
        for (let i = 0; i < across; i++) {
            const a = x + width * i / across, b = x + width * (i + 1) / across;
            tile([[a, row], [b, row], [b + (i === across - 1 ? h : 0), row + side * h],
                [a - (i === 0 ? h : 0), row + side * h]], white);
        }
        for (let i = 0; i < down; i++) {
            const a = y + height * i / down, b = y + height * (i + 1) / down;
            tile([[col, a], [col, b], [col + side * h, b + (i === down - 1 ? h : 0)],
                [col + side * h, a - (i === 0 ? h : 0)]], white);
        }
    }
    // In the bay above the bench the checked line touches the
    // miter. The other tablet has another course of white bricks.
    const line = bounds.y + bounds.height + (id === 'princeBench' ? h : 2 * h) - .375;
    if (id === 'princeBench') pedestrians(context, pitch, line);
    for (let i = Math.floor(crop.x / 0.75); i * 0.75 < crop.x + crop.width; i++) {
        tile(rectangle(i * 0.75, line, 0.75, 0.75), i % 2 ? '#2b2632' : '#f9efdc');
    }
}

// The beam ends line up with the pendants. Their undersides
// converge on the same horizon as the bench and paving.
// https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG
function princeCeiling({ tile, overhang, area, crop }: WallContext, span: number, projection: Projection, floor: number) {
    const bottom = area.y;
    const end = bottom - 2.3 * pitch;
    const reach = 1.7 * pitch;
    // The beam can still shade the glass below a tight crop.
    if (crop.y >= end + 3 * reach) return;
    const { middle, distance, project } = projection;
    const bays = friezePanels(crop, middle, span);
    for (const { left } of bays) {
        for (let y = bottom; y > crop.y; y -= 50) {
            tile(rectangle(left - .15, y - 50, span + .3, 50.25), '#c0bbac', .02, limewashed);
        }
        tile(rectangle(left - .15, bottom - .43, span + .3, .56), '#d9ccac', .06, paintedWall);
    }

    const height = (floor - end) / pitch;
    // Like the paving, stop just short of the eye plane, far outside
    // the tallest crop. A moving endpoint would change the texture.
    const depth = distance * 127 / 128;
    for (const { index } of bays) {
        const x = (index + .5) * span / pitch;
        const inner = x - Math.sign(x) * 1.34;
        const soffit = (a: number, b: number) => [
            project(x + a, height, 0), project(x + b, height, 0),
            project(x + b, height, depth), project(x + a, height, depth),
        ];
        tile([project(inner, height, 0), project(inner, height + 1.85, 0),
            project(inner, height + 1.85, depth), project(inner, height, depth)], '#aea994', .32, limewashed);
        overhang(soffit(-1.34, 1.34), '#89836f', .47, { kind: 'soffit', reach });
        tile(soffit(-1.26, 1.26), '#a59e89', .53, limewashed);
        tile(soffit(1.22, 1.3), '#bdb6a0', .56, paintedWall);
    }
}

// Cypress Ave, nycsubway.org/perl/show?88867. Blue diamonds form a chain
// along either edge, with a green pendant under each larger gold diamond.
function cypress(tile: WallTile) {
    const blue = '#2c4588', clay = '#b66939', leaf = '#659441';
    for (const y of [0, 9]) {
        for (let x = 0; x < 36; x += 2) tile(rectangle(x, y, 2, 1), '#7c9477');
    }
    for (const left of [0, 20]) {
        for (let x = left; x < left + 16; x += 4) tile(rectangle(x, 3, 4, 4), '#ddc79e');
        for (let x = left; x < left + 16; x++) {
            for (const y of [1, 7]) {
                tile(rectangle(x, y, 1, 2), clay);
                diamond(tile, x + 0.5, y === 1 ? 1.5 : 8.5, 0.5, blue);
            }
        }
    }
    for (let i = 0; i < 6; i++) {
        const t = i * 4 / 6;
        for (const x of [14, 20]) tile(rectangle(x, 3 + t, 2, 4 / 6), clay);
        for (const y of [1, 7]) tile(rectangle(16 + t, y, 4 / 6, 2), clay);
    }
    for (const x of [14, 20]) {
        for (const y of [1, 7]) {
            tile(rectangle(x, y, 2, 2), '#dfc890');
            diamond(tile, x + 1, y + 1, 1, leaf);
        }
    }
    tile(rectangle(16, 3, 4, 4), blue);
    diamond(tile, 18, 5, 2, '#edbf49');
    diamond(tile, 18, 10, 1.2, leaf);
}

function princeBand(context: WallContext, top: number) {
    const { crop, sign, tile, white } = context;
    if (top > crop.y + crop.height) return;
    const unit = 1.5;
    const step = 2 * unit;
    brickwork(context, { x: sign.x, y: top + 4 * unit, width: 2 * pitch, height: pitch },
        { color: white, elevation: 0, rows: 2 });
    for (let i = Math.floor(crop.x / step); step * i < crop.x + crop.width; i++) {
        const start = step * i;
        tile(rectangle(start, top + unit - jointOverlap, step, 2 * unit + 2 * jointOverlap), '#687553');
        for (let j = 0; j < 2; j++) {
            const x = start + j * unit;
            for (const y of [top, top + 3 * unit]) tile(rectangle(x, y, unit, unit), '#22345b');
        }
    }
}
