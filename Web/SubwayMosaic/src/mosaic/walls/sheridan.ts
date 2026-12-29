import { glassTile, random, rectangle, type Point } from '../../rendering/geometry.ts';
import { backgrounds } from './catalog.ts';
import { friezePanels, glassBed, jointOverlap, type Wall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';
import { ceilingPanels } from './ceiling.ts';
import { closeBench } from './close-bench.ts';
import { platformView } from './perspective.ts';
import { stoneBase, stoneTop } from './stone.ts';
import { boards } from './wood.ts';

const pitch = 9;
const unit = pitch / 8;
const glass = { surface: 'smalti', glass: glassTile(unit, .078) } as const;
const clay = ['#b68879', '#be8976', '#c8988a', '#b0806a', '#c88a77', '#c38d79'];
const slate = ['#484b5c', '#52594f', '#6b717a', '#646775', '#565849'];
const amber = ['#f2dd9f', '#d3b97c', '#d5be81', '#c5af79'];

// The four arms turn around a small diamond of slate glass.
// Each of its diagonals continues in a thin gold return above and below.
// https://commons.wikimedia.org/wiki/File:Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg
function hourglass(tile: WallTile, sample: (glazes: string[]) => string) {
    for (const sy of [-1, 1]) {
        for (const sx of [-1, 1]) {
            const put: WallTile = (shape, color) => tile(shape.map(([x, y]) => [x * sx, 13.5 + y * sy]), color);
            const arm = (left: number, width: number, colors: string[]) => {
                const point = (i: number, edge: number): Point => [left + .6 * i + width * edge, 6.5 * i / 6];
                for (let i = 0; i < 6; i++) {
                    put([point(i, 0), point(i + 1, 0), point(i + 1, 1), point(i, 1)], sample(colors));
                }
            };
            arm(2, 1.04, slate);
            arm(3.04, .92, clay);
            arm(1.45, .55, ['#ebd494']);
            for (let row = 0; row < 6; row++) {
                const a = 1.45 + row * .6;
                const n = Math.ceil(a / 1.06);
                const point = (col: number, step: number): Point => [col * (a + step * .6) / n, (row + step) * 6.5 / 6];
                for (let i = 0; i < n; i++) {
                    put([point(i, 0), point(i + 1, 0), point(i + 1, 1), point(i, 1)], sample(amber));
                }
            }
        }
    }
    const point = (u: number, v: number): Point => [(u - v) * .7, 13.5 + (u + v) * 1.23];
    for (let i = -2; i < 2; i++) {
        for (let j = -2; j < 2; j++) {
            const core = Math.max(Math.abs(i + .5), Math.abs(j + .5)) < 1;
            tile([point(i, j), point(i + 1, j), point(i + 1, j + 1), point(i, j + 1)], core ? '#879084' : sample(slate));
        }
    }
}

function frieze(context: WallContext, top: number) {
    const { crop, sign, tile } = context;
    const span = 96 * unit;
    const axis = sign.x + sign.width / 2;
    const end = crop.x + crop.width;
    const panels = friezePanels(crop, axis, span);
    for (const { left } of panels) glassBed(context, left, top, span, 23 * unit);
    for (const { left, index: i } of panels) {
        const center = left + span / 2;
        const roll = random(1918 + i);
        const sample = (glazes: string[]) => glazes[Math.floor(roll() * glazes.length)];
        const put: WallTile = (shape, color) => {
            const cut = shape.map(([x, y]): Point => [center + x * unit, top + y * unit]);
            if (cut.every(([x]) => x < crop.x) || cut.every(([x]) => x > end)) return;
            tile(cut, color, 0, glass);
        };
        for (let row = 0; row < 23; row++) {
            for (let x = -48; x < 48;) {
                const plaque = row >= 2 && row <= 5;
                const step = plaque ? 1 : x === -48 && row % 2 ? .64 : .92 + roll() * .37;
                const next = x + step + .46 > 48 ? 48 : x + step;
                const column = (x + 48) % 8;
                let color = sample(clay);
                if (plaque && column !== 0) {
                    color = row === 2 || row === 5 ? '#2b2b3c'
                        : row === 4 && (column === 2 || column === 6) ? '#a7a97e' : '#515b45';
                }
                if (row === 7 || row === 19 || row > 20) color = sample(slate);
                put(rectangle(x, row, next - x, 1), color);
                x = next;
            }
        }
        hourglass(put, sample);
    }
}

// The conduit runs under the plaster joint, just above the glass.
// https://commons.wikimedia.org/wiki/File:IRT_Broadway-Seventh_Christopher_Street_Northbound_Platform.jpg
function ceiling(context: WallContext, top: number) {
    const { tile, crop, overhang, sign } = context;
    if (crop.y >= top) return;
    ceilingPanels(context, top + jointOverlap, '#a29989', .29, (x, width) => {
        overhang(rectangle(x, top - 3.22, width, 1.54), '#51463b', .6, { kind: 'ledge', reach: 2.5 });
        tile(rectangle(x, top - 3, width, .91), '#b5ab97', .85, 'plaster');
    });
    const start = sign.x + sign.width / 2 - 19;
    for (let i = Math.floor((crop.x - start - 2) / 54); start + i * 54 < crop.x + crop.width; i++) {
        const left = start + i * 54;
        tile(rectangle(left, top - 3.6, 1.14, 2.18), '#64594e', 1, 'steel');
        tile(rectangle(left + .21, top - 3.44, .57, 1.71), '#978573', 1.1, 'steel');
    }
}

export function sheridanWall(subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const { bench, view } = backgrounds.sheridan.base;
    const top = sign.y - pitch - 23 * unit;
    // Four white courses below the name, six pink, then the stone toe.
    // Move the bench down with that joint when an added exit needs space.
    const wainscot = stoneTop(subject, pitch, 4);
    const stone = { height: 2, granite: '#716557' };
    const curb = wainscot + 6 * pitch;
    const floor = curb + stone.height * pitch;
    const projection = platformView(subject, floor, pitch, view);
    const seat = closeBench(projection, bench.offset, boards[bench.finish], bench.timber);
    const area = { x: bounds.x - 2 * pitch, width: bounds.width + 4 * pitch, y: top, height: wainscot - pitch - top };
    const x = Math.min(area.x, seat.x - 2 * pitch);
    const y = top - pitch;
    return {
        area, pitch, grid: 'square', horizon: projection.horizon,
        platform: {
            x, y, width: Math.max(area.x + area.width, seat.x + seat.width + 2 * pitch) - x,
            height: seat.bottom + 2 * pitch - y,
        },
        replacement: (_, row) => sign.y + row * pitch >= wainscot ? { color: '#cc8b6a', surface: 'glazed' } : undefined,
        draw(context) {
            ceiling(context, top);
            if (context.crop.y < sign.y - pitch) frieze(context, top);
            stoneBase(context, pitch, curb, stone, projection);
            if (context.crop.y + context.crop.height > wainscot) seat.draw(context);
        },
    };
}
