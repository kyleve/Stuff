import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { disc, passagePitch as pitch, type WallContext } from './geometry.ts';
import { courtRim } from './landing-catalog.ts';
import { miteredRim } from './landing-rim.ts';

const black = '#101317';
const edge = '#191719';

// The arrows face one another across the passage. Count from the
// half tile against the rim to the vertical run at each corner.
// https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_22_-_IND_Crosstown_Mezzanine.jpg
// https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_19_-_IND_Crosstown_Mezzanine.jpg
// https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_23_-_IND_Crosstown_Mezzanine,_IRT_Transfer.jpg
const turns = {
    upRight: { left: { after: 10, drop: 3 }, right: { after: 11, drop: -1 } },
    upLeft: { left: { after: 14, drop: -2 }, right: { after: 12, drop: 2 } },
};
type Incline = keyof typeof turns;

function stripe(context: WallContext, incline?: Incline) {
    const { sign, crop, tile } = context;
    const middle = sign.y + (sign.height - pitch) / 2;
    const lip = .11 * pitch;
    for (const side of [-1, 1]) {
        const start = side < 0 ? sign.x : sign.x + sign.width;
        const length = side < 0 ? start - crop.x : crop.x + crop.width - start;
        const turn = incline && turns[incline][side < 0 ? 'left' : 'right'];
        const drop = turn?.drop ?? 0;
        const corner = turn ? turn.after + 1 : Infinity;
        for (let i = 0, run = 0; run < length + lip; i++) {
            const w = turn && !i ? pitch / 2 : pitch;
            const x = side < 0 ? start - run - w : start + run;
            run += w;
            const atTurn = i === corner;
            const shift = atTurn ? Math.min(0, drop) : i < corner ? 0 : drop;
            const y = middle + shift * pitch;
            const rows = atTurn ? Math.abs(drop) + 1 : 1;
            for (let j = 0; j < rows; j++) {
                const top = y + j * pitch;
                tile(rectangle(x, top, w, pitch), black);
                if (!j) tile(rectangle(x, top - lip, w, lip), edge);
                if (j + 1 === rows) tile(rectangle(x, top + pitch, w, lip), edge);
                if (atTurn) {
                    // Cap only the exposed side at each end of the turn.
                    const left = incline === 'upLeft' ? j : rows - 1 - j;
                    if (left) tile(rectangle(x - lip, top, lip, pitch), edge);
                    if (left + 1 < rows) tile(rectangle(x + w, top, lip, pitch), edge);
                }
            }
        }
    }
    miteredRim(context, courtRim * pitch, edge);
}

// The two passages have different depths above the black molding.
// https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-11)_29_-_IND_Crosstown_Mezzanine.jpg
// https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_16_-_IND_Crosstown_Mezzanine.jpg
export function courtPassage(context: WallContext, exit: 'avenue' | 'road') {
    stripe(context);
    const { sign, tile, crop, overhang } = context;
    const road = exit === 'road';
    const center = sign.x + sign.width / 2;
    const top = sign.y - (road ? .68 : .48) * pitch;
    const period = 10 * pitch;
    const first = Math.floor((crop.x - center - pitch) / period);
    for (let i = first; center + i * period - pitch < crop.x + crop.width; i++) {
        const origin = center + i * period;
        const slab = (u: number, v: number, w: number, h: number) =>
            rectangle(origin + u * pitch, top + v * pitch, w * pitch, h * pitch);
        const panel = (u: number, v: number, w: number, h: number, color: string, level: number) =>
            tile(slab(u, v, w, h), color, level, 'plaster');
        for (let j = 0; top - j * pitch > crop.y; j++) panel(0, -j - 1, 10, 1, '#7a6751', -.12);
        overhang(slab(0, -.54, 10, .54), '#937e65', .21, { kind: 'soffit', reach: (road ? 1.55 : 1.24) * pitch });
        panel(0, -.53, 10, .16, '#624f38', .37);
        panel(0, -.17, 10, .11, '#ad9c81', .34);
        if (road) {
            for (let j = 0; j < 4; j++) {
                const y = -.86 - j * .49, x = 1.17 + j * .19;
                panel(0, y, 10, .45, '#493728', .38);
                panel(0, y, 10, .33, '#8d7558', .59);
                panel(0, y + .09, 10, .18, '#a79073', .78);
                panel(x, y - .06, .25, .48, '#5a4937', 1.08);
                panel(x + .034, y - .047, .18, .315, '#988468', 1.19);
                tile(disc(origin + (x + .126) * pitch, top + (y + .32) * pitch, .1 * pitch), '#4b3d30', 1.3, 'plaster');
            }
        } else {
            panel(0, -1.76, 10, 1.03, '#4a3a2d', .4);
            panel(0, -1.71, 10, .88, '#81674f', .66);
            panel(0, -1.4, 10, .36, '#978164', .81);
            panel(0, -1.25, 10, .085, '#af9978', .9);
            panel(-.18, -1.79, .39, 1, '#504331', 1.05);
            panel(-.15, -1.73, .33, .87, '#756349', 1.13);
        }
    }
}

