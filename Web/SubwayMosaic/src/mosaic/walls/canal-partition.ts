import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import { captionInk, captionLetters } from '../caption.ts';
import { cutColumns } from '../ind/grid.ts';
import { disc, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';
import { platformEdge, platformHeight } from './platform-edge.ts';
import { platformView, type Projection } from './perspective.ts';

export interface Partition {
    kind: 'partition';
    frame: 'caption';
    above: number;
    below: number;
    distance: number;
    pier: string;
    // The notice and board are mounted at different heights above
    // the plinth. The overlap and striped repeat are in wall squares.
    noticeHeight: number;
    board: { height: number; overlap: number; repeat: number; phase: number };
}

// The tablet is on a short partition between the express tracks.
// The photos with three white courses above it have two more at
// the foot than the one with four. Count both from the black rim.
// https://www.nycsubway.org/perl/show?744
// https://www.nycsubway.org/perl/show?97398
// https://www.nycsubway.org/perl/show?78009
export function canalPartition(subject: WallSubject, partition: Partition) {
    const { sign, bounds } = subject;
    const { above, below, distance, board } = partition;
    const name = distantCaption(subject.text);
    const extra = (over: number) => Math.max(3, Math.ceil(over / pitch) + 1) * pitch;
    const end = sign.x + sign.width;
    const left = sign.x - extra(sign.x - bounds.x);
    const right = end + extra(bounds.x + bounds.width - end);
    const top = sign.y - above * pitch;
    const rows = Math.round((bounds.y + bounds.height - sign.y) / pitch);
    const foot = sign.y + (rows + below) * pitch;
    const floor = foot + 6.9 * pitch;
    const view = platformView(subject, floor, pitch, {
        distance, eyeHeight: platformHeight + 7.6, paving: '#958974',
    });
    const edge = platformEdge(view);
    const run = 14.37 * pitch;
    const across = ({ crop }: WallContext, draw: (x: number) => void) => {
        const start = Math.floor((crop.x - view.middle) / run);
        for (let i = start; view.middle + i * run < crop.x + crop.width; i++) draw(view.middle + i * run);
    };
    return {
        horizon: view.horizon,
        extent: { x: left - 11 * pitch, width: right - left + 22 * pitch, top: top - 4.5 * pitch, bottom: edge.lip + 4 * pitch },
        // The white tile stops below the arches. Let their curved
        // undersides cover the unlit space above the cable tray.
        recess(context: WallContext) {
            across(context, x => context.tile(rectangle(x, top - 5.4 * pitch, run, 5.4 * pitch), '#100f0c', -.24, 'plaster'));
        },
        draw(context: WallContext) {
            const { tile, stencil } = context;
            // The platform lip hides the plinth on the three-course
            // wall. The other view looks clear over the near rail.
            tile(rectangle(left - 7 * pitch, foot, right - left + 14 * pitch, 12 * pitch), '#171316', -.8, 'plaster');
            for (const side of [-1, 1]) {
                const x = side < 0 ? left : right;
                oppositePlatform(context, view, x, side, top, name);
                const pier = rectangle(side < 0 ? x - 7 * pitch : x, top, 7 * pitch, floor - top);
                tile(pier, partition.pier, .45, 'plaster');
                // The dark joint ends at the plinth, behind the board.
                stencil(rectangle(x, top, -.093 * side * pitch, foot - top), '#868084');
                stains(context, x, side, foot, floor);
                tile(rectangle(x + (side < 0 ? -7 : 6.68) * pitch, top, .32 * pitch, floor - top), '#27221f', .52, 'plaster');
            }
            plinth(context, left, right, foot, floor);
            across(context, x => cables(context, x, top, run));
            looseWire(context, view.middle, top);
            notice(context, right - 2.13 * pitch, foot - partition.noticeHeight * pitch);
            const y = foot - board.height * pitch;
            const overlap = board.overlap * pitch;
            stripedBoard(context, left - overlap, y, right - left + 2 * overlap, board);
            if (edge.lip > floor - pitch) {
                const rail = view.project(0, 1.46, 0)[1];
                across(context, x => {
                    tile(rectangle(x, rail, run, .98 * pitch), '#16151c', .1, 'plaster');
                    tile(rectangle(x, rail, run, .13 * pitch), '#7c7775', .16, 'plaster');
                });
            }
            edge.draw(context);
        },
    };
}

// A rough waterline crosses the concrete about two rows below
// the tile. Smaller patches break off from the upper edge.
function plinth({ tile, stencil }: WallContext, left: number, right: number, foot: number, floor: number) {
    const count = Math.round(4 * (right - left) / pitch);
    const edge = (x: number) => foot + (1.82 + noise(x * .1, 6) + .34 * noise(x, 2)) * pitch;
    const line = Array.from({ length: count + 1 }, (_, i): Point => {
        const x = left + (right - left) * i / count;
        return [x, edge(x)];
    });
    tile(rectangle(left, foot, right - left, floor - foot), '#a3906e', .05, 'plaster');
    tile([...line, [right, floor], [left, floor]], '#796953', .06, 'plaster');
    tile(rectangle(left, foot, right - left, .27 * pitch), '#332922', .27, 'plaster');
    const roll = random(1647);
    for (let i = 0; i < count; i++) {
        const x = left + (right - left) * roll(), y = edge(x) + (roll() - .41) * 1.64 * pitch;
        const r = (.07 + .34 * roll() ** 2) * pitch;
        const patch = Array.from({ length: 13 }, (_, j): Point => {
            const angle = j * 2 * Math.PI / 13;
            const radius = r * (.26 + roll());
            return [x + 1.6 * radius * Math.cos(angle), y + radius * Math.sin(angle)];
        });
        stencil(patch, roll() < .81 ? '#bdb1a2' : '#9f9285');
    }
}

function stains({ stencil }: WallContext, x: number, side: number, foot: number, floor: number) {
    const roll = random(side < 0 ? 317 : 810);
    for (let i = 0; i < 63; i++) {
        const u = (6.5 * roll() + .12) * side;
        const width = .02 + roll() ** 3 * .25;
        const y = foot - (13 * roll() ** 2 - 2.42) * pitch;
        const edge = (offset: number) => Array.from({ length: 8 }, (_, j): Point => [
            x + (u + offset * (.39 + roll())) * pitch, y + (floor - y) * j / 7,
        ]);
        stencil([...edge(width), ...edge(-width).reverse()], roll() < .87 ? '#d2cdbb' : '#b1aa9b');
    }
}

// Keep the lettering left-to-right on both sides of the partition.
// Each bay repeats the same half-size caption three times.
function distantCaption(text: string) {
    const { letters, width } = captionLetters(text.replace(/ ST\.?$/, ''));
    if (width > 11) return;
    const marks: Polygon[] = [];
    for (const letter of letters) {
        if (!letter.width) continue;
        for (const path of captionInk(letter.key, { style: 'ind' })) {
            marks.push(path.map(([x, y]) => [(letter.x + x) * .5 * pitch, y * .5 * pitch]));
        }
    }
    return { width: .5 * width, marks };
}

// Through the openings in the 1999 view the opposite platform has
// three layers. Small captions follow the stripe on the far wall,
// then blue columns stand by the paving and a rail crosses the track.
function oppositePlatform(
    { crop, tile }: WallContext, view: Projection, x: number, side: number, top: number, name: ReturnType<typeof distantCaption>,
) {
    const { project } = view;
    const lip = project(0, platformHeight, -34)[1];
    const sill = project(0, platformHeight, -64)[1];
    const base = project(0, platformHeight, -42)[1];
    const rail = project(0, .94, -7.2)[1];
    const band = top + 6.12 * pitch;
    const at = (u: number, v: number): Point => [x + side * u * pitch, v];
    const panel = (u: number, v: number, w: number, h: number, color: string) =>
        tile(rectangle(...at(u, v), side * w * pitch, h), color, -.73, 'plaster');
    const span = (side < 0 ? x - crop.x : crop.x + crop.width - x) / pitch;
    for (let j = 6; j <= span; j += 24) {
        panel(j, top, 24, rail - top + 12 * pitch, '#100e15');
        panel(j, top + 1.62 * pitch, 24, 4.5 * pitch, '#413c36');
        panel(j, band - 2.49 * pitch, 24, 2.49 * pitch, '#d3c7a5');
        panel(j, band - 1.47 * pitch, 24, .23 * pitch, '#694621');
        panel(j, band - .93 * pitch, 24, .126 * pitch, '#8a5b2e');
        panel(j, band, 24, 1.97 * pitch, '#0c0816');
        panel(j, band + .21 * pitch, 24, 1.51 * pitch, '#161933');
        const white = band + 1.97 * pitch;
        panel(j, white, 24, sill - white, '#ead6ad');
        for (let i = 1; i < 48; i++) panel(j + .5 * i, white, .028, sill - white, '#b3a083');
        for (let y = white + .5 * pitch; y < sill; y += .5 * pitch) panel(j, y, 24, .028 * pitch, '#ad977a');
        if (name) {
            for (const offset of [1.5, 8.5, 15.5]) {
                const u = j + offset;
                const left = at(side < 0 ? u + name.width : u, white)[0];
                const y = white + .5 * pitch;
                panel(u, y, name.width, .5 * pitch, '#18121b');
                for (const path of name.marks) {
                    tile(path.map(([a, b]) => [left + a, y + b]), '#c0aa91', -.65, 'plaster');
                }
            }
        }
        panel(j, sill - .81 * pitch, 24, .81 * pitch, '#514c44');
        panel(j, sill, 24, lip - sill, '#c9b08c');
        panel(j, lip - .26 * pitch, 24, .33 * pitch, '#f6bf5a');
        panel(j, lip + .06 * pitch, 24, .56 * pitch, '#32272a');
        panel(j, rail, 24, .13 * pitch, '#867775');
        panel(j, rail + .13 * pitch, 24, .52 * pitch, '#352e29');
        panel(j + 21.48, band - 1.81 * pitch, .2, sill - band + 1.81 * pitch, '#2c2427');
        panel(j + 20.33, sill - 4.2 * pitch, 3.23, 3.83 * pitch, '#201923');
        for (const offset of [.22, 6.22, 12.22, 18.22]) {
            const y = band - 3.24 * pitch;
            const u = j + offset;
            tile([at(u, y), at(u + 2.23, y), at(u + 4.46, y + .53 * pitch), at(u + 2.59, y + .53 * pitch)],
                '#fffdf3', -.51, 'plaster');
            tile([at(u, sill), at(u + .72, sill), at(u + 2, lip - .29 * pitch), at(u + 1.25, lip - .29 * pitch)],
                '#876e51', -.51, 'plaster');
        }
        panel(j + 9.85, band - 3.6 * pitch, 2.83, base + 3.6 * pitch - band, '#100f21');
        panel(j + 10.12, band - 3.6 * pitch, 2.08, base + 3.58 * pitch - band, '#1c2043');
        panel(j + 10.13, band - 3.52 * pitch, .084, base + 3.51 * pitch - band, '#515886');
        panel(j + 10.37, base - 3.2 * pitch, .49, .71 * pitch, '#897154');
        for (const u of [j + 2.38, j + 14.61]) {
            panel(u, top, .19, rail - top, '#292222');
            panel(u, top, .049, rail - top, '#736456');
        }
    }
}

// A bundle hangs below the ribs. One wire comes loose and trails
// down to the middle of the name tablet.
// https://commons.wikimedia.org/wiki/File:IND_Eighth_Canal_Street_Mosaic_Name_Tablet.jpg
function cables({ tile, overhang }: WallContext, x: number, y: number, length: number) {
    tile(rectangle(x, y - 2.6 * pitch, length, 1.37 * pitch), '#121110', .76, 'plaster');
    for (let j = 0; j < 16; j++) {
        tile(rectangle(x + j * length / 16, y - 2.3 * pitch, .32 * pitch, .42 * pitch), '#312a22', .82, 'plaster');
    }
    overhang(rectangle(x, y - 1.89 * pitch, length, 1.72 * pitch), '#0c0908', .88, { kind: 'ledge', reach: .91 * pitch });
    for (let row = 0; row < 7; row++) {
        const wire = (height: number) => Array.from({ length: 15 }, (_, j): Point => [
            x + length * j / 14, y - (height + .248 * row + .123 * Math.cos((j + .36 * row) * Math.PI / 7)) * pitch,
        ]);
        const edge = wire(.196);
        tile([...edge, ...wire(0).reverse()], '#16120f', 1, 'plaster');
        tile([...edge, ...wire(.136).reverse()], '#52463b', 1.04, 'plaster');
    }
    tile(rectangle(x + 6.78 * pitch, y - 3.98 * pitch, .082 * pitch, 3.81 * pitch), '#1d1711', 1.09, 'plaster');
}

function looseWire({ tile, sign }: WallContext, center: number, y: number) {
    for (const side of [-1, 1]) {
        const cord = (dx: number) => Array.from({ length: 27 }, (_, i): Point => [
            center + (.07 + .005 * i + dx + side * (.022 + .023 * Math.sin(.83 * i))) * pitch,
            y - .47 * pitch + (sign.y - y + .52 * pitch) * i / 26,
        ]);
        tile([...cord(0), ...cord(.038).reverse()], '#17110d', 1.12, 'plaster');
    }
}

function stripedBoard(
    { overhang, fired, tile }: WallContext, x: number, y: number, width: number, { repeat, phase }: Partition['board'],
) {
    const height = 2.86 * pitch;
    const board = rectangle(x, y, width, height);
    overhang(board, '#3c3530', .61, { kind: 'ledge', reach: .52 * pitch });
    const marks: Polygon[] = [];
    const step = repeat * pitch / width;
    for (let a = phase * step; a < 1 + step; a += step) {
        const b = a - .96 * step;
        cutColumns([[a, 0], [a + .495 * step, 0], [b + .495 * step, 1], [b, 1]], 0, 1, p => marks.push(p));
    }
    fired(board, '#d2c891', [{ marks, color: '#bb3723' }], .77);
    for (const u of [x + .32 * pitch, x + width - .32 * pitch]) {
        for (const v of [y + .31 * pitch, y + height - .31 * pitch]) {
            tile(disc(u, v, .113 * pitch), '#382e25', .86, 'plaster');
            tile(disc(u, v - .03 * pitch, .063 * pitch), '#b6a788', .94, 'plaster');
        }
    }
}

function notice({ fired }: WallContext, x: number, y: number) {
    const warning: Polygon[] = [];
    function label(text: string, top: number, height: number) {
        Array.from(text).forEach((key, i) => {
            for (const shape of captionInk(key, { style: 'ind' })) {
                warning.push(shape.map(([u, v]) => [.109 + (u + i) * .78 / text.length, top + v * height]));
            }
        });
    }
    label('CAUTION', .292, .11);
    label('RODENTICIDE', .449, .068);
    fired(rectangle(x, y, 1.94 * pitch, 2.65 * pitch), '#ebe3ce', [
        { color: '#772617', marks: [rectangle(.06, .06, .88, .88)] },
        { color: '#ebe3ce', marks: [rectangle(.072, .069, .856, .862)] },
        { color: '#a11d14', marks: warning },
        { color: '#231a1a', marks: [
            [[.37, .23], [.4, .18], [.47, .17], [.53, .19], [.61, .21], [.66, .24], [.48, .238], [.56, .27], [.4, .242]],
            rectangle(.28, .13, .44, .018), rectangle(.14, .414, .72, .012), rectangle(.16, .63, .68, .015),
            rectangle(.19, .72, .24, .012), rectangle(.19, .76, .18, .012), rectangle(.19, .8, .23, .012),
        ] },
    ], .27);
}
