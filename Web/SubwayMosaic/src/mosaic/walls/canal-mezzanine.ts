import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, paintedWall, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';
import type { Projection } from './perspective.ts';

const caseHeight = 10.85 * pitch;

// Seven white squares fit below UPTOWN. At the top the cinder
// block starts behind the indicator, five courses above the name.
// https://www.nycsubway.org/perl/show?122210
// https://commons.wikimedia.org/wiki/File:Canal_St_IND_mezzanine_vc.jpg
export function canalMezzanine({ sign, bounds }: WallSubject) {
    const right = Math.min(sign.x - 4.93 * pitch, bounds.x - 1.5 * pitch);
    const left = right - 14.7 * pitch;
    const top = sign.y - pitch;
    return {
        x: left, width: sign.x + sign.width - left, top: sign.y - 11.21 * pitch,
        // Even a one-row caption needs a whole course under the case.
        curb: top + (Math.ceil(caseHeight / pitch) + 1) * pitch,
        draw(context: WallContext, view: Projection) {
            beams(context, view);
            indicator(context);
            if (context.crop.x < right + pitch) poster(context, left, right, top);
        },
    };
}

function beams(context: WallContext, { middle, horizon }: Projection) {
    const { crop, sign, tile, overhang, stencil } = context;
    const bay = 13.45 * pitch;
    const start = sign.x + 5.03 * pitch;
    const foot = sign.y - 5.1 * pitch;
    const roof = foot - 4.24 * pitch;
    const first = Math.floor((Math.min(crop.x, middle) - start) / bay) - 1;
    const last = Math.ceil((Math.max(crop.x + crop.width, middle) - start) / bay) + 1;
    const paint = (shape: Polygon, color: string, z: number) => tile(shape, color, z, 'plaster');
    // The blocks extend behind the beams. Align the stepped joints
    // to the light on the left of the conduit, even in portrait crops.
    for (let i = first; i <= last; i++) {
        const x = start + i * bay;
        overhang(rectangle(x, roof, bay, foot - roof), '#56482d', .19, { kind: 'soffit', reach: .66 * pitch });
        const width = bay / 3;
        const block = (u: number, y: number, w: number) => {
            paint(rectangle(u, y, w, 2.08 * pitch), '#726143', .21);
            paint(rectangle(u + .041 * pitch, y + .037 * pitch, w - .082 * pitch, 2.016 * pitch), '#968361', .24);
        };
        for (let j = 0; j < 3; j++) block(x + j * width, roof, width);
        block(x, roof + 2.08 * pitch, width / 2);
        block(x + .5 * width, roof + 2.08 * pitch, width);
        block(x + 1.5 * width, roof + 2.08 * pitch, width);
        block(x + 2.5 * width, roof + 2.08 * pitch, width / 2);
        // Both banks of tubes throw the edge of the joist onto
        // the wall. One shadow crosses the other above the blue.
        for (const side of [-1, 1]) {
            const u = x - 1.31 * pitch, a = u + side * 3.58 * pitch;
            stencil([[x - 2.61 * pitch, foot], [x, foot], [a, foot + 2.46 * pitch]],
                side > 0 ? '#c9c9cb' : '#d0d0d1');
        }
        for (let j = 0; j < 27; j++) {
            const r = (.06 + .00346 * j * j) * pitch;
            stencil(rectangle(x, roof, bay, r), '#dbdad9');
            stencil(rectangle(x, roof, .46 * r, foot - roof), '#d8d7d5');
        }
    }
    conduits(context);
    // At each depth scale the joist, both tubes and the ceiling
    // from the same vanishing point as the floor slabs.
    const point = (x: number, y: number, s: number): Point => [middle + s * (x - middle), horizon + s * (y - horizon)];
    for (let s = 1; point(middle, foot, s)[1] > crop.y; s *= 1.66) {
        const near = s * 1.66;
        const face = (x: number, y: number, w: number, h: number): Polygon => [
            point(x, y, s), point(x + w, y + h, s), point(x + w, y + h, near), point(x, y, near),
        ];
        for (let i = first; i <= last; i++) tile(face(start + i * bay, roof, bay, 0), '#998768', .28, paintedWall);
        for (let i = first; i <= last; i++) {
            const x = start + i * bay;
            const light = x + 3.18 * pitch;
            for (let j = 9; j > 0; j--) {
                const w = (.58 + .043 * j ** 2) * pitch;
                const glow = Math.round(32 * (1 - j / 9));
                const color = (0x998768 + glow * 0x010101).toString(16);
                paint(face(light - w, roof, 2 * w, 0), '#' + color, .31);
            }
            paint(face(light - .74 * pitch, roof, 1.48 * pitch, 0), '#63594b', .34);
            paint(face(light - .62 * pitch, roof, 1.24 * pitch, 0), '#b4a788', .36);
            for (const offset of [-.28, .28]) {
                const u = light + offset * pitch;
                paint(face(u - .245 * pitch, roof + .22 * pitch, .49 * pitch, 0), '#d8d6c9', .39);
                paint(face(u - .19 * pitch, roof + .22 * pitch, .38 * pitch, 0), '#fffdf9', .41);
                paint(disc(...point(u, roof + .22 * pitch, s), .2 * pitch * s), '#fffbed', .48);
            }
        }
        for (let i = first; i <= last; i++) {
            const x = start + i * bay;
            const left = x - 2.61 * pitch;
            const side = middle > x ? x : left;
            if (middle < left || middle > x) {
                paint(face(side, foot, 0, roof - foot), '#d8d1c7', .57);
                // Interpolate the shadow in one coat. Overlapping
                // stencils would compound their tint along the joint.
                if (s === 1) for (let j = 0; j < 39; j++) {
                    const far = 1 + .00016 * j * j, close = 1 + .00016 * (j + 1) ** 2;
                    const color = (0x8c857b + j * 0x020202).toString(16);
                    paint([point(side, foot, far), point(side, roof, far), point(side, roof, close), point(side, foot, close)],
                        '#' + color, .58);
                }
            }
            const base = face(left, foot, x - left, 0);
            if (s === 1) overhang(base, '#54472d', .74, { kind: 'soffit', reach: 1.34 * pitch });
            else paint(base, '#54472d', .74);
            paint(face(left + .09 * pitch, foot, 2.41 * pitch, 0), '#716042', .78);
        }
    }
}

