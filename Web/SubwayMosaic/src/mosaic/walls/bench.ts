import { rectangle } from '../../rendering/geometry.ts';
import type { Projection } from './perspective.ts';
import { closeBackHeight, closeBench } from './close-bench.ts';
import { noise } from '../../rendering/noise.ts';
import { indSquare, type WallContext } from './geometry.ts';

const boards = {
    oak: { back: '#b46a3b', top: '#edb27f', edge: '#65371d', seat: '#ce8f60', lip: '#b27749', rim: '#fbbe8b' },
    dark: { back: '#714815', top: '#976735', edge: '#331d0d', seat: '#624025', lip: '#50351d', rim: '#956c39' },
    worn: { back: '#c4a47f', top: '#d4bb9a', edge: '#4a3627', seat: '#a0815e', lip: '#836949', rim: '#ceb187' },
    rubbed: { back: '#4d4035', top: '#a18e75', edge: '#423123', seat: '#87705b', lip: '#493a2d', rim: '#dac294' },
    amber: { back: '#9c7e5e', top: '#b19173', edge: '#382518', seat: '#977954', lip: '#816644', rim: '#c6a884' },
};

export interface Bench {
    offset: number;
    finish: keyof typeof boards;
}

export type Boards = (typeof boards)[Bench['finish']];

const backHeight = 6.5;
export function benchRise(nearby: boolean) {
    return nearby ? closeBackHeight : backHeight;
}

const seat = 4.65;

// The MTA's six-seat bench is 127 by 20 by 31 inches. In the
// view across the tracks the ends span about 30 wall squares.
// https://wnyc.org/story/286491-buy-your-own-authentic-wooden-subway-benches
// https://www.nycsubway.org/perl/show?97213
export function benchFrame({ offset, finish }: Bench, middle: number, floor: number, pitch: number, view?: Projection) {
    if (view) return closeBench(view, offset, boards[finish]);
    const center = middle + offset * pitch;
    const frame = { finish, x: center - 15 * pitch, y: floor - backHeight * pitch, width: 30 * pitch };
    return {
        x: frame.x, width: frame.width, bottom: floor,
        draw: (context: WallContext) => woodenBench(context, frame),
    };
}

function woodenBench(
    { tile, overhang }: WallContext, frame: { finish: Bench['finish']; x: number; y: number; width: number },
) {
    // The lighter exposed wood is most visible on the wide back,
    // seat and front lip. The dividers and feet remain dark.
    // https://commons.wikimedia.org/wiki/File:Flushing_Avenue_-_Queens_Bound_Platform.jpg
    const wood = boards[frame.finish];
    const p = frame.width / 30;
    function cut(x: number, y: number, w: number, h: number) {
        return rectangle(frame.x + x * p, frame.y + y * p, w * p, h * p);
    }
    function board(x: number, y: number, w: number, h: number, dye: string, height: number) {
        tile(cut(x, y, w, h), dye, height, w < h ? 'uprightWood' : 'wood');
    }
    for (const x of [5.16, 24.06]) {
        overhang(cut(x - .05, 7.16, .88, .11), '#140e0a', 1.26, { kind: 'ledge', reach: .23 * p });
        board(x, 4.1, .78, 3.15, '#453427', 1.48);
        board(x, 4.1, .14, 3.15, '#241912', 1.52);
    }
    // The front plank stands proud of the stone. Its shadow
    // crosses the joints in the curb, continuing onto the floor.
    overhang(cut(.87, 4.06, 28.26, .32), '#211710', 1.34, { kind: 'ledge', reach: 3.43 * p });
    overhang(cut(1.05, 2.21, 27.9, .16), '#25170b', 1, { kind: 'ledge', reach: 1.1 * p });
    tile(cut(1.05, 0, 27.9, 2.34), wood.back, 1.16, frame.finish === 'rubbed' ? 'rubbedWood' : 'wood');
    board(1.05, 0, 27.9, .085, wood.top, 1.19);
    board(1.05, 2.18, 27.9, .16, wood.edge, 1.04);
    board(.8, 3.1, 28.4, .59, wood.seat, 1.46);
    board(.8, 3.1, 28.4, .16, '#48301b', 1.43);
    board(.8, 3.62, 28.4, .72, wood.lip, 1.87);
    board(.8, 3.62, 28.4, .1, wood.rim, 1.92);
    for (let i = 1; i < 6; i++) {
        const x = 1.05 + i * seat;
        board(x - .22, 2.08, .44, 1.45, '#3f2717', 1.72);
        board(x - .22, 3.19, .44, .34, '#2b190f', 1.83);
        board(x - .22, 2.08, .08, 1.1, '#855733', 1.76);
    }
    for (const x of [.56, 28.83]) {
        board(x, 1.31, .61, 2.47, '#351d0d', 1.24);
    }
    for (const x of [0, 29.16]) {
        board(x, 1.31, .84, 3.03, '#402816', 1.94);
        board(x, 1.31, .84, .13, '#795029', 1.98);
        board(x, 1.42, .13, 2.9, '#2b1a0c', 1.97);
    }
}

// Bend the grain around darker knots and let wear expose
// pale streaks of wood under the varnish.
export function grain(along: number, across: number, wear: number, edge: number) {
    const knot = noise(along * .18, across * .87);
    const v = across + .68 * knot + .21 * noise(.078 * along, .56 * across);
    const rings = noise(.088 * along, 1.68 * v);
    const lines = noise(.48 * along, 6.3 * v);
    const patch = noise(.053 * along, .31 * across);
    // Riders polish the middle of the back and seat. Dark varnish
    // persists in the corners where the boards meet the uprights.
    const dark = Math.max(0, 1 - .36 * edge + .56 * patch);
    const scuff = Math.max(0, lines + rings + .1 * knot + .52 * patch - .31);
    const split = Math.max(0, .76 * rings + lines - .42);
    return 45 * rings + 24 * lines + 18 * knot - 315 * Math.max(0, knot - .32)
        + wear * (134 * patch + 170 * scuff - 222 * split - 114 * dark);
}

// Where the varnish has worn through, the lighter wood underneath
// catches the light. The rubbed spots follow the six seats when an
// edited inscription moves the bench.
// https://commons.wikimedia.org/wiki/File:Fulton_Street_-_Crosstown_Queens_Bound_Platform.jpg
const contact = [.237, .071, .309, .083, .022, -.035];

export function rubbedVarnish(x: number, y: number, wear: number) {
    const u = x / (seat * indSquare);
    const chair = Math.floor(u);
    const across = u - chair - .5 + .34 * noise(6 * chair, 9);
    const vertical = y / indSquare;
    const pressure = contact[Math.max(0, Math.min(5, chair + 3))] - 2.35 * across ** 2 - .083 * vertical ** 2;
    const flecks = noise(x * .46, y * 1.08) + noise(x * 1.72, y * 6);
    const bare = pressure + .52 * flecks + .33 * noise(x * .09, y * .12);
    return 71 * Math.min(1, 3 * wear) * Math.max(0, Math.min(1, 9 * (bare + .69 * wear - .236)));
}
