import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, paintedWall, passagePitch as pitch, type WallContext, type WallSubject } from './geometry.ts';
import { barrel } from './passage-pipes.ts';

// Each neighboring sign needs two courses, even beside a short
// caption. Anchor the posters and curb below the last occupied row.
// Uneven glass cuts can stray a fraction past their mortar joint.
export function lastCourse({ sign, bounds }: WallSubject) {
    const end = Math.max(sign.y + sign.height, bounds.y + bounds.height);
    return sign.y + Math.max(2, Math.ceil((end - sign.y) / pitch - .05)) * pitch;
}

export function flake(roll: () => number, x: number, y: number, w: number, h: number) {
    return Array.from({ length: 22 }, (_, i): Point => {
        const a = i * Math.PI / 11;
        const r = .22 + .42 * roll();
        return [x + r * w * Math.cos(a), y + r * h * Math.sin(a)];
    });
}

const conduit = ['#403732', '#62534a', '#907e6c', '#b5a394', '#cdc2b1', '#d9d1c8',
    '#e2dcd3', '#dad1c7', '#c8b9ab', '#aa9a85', '#826f57', '#594d3f'];
const cable = ['#372a24', '#5a4e41', '#8d8175', '#b3a69a', '#aaa391', '#87766d', '#685650', '#392e29'];

// The close-ups show the same collar in the joint between the
// arrows. A clamp drops onto the first white course at either end.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_03.jpg
// https://forgotten-ny.com/2012/03/high-street-station/
function conduits({ tile, sign, overhang, crop }: WallContext, origin: number) {
    const period = 14.16;
    const first = Math.floor(((crop.x - origin) / pitch + 2) / period);
    for (let i = first; origin + (i * period - 2) * pitch < crop.x + crop.width; i++) {
        const start = origin + (i * period - 2) * pitch;
        const at = (x: number, y: number): Point => [start + x * pitch, sign.y + y * pitch];
        const box = (x: number, y: number, w: number, h: number) => rectangle(...at(x, y), w * pitch, h * pitch);
        const metal = (x: number, y: number, w: number, h: number, paint: string, z: number) =>
            tile(box(x, y, w, h), paint, z, 'plaster');
        const bolt = (x: number, y: number, r: number, color: string, z: number) =>
            tile(disc(...at(x, y), r * pitch), color, z, 'plaster');
        for (let y = -1; sign.y + y * pitch >= crop.y; y -= 8) {
            tile(box(0, y - 8, period, 8), '#746350', -.18, paintedWall);
        }
        overhang(box(0, -5.26, period, 4.28), '#211d1f', .04, { kind: 'soffit', reach: .62 * pitch });
        const tube = (x: number, y: number, w: number, radius: number, z: number, paint: string[]) => {
            barrel(radius, z, paint, (top, bottom, color, depth) =>
                tile(box(x, y + top, w, bottom - top), color, depth, paintedWall));
        };
        for (const y of [-1.29, -1.89]) tube(0, y, period, .296, .09, conduit);
        for (const y of [-2.43, -2.68]) tube(0, y, period, .122, .29, cable);
        tube(0, -3.09, period, .183, .48, cable);
        for (const y of [-3.75, -4.48, -5.47]) tube(0, y, period, .33, .51, conduit);

        // A fine dark seam and a line of old white paint run around
        // each end of the sleeve. They sit on different joints above.
        for (const [x, y] of [[8.09, -1.29], [7.93, -1.89], [5.17, -3.75], [4.42, -4.48]]) {
            const r = y < -3 ? .37 : .332;
            metal(x, y - r, .56, 2 * r, '#4c3f32', .88);
            tube(x + .04, y, .48, r, .92, conduit);
            for (const u of [x + .037, x + .469]) {
                metal(u, y - r, .028, r * 1.92, '#9e8b79', 1.04);
                metal(u, y - .31 * r, .021, .78 * r, '#e6d3b2', 1.13);
            }
        }
        for (const x of [2, 10.7]) {
            metal(x - .142, -4.21, .284, 1.89, '#372a20', 1.06);
            metal(x - .112, -4.17, .198, 1.73, '#736250', 1.14);
            bolt(x, -2.54, .059, '#d6c597', 1.19);
        }
        bolt(2, -1.034, .171, '#372925', .72);
        metal(1.87, -2.21, .27, 1.18, '#4b3729', 1.23);
        metal(1.89, -2.19, .221, 1.16, '#958677', 1.25);
        metal(1.91, -2.16, .048, 1, '#bdb4a9', 1.29);
        bolt(2, -1.042, .109, '#706153', 1.33);
        bolt(2, -1.035, .049, '#261f1a', 1.36);
        metal(1.96, -1.052, .082, .013, '#ad9576', 1.39);
    }
}

