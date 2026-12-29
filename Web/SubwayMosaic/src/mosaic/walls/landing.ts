import { rectangle } from '../../rendering/geometry.ts';
import { disc, passagePitch as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { landingWalls, type LandingWall } from './landing-catalog.ts';
import { courtPassage, courtRamp } from './court.ts';
import { grilleBounds, jamaicaStairs, manhattanStairs } from './steinway-landing.ts';
import { platformView, type Projection } from './perspective.ts';
import { curbHeight, stoneBase, stoneTop } from './stone.ts';
import { adamsLanding } from './adams-landing.ts';
import { cranberryLanding, hotelLanding } from './fulton-landing.ts';
import { highPassage } from './high-passage.ts';
import { tubeBays } from './tubes.ts';
import { patchCenter, woodhaven } from './woodhaven.ts';

// The running bond starts just above the first row of squares. The
// short ceramic lamp holders descend from a continuous metal channel.
// https://commons.wikimedia.org/wiki/File:Greenpoint_Av_mezzanine_vc.jpg
// https://www.nycsubway.org/perl/show?917
function greenpoint(context: WallContext) {
    const { crop, sign, white, tile } = context;
    const w = pitch * 1.5;
    const origin = sign.x - pitch;
    const first = Math.floor((crop.x - origin) / w);
    for (let i = first; origin + i * w < crop.x + crop.width; i++) {
        tile(rectangle(origin + i * w, sign.y - 1.78 * pitch, w, pitch * .78), white);
    }
    for (const { x, top, period, gap, radius, separation } of tubeBays(context)) {
        const panel = (u: number, v: number, width: number, height: number, color: string, depth: number) =>
            tile(rectangle(x + u, top + v, width, height), color, depth, 'plaster');
        const strip = (y: number, h: number, color: string, depth: number) =>
            panel(0, y * pitch, period, h * pitch, color, depth);
        for (let row = 0; top - row * pitch > crop.y; row++) strip(-row - 1, 1, '#76644e', -.17);
        strip(-.87, .21, '#554532', -.05);
        strip(-.76, .12, '#997958', .17);
        strip(-.66, .43, '#432f25', .41);
        strip(-.56, .22, '#a9967f', .56);
        strip(-.37, .12, '#e3cdaf', .81);
        strip(-.28, .57, '#483528', .62);
        strip(-.28, .055, '#b99e7c', .67);
        strip(.24, .06, '#8b7052', .79);
        panel(-gap / 2, -.45 * pitch, gap, .62 * pitch, '#ab9077', .88);
        panel(-.18 * gap, -.38 * pitch, .36 * gap, .55 * pitch, '#76644e', .93);
        panel(-.13 * gap, -.37 * pitch, .26 * gap, .51 * pitch, '#b8aa85', 1.04);
        for (const side of [-1, 1]) {
            const a = side * (gap / 2 - .11 * pitch);
            panel(a - .13 * pitch, -.37 * pitch, .26 * pitch, .37 * pitch + separation / 2, '#ecdbc5', 1.19);
            panel(a - .13 * pitch, -.37 * pitch, .26 * pitch, .09 * pitch, '#ae9279', 1.21);
            panel(a - .13 * pitch, -.28 * pitch, .26 * pitch, .04 * pitch, '#f7e7d1', 1.22);
        }
        for (const y of [-separation / 2, separation / 2]) {
            panel(gap / 2, y - radius, period - gap, radius * 2, '#c7bfaf', 1.66);
            for (const side of [-1, 1]) {
                const a = side * (gap / 2 - .11 * pitch);
                tile(disc(x + a, top + y, .135 * pitch), '#d8c1a5', 1.27, 'plaster');
                tile(disc(x + a, top + y, .045 * pitch), '#533a2c', 1.36, 'plaster');
                panel(a + side * .08 * pitch - .034 * pitch, y - radius, .068 * pitch, 2 * radius, '#63503f', 1.5);
            }
        }
    }
}

// Between the tile and the low ceiling, two cream conduits run
// below a pair of darker pipes. A foot turns down onto the first
// wall square. The coupling on the upper run falls between the feet.
// https://commons.wikimedia.org/wiki/File:Brooklyn_Directional_Tile.JPG
// https://commons.wikimedia.org/wiki/File:Long_Island_City_%26_Jamaica_Directional_Tile.JPG
function nassau({ sign, crop, tile, overhang }: WallContext) {
    const period = 10 * pitch;
    const origin = sign.x + sign.width / 2 - 2.9 * pitch;
    const first = Math.floor((crop.x - origin - .2 * pitch) / period);
    for (let i = first; origin + i * period - .2 * pitch < crop.x + crop.width; i++) {
        const start = origin + i * period;
        const panel = (x: number, y: number, w: number, h: number, color: string, depth: number) =>
            tile(rectangle(start + x * pitch, sign.y + y * pitch, w * pitch, h * pitch), color, depth, 'plaster');
        const bolt = (x: number, y: number, r: number, fill: string, depth: number) =>
            tile(disc(start + x * pitch, sign.y + y * pitch, r * pitch), fill, depth, 'plaster');
        for (let j = 0; sign.y - (j + 1) * pitch > crop.y; j++) panel(0, -j - 2, 10, 1, '#938269', -.14);
        panel(0, -1.28, 10, .83, '#42392d', .08);
        overhang(rectangle(start, sign.y - .59 * pitch, period, .19 * pitch), '#8d7c60', .12, { kind: 'soffit', reach: .86 * pitch });
        const pipe = (y: number, diameter: number, shade: string, face: string, glint: string, depth: number) => {
            panel(0, y - diameter / 2, 10, diameter, shade, depth);
            panel(0, y - diameter * .38, 10, diameter * .72, face, depth + .08);
            panel(0, y - diameter * .23, 10, diameter * .27, glint, depth + .15);
        };
        pipe(-.55, .21, '#827053', '#b9a888', '#d9c7a2', .31);
        pipe(-.8, .24, '#67573f', '#a89778', '#c4b895', .46);
        pipe(-1.08, .28, '#2c2a22', '#443e30', '#565144', .62);
        pipe(-1.41, .29, '#3f392d', '#615b4e', '#918f81', .78);
        for (const x of [0, 5]) {
            panel(x - .07, -.93, .14, .31, '#655941', .85);
            panel(x - .048, -.89, .083, .24, '#b4a07e', .93);
        }
        panel(.06, -1.58, .41, .34, '#494238', 1.01);
        panel(.075, -1.54, .38, .2, '#80786a', 1.11);
        panel(.091, -1.47, .35, .055, '#b7b4aa', 1.2);
        panel(3.17, -1.67, .13, .47, '#453e2e', 1.09);
        panel(3.19, -1.59, .092, .33, '#625d4d', 1.18);
        bolt(3.23, -1.64, .041, '#d4bd92', 1.31);
        overhang(disc(start, sign.y - .26 * pitch, .115 * pitch), '#917b5c', .36, { kind: 'soffit', reach: .86 * pitch });
        panel(-.09, -.58, .18, .29, '#927c5c', .85);
        panel(-.065, -.51, .115, .22, '#d5c29d', .98);
        bolt(0, -.28, .087, '#baa782', 1.03);
        bolt(0, -.28, .042, '#6b5940', 1.16);
        panel(-.03, -.289, .06, .015, '#423222', 1.22);
    }
}

// A horizontal course of short rectangles turns into vertical
// ones above the squares at 21 St.
// https://commons.wikimedia.org/wiki/File:21st_St–Van_Alst_IND_td_(2019-04-16)_04.jpg
function vanAlst({ sign, crop, tile, white }: WallContext) {
    const h = 2 * pitch / 3;
    const left = Math.floor((crop.x - sign.x) / h);
    const top = sign.y - 2 * pitch;
    for (let i = left; sign.x + i * h < crop.x + crop.width; i++) {
        const x = sign.x + i * h;
        for (let j = 0; top - h - j * pitch > crop.y; j++) tile(rectangle(x, top - h - (j + 1) * pitch, h, pitch), white);
    }
    for (let i = Math.floor((crop.x - sign.x) / pitch); sign.x + i * pitch < crop.x + crop.width; i++) {
        tile(rectangle(sign.x + i * pitch, top - h, pitch, h), white);
    }
}

interface Fittings {
    flush?: boolean;
    upperBrick?: Wall['upperBrick'];
    // The last complete course occupied by the artwork and its neighbors.
    foot?: number;
    platform?: (floor: number, projection: Projection) => {
        left: number; right: number; bottom?: number; draw?: (context: WallContext) => void;
    };
    draw?: (context: WallContext) => void;
    left?: number;
    right?: number;
    bottom?: number;
}

// A landing can ask for a wider crop than the artwork alone needs.
// Keep those measurements with the fixtures that occupy the space.
function fittings(id: LandingWall, subject: WallSubject): Fittings {
    switch (id) {
        case 'courtAvenue': return { draw: context => courtPassage(context, 'avenue') };
        case 'courtRoad': return { draw: context => courtPassage(context, 'road') };
        case 'courtRamp': return { draw: context => courtRamp(context, 'upRight') };
        case 'courtRampAcross': case 'courtRoadRight': return { draw: context => courtRamp(context, 'upLeft') };
        case 'vanAlstLanding': return { draw: vanAlst };
        case 'greenpointLanding': return { draw: greenpoint };
        case 'nassauLanding': return { draw: nassau };
        case 'highExitsEarly': case 'highExits': case 'highFultonLeft': case 'highAdamsRight':
            return { flush: true, draw: context => highPassage(context, id === 'highAdamsRight' ? 'adams' : 'fulton') };
        case 'highAdamsBench': return adamsLanding(subject);
        case 'highCranberry': return cranberryLanding(subject);
        case 'highGeorge': return hotelLanding(subject);
        case 'sixtyFifthLanding': return {};
        case 'woodhavenLanding': {
            // On a short caption the patch can be wider than the entire sign.
            const center = patchCenter(subject.sign);
            return { draw: woodhaven, left: center - 1.5 * pitch, right: center + 1.5 * pitch };
        }
        case 'steinwayManhattan': {
            // The grille can extend below a single row of caption tiles.
            const vent = grilleBounds(subject);
            return { draw: manhattanStairs, left: vent.x - .15 * pitch, bottom: vent.y + vent.size + .15 * pitch };
        }
        case 'steinwayJamaica': return jamaicaStairs(subject, 'close');
        case 'steinwayStairwell': return jamaicaStairs(subject, 'full');
    }
}

function paving(wall: typeof landingWalls[LandingWall], subject: WallSubject, foot?: number) {
    if (!('base' in wall)) return;
    const { courses, stone, view } = wall.base;
    const curb = foot === undefined ? stoneTop(subject, pitch, courses) : foot + courses * pitch;
    const floor = curb + curbHeight(stone) * pitch;
    return { curb, floor, stone, projection: platformView(subject, floor, pitch, view) };
}

export function landingWall(id: LandingWall, subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const wall = landingWalls[id];
    const room = fittings(id, subject);
    const { above, below } = wall;
    const sides = 'sides' in wall ? wall.sides * pitch : 0;
    const left = Math.min(bounds.x - sides, room.left ?? bounds.x);
    const right = Math.max(bounds.x + bounds.width + sides, room.right ?? bounds.x);
    const y = Math.min(bounds.y, sign.y - above * pitch);
    // Keep the patch and handrail in the wide shots even if an
    // added direction or motif moves them farther down the wall.
    const end = bounds.y + bounds.height;
    const foot = room.foot ?? ('followArtwork' in wall ? end : sign.y + sign.height);
    const bottom = Math.max(end, room.bottom ?? end, foot + below * pitch);
    const area = { x: left, y, width: right - left, height: bottom - y };
    const base = paving(wall, subject, room.foot);
    const platform = base && room.platform?.(base.floor, base.projection);
    const farLeft = Math.min(left, platform?.left ?? left);
    const farRight = Math.max(right, platform?.right ?? right);
    return {
        grid: 'grid' in wall ? wall.grid : 'square', pitch,
        area, upperBrick: room.upperBrick, horizon: base?.projection.horizon,
        platform: base && {
            x: farLeft, y, width: farRight - farLeft,
            height: Math.max(Math.max(base.floor, bottom) + 2.4 * pitch, platform?.bottom ?? bottom) - y,
        },
        draw(context) {
            if (base) stoneBase(context, pitch, base.curb, base.stone, base.projection);
            room.draw?.(context);
            platform?.draw?.(context);
            // A narrow seam of mortar closes the joint between the
            // outermost pieces of blue or green glass and the wall.
            if (context.solid && !room.flush) {
                const rim = pitch * .048;
                context.tile(rectangle(sign.x - rim, sign.y - rim, sign.width + 2 * rim, sign.height + 2 * rim),
                    '#8e795e', -.18, 'plaster');
            }
        },
    };
}