// The two conduits leave the right side of the case together,
// then bend over the blockwork and disappear behind a joist.
function conduits({ tile, sign }: WallContext) {
    const at = (x: number, y: number): Point => [sign.x + x * pitch, sign.y + y * pitch];
    for (const offset of [.79, 0]) {
        const side = (u: number) => Array.from({ length: 24 }, (_, i) => {
            const t = i / 23;
            const bend = 3 * t * t - 2 * t * t * t;
            return at(4.24 + 7.56 * t + offset, -4.85 - bend * 4.52 + u);
        });
        for (const drop of [.52, .21]) {
            const shadow = side(drop).reverse().map(([x, y]): Point => [x + .19 * pitch, y + .11 * pitch]);
            tile([...side(0), ...shadow], drop === .21 ? '#71634c' : '#82775c', .8, 'plaster');
        }
        const tube = (a: number, b: number, color: string, z: number) =>
            tile([...side(a), ...side(b).reverse()], color, z, 'plaster');
        tube(-.26, .32, '#282623', .83);
        tube(-.183, .132, '#94856b', .9);
        tube(-.138, -.07, '#dfcda8', .93);
    }
    tile([at(7.65, -8.01), at(9.41, -6.48), at(9.24, -6.22), at(7.45, -7.79)], '#302722', .95, 'plaster');
    tile([at(7.73, -7.91), at(9.36, -6.48), at(9.28, -6.39), at(7.66, -7.82)], '#887258', .98, 'plaster');
    tile(disc(...at(8.52, -6.26), .22 * pitch), '#ddd4a8', 1.03, 'plaster');
}

function indicator({ tile, sign, overhang }: WallContext) {
    const at = (x: number, y: number): Point => [sign.x + x * pitch, sign.y + y * pitch];
    const plate = (x: number, y: number, w: number, h: number, color: string, z: number) =>
        tile(rectangle(...at(x, y), w * pitch, h * pitch), color, z, 'plaster');
    plate(4.12, -5.13, 2.94, .93, '#393128', .96);
    overhang([at(-5.74, -5.4), at(6.17, -5.4), at(6.17, -3.1), at(-4.88, -3.1), at(-5.74, -3.32)],
        '#141213', 1, { kind: 'ledge', reach: 1.08 * pitch });
    plate(-5.73, -5.34, 11.87, 1.91, '#353235', 1.06);
    plate(-4.63, -4.81, 8.06, .76, '#473f3a', 1.1);
    tile([at(-5.73, -5.34), at(-4.16, -4.96), at(-4.16, -3.67), at(-5.73, -3.43)], '#272425', 1.13, 'plaster');
    tile([at(3.82, -5.34), at(6.14, -5.34), at(6.14, -3.43)], '#131117', 1.13, 'plaster');
    for (const [x, y] of [[-.68, -5.09], [5.39, -4.72], [5.39, -4.18]]) {
        tile(disc(...at(x, y), .093 * pitch), '#aca893', 1.16, 'plaster');
    }
    const lit = random(122210);
    for (const row of [0, 1]) {
        for (let i = 0; i < 54; i++) {
            if (i > 21 && i < 28 || lit() < (row ? .25 : .57)) continue;
            plate(-3.82 + .112 * i, -4.69 + row * .42, .084, .078, row ? '#ff8463' : '#df7456', 1.21);
        }
    }
}

// Keep the dimensions of the dark advertising case. The artwork
// inside is an illustration of a skyline.
function poster({ tile, overhang }: WallContext, left: number, right: number, top: number) {
    const width = right - left;
    const frame = (v: number) => rectangle(left + v, top + v, width - 2 * v, caseHeight - 2 * v);
    overhang(frame(0), '#1b1510', .54, { kind: 'upright', side: 'right', reach: .44 * pitch });
    tile(frame(.073 * pitch), '#787064', .58, 'plaster');
    tile(frame(.156 * pitch), '#202027', .64, 'plaster');
    const ink = (x: number, y: number, w: number, h: number, color: string) =>
        tile(rectangle(left + x * pitch, top + y * pitch, w * pitch, h * pitch), color, .68, 'plaster');
    for (let i = 0; i < 42; i++) {
        const color = (0x202027 + i * 0x020202).toString(16);
        ink(.24, .38 + .16 * i, 14.22, .17, '#' + color);
    }
    const roll = random(310);
    for (let row = 0; row < 3; row++) {
        for (let x = .26; x < 14.36;) {
            const width = Math.min(14.39 - x, .23 + roll() * (row ? 1.16 : .52));
            const y = 3.84 + 1.62 * row + roll() * 2.83;
            const facade = ['#363939', '#212526', '#101116'][row];
            ink(x, y, width, 10.52 - y, facade);
            ink(x, y, .18 * width, 10.52 - y, '#474a48');
            if (roll() < .64) ink(x + .18 * width, y - .29, .58 * width, .29, facade);
            if (roll() < .27) ink(x + .43 * width, y - 1.53, .06, 1.53, facade);
            for (let j = y + .21; j < 10.21; j += .26) {
                if (roll() < .46) ink(x + .26 * width, j, width * .42, .076, '#848681');
            }
            x += width;
        }
    }
}