// The torn patch below the names and the small hole above the N
// are visible a decade apart. Keep them on the wall, clear of any
// longer lettering, additional exit strip or hand-painted glass.
function wear({ sign, stencil }: WallContext, left: number) {
    const below = sign.y + sign.height;
    const roll = random(74933);
    function loss(x: number, y: number, w: number, h: number, color: string) {
        const edge = Array.from({ length: 26 }, (_, j): Point => {
            const a = 2 * Math.PI * j / 26;
            const r = .32 + .28 * roll();
            return [left + (x + w * r * Math.cos(a)) * pitch,
                (y < 0 ? sign.y : below) + (y + h * r * Math.sin(a)) * pitch];
        });
        stencil(edge, color);
    }
    stencil(disc(left + 7.43 * pitch, sign.y - .391 * pitch, .065 * pitch), '#241a1b');
    for (const x of [4.34, 5.9, 9.32, 15.58, 18.22]) {
        for (let i = 0; i < 7; i++) loss(x + (roll() - .5) * .82, -.97 + roll() * .26,
            .035 + .18 * roll(), .025 + .26 * roll(), i % 2 ? '#c4b4a2' : '#d5c4b5');
    }
    for (let i = 0; i < 51; i++) loss(20 * roll(), -.97 + roll() ** 2 * .87,
        .031 + .117 * roll(), .023 + .033 * roll(), '#9d8979');
    const scrape: Polygon = [[15.98, -.52], [16.05, -.73], [16.41, -.94],
        [16.33, -.75], [16.28, -.77], [16.21, -.61], [16.13, -.65]];
    stencil(scrape.map(([x, y]) => [left + x * pitch, sign.y + y * pitch]), '#533931');
    // The pale rectangle below Fulton and two rows of black
    // fragments under the gap cross several joints.
    const mark = (x: number, y: number, w: number, h: number, ink: string) =>
        stencil(rectangle(left + x * pitch, below + y * pitch, w * pitch, h * pitch), ink);
    mark(.01, 1, 9.96, 1.989, '#e2e0da');
    for (const y of [1, 2, 2.95]) mark(.07, y, 9.91, .047, '#d6cdb0');
    for (const x of [.07, 9.92]) {
        for (let i = 0; i < 18; i++) loss(x + .28 * (roll() - .5), 1 + roll() * 1.89, .29, .17, '#dfd9c5');
    }
    for (let i = 0; i < 12; i++) loss(.41 + .83 * (roll() - .5), 1.154 + roll() * .65, .23, .13, '#d8caab');
    mark(7.68, 1.32, .043, .39, '#b1a289');
    for (let i = 0; i < 11; i++) loss(3.43 + roll() * 1.48, 2.938, .29, .08 + roll() * .096, '#644c37');
    for (let i = 0; i < 52; i++) loss(7 + 5 * roll(), 3.1 + 1.64 * roll(), .46, .1 * roll(), '#cec6bb');
    for (const [x, y, w, h] of [[7.06, 3.62, .1, .32], [8.53, 3.51, .22, .13], [8.52, 3.79, .23, .07],
        [9.23, 3.58, .18, .43], [9.49, 3.58, .33, .12], [10.17, 3.53, .1, .31], [10.59, 3.54, .47, .28],
        [10.77, 3.57, .37, .14], [11.62, 3.77, .17, .16], [8.57, 4.21, .28, .09],
        [9.28, 4.12, .36, .125], [9.76, 4.13, .5, .26], [10.48, 4.2, .41, .19], [11.67, 4.11, .13, .09]]) {
        loss(x, y, w, h, '#402e35');
        for (let i = 0; i < 6; i++) loss(x + w * (roll() - .54), y + h * (roll() - .52),
            .035 + .1 * roll(), .029 + .085 * roll(), '#4f3f4b');
        loss(x + (.94 * roll() - .47), y + .58 * (roll() - .5), .063, .057, '#715657');
    }
}

export function highPassage(context: WallContext, first: 'fulton' | 'adams') {
    const left = context.sign.x - (first === 'adams' ? 11 * pitch : 0);
    conduits(context, left + 4.37 * pitch);
    wear(context, left);
}
