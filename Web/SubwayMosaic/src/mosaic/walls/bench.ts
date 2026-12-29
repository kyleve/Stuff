import { rectangle } from '../../rendering/geometry.ts';
import type { Projection } from './perspective.ts';
import { closeBackHeight, closeBench } from './close-bench.ts';
import { boards, seatWidth } from './wood.ts';
import type { WallContext } from './geometry.ts';

export interface Bench {
    offset: number;
    finish: keyof typeof boards;
    timber?: 'divided' | 'open' | 'fullBack' | 'fourSeats';
}

const backHeight = 6.5;
export function benchRise(nearby: boolean) {
    return nearby ? closeBackHeight : backHeight;
}

// The MTA's six-seat bench is 127 by 20 by 31 inches. In the
// view across the tracks the ends span about 30 wall squares.
// https://wnyc.org/story/286491-buy-your-own-authentic-wooden-subway-benches
// https://www.nycsubway.org/perl/show?97213
export function benchFrame({ offset, finish, timber }: Bench, middle: number, floor: number, pitch: number, view?: Projection) {
    if (view) return closeBench(view, offset, boards[finish], timber);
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
    tile(cut(1.05, 0, 27.9, 2.34), wood.back, 1.16, wood.backSurface);
    board(1.05, 0, 27.9, .085, wood.top, 1.19);
    board(1.05, 2.18, 27.9, .16, wood.edge, 1.04);
    tile(cut(.8, 3.1, 28.4, .59), wood.seat, 1.46, wood.seatSurface);
    board(.8, 3.1, 28.4, .16, '#48301b', 1.43);
    tile(cut(.8, 3.62, 28.4, .72), wood.lip, 1.87, wood.seatSurface);
    board(.8, 3.62, 28.4, .1, wood.rim, 1.92);
    for (let i = 1; i < 6; i++) {
        const x = 1.05 + i * seatWidth;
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