// The railing climbs on round rosettes, then returns to the wall.
// Leave any custom direction strip above it.
function handrail({ bounds, sign, crop, tile, overhang }: WallContext, incline: Incline) {
    const direction = incline === 'upRight' ? 1 : -1;
    const center = sign.x + sign.width / 2;
    const y = Math.max(sign.y + sign.height, bounds.y + bounds.height) + 9.6 * pitch;
    const pointX = (u: number) => center + direction * u * pitch;
    const place = (shape: Polygon): Polygon => shape.map(([u, v]) => [pointX(u), y + v * pitch]);
    const slope = (u: number) => {
        const x = Math.max(-27, Math.min(17, u));
        // A short level section interrupts the second handrail.
        return incline === 'upRight' ? -.067 * x : -.087 * (x - Math.max(-3, Math.min(4, x)));
    };
    const metal = (u: number, v: number, r: number, color: string, level: number) =>
        tile(disc(pointX(u), y + v * pitch, r * pitch), color, level, 'plaster');
    const sockets = incline === 'upRight' ? [-18, -10.5, -3, 5.5, 12, 20] : [-18, -10.5, -3, 4, 13, 20];
    const joints = incline === 'upRight' ? [-27, 17, 20] : [-27, -3, 4, 17, 20];
    const run = direction > 0 ? center - crop.x : crop.x + crop.width - center;
    // Continue one full bay outside the crop. Otherwise the shadow
    // fades as if the metal returned to the wall at the picture edge.
    const bay = 9;
    for (let u = -27; (u + bay) * pitch >= -run; u -= bay) {
        sockets.push(u);
        joints.unshift(u - bay);
    }
    for (const x of sockets) {
        const v = slope(x) + (x === 20 ? 0 : .63);
        metal(x, v, .46, '#211f20', .4);
        metal(x, v - .031, .42, '#484a4e', .62);
        metal(x, v - .09, .35, '#9a9eaa', .68);
        metal(x, v + .044, .36, '#38383b', .73);
        metal(x, v, .19, '#545358', .77);
        if (x < 20) tile(place(rectangle(x - .135, slope(x), .27, .71)), '#141416', .98, 'plaster');
    }
    for (let i = 1; i < joints.length; i++) {
        const a = joints[i - 1], b = joints[i];
        const band = (v: number, h: number) => place([
            [a, slope(a) + v], [b, slope(b) + v], [b, slope(b) + v + h], [a, slope(a) + v + h],
        ]);
        overhang(band(-.164, .34), '#141417', 1.18, { kind: 'rail', drop: 1.15 * pitch });
        tile(band(-.152, .17), '#535053', 1.36, 'plaster');
        tile(band(-.104, .063), '#ccc8c6', 1.57, 'plaster');
        tile(band(-.097, .032), '#ede7e3', 1.68, 'plaster');
    }
}

// One pale expansion joint cuts through the black band itself.
// On the opposite wall it is only one tile from the arrow.
function expansionJoint({ sign, crop, tile }: WallContext, incline: Incline) {
    const x = sign.x - (incline === 'upRight' ? 7 : 1) * pitch;
    const start = sign.y + (sign.height - pitch) / 2;
    for (let row = -2; start + row * pitch < crop.y + crop.height; row++) {
        const y = start + row * pitch;
        const color = row < 4 ? '#bcb6ab' : row < 7 ? '#a59b89' : '#8d816e';
        tile(rectangle(x - .05 * pitch, y, .108 * pitch, pitch), color, .04, 'plaster');
    }
}

export function courtRamp(context: WallContext, incline: Incline) {
    stripe(context, incline);
    expansionJoint(context, incline);
    handrail(context, incline);
    // A closed metal tray hangs in front of the lights. The wall
    // still catches a long reflection below it.
    const { sign, crop, tile, overhang } = context;
    const top = sign.y - (incline === 'upRight' ? 2.17 : 2.35) * pitch;
    const origin = sign.x + sign.width / 2 + 4.4 * pitch;
    const span = 16;
    const first = Math.floor((crop.x - origin) / pitch / span);
    for (let i = first; origin + (i * span - 2.5) * pitch < crop.x + crop.width; i++) {
        const x = origin + i * span * pitch;
        const slab = (u: number, v: number, w: number, h: number) =>
            rectangle(x + u * pitch, top + v * pitch, w * pitch, h * pitch);
        const panel = (u: number, v: number, w: number, h: number, color: string, level: number) =>
            tile(slab(u, v, w, h), color, level, 'plaster');
        for (let j = 3; top - j * pitch > crop.y; j++) panel(0, -j - 1, span, 1, '#474339', -.12);
        panel(0, -3.01, span, 2.74, '#585245', -.05);
        for (const side of [-1, 1]) {
            panel(side * 2, -3.02, .109, 2.14, '#332f2b', .23);
            panel(side * 2 - .31, -1.42, .71, .28, '#171619', .54);
        }
        overhang(slab(0, -1.19, span, 1.28), '#141319', .73, { kind: 'soffit', reach: 1.85 * pitch });
        panel(.04, -1.09, span - .08, .83, '#32363b', .94);
        if (incline === 'upLeft') {
            for (const v of [-.73, -.43]) panel(0, v, span, .036, '#141315', 1);
        }
        panel(.04, -.24, span - .08, .17, '#464545', 1.04);
    }
}
