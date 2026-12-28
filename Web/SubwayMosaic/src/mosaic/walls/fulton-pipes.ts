import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { bowl, curve } from '../ind/print-curves.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// Thin rust comes through the yellow paint at the clips. On one
// wall a second, heavier iron pipe sits two courses above.
// https://www.nycsubway.org/perl/show?114078
// https://commons.wikimedia.org/wiki/File:Fulton_St_wall_vc.jpg
const metal = {
    yellow: ['#432907', '#7a4c14', '#b9880f', '#e3ae0e', '#f7cb2b', '#ca8f07', '#694316'],
    bronze: ['#302421', '#49342a', '#66471c', '#896a2c', '#bd9552', '#9c7444', '#413123'],
    iron: ['#241b1a', '#352626', '#402e2b', '#574444', '#4a3836', '#392725', '#211a1e'],
};

// Support centers on the two pipes are staggered. Measure the
// height up from the last course and the first clamp from the name.
type Run = readonly [finish: keyof typeof metal, rise: number, clamp: number, interval: number];

export function conduit(
    context: WallContext, bottom: number, [finish, rise, clamp, interval]: Run, from = -Infinity, to = Infinity,
) {
    const y = bottom - rise * pitch;
    const { sign, crop, overhang, tile } = context;
    if (y > crop.y + crop.height + pitch || y < crop.y - 2 * pitch) return;
    const iron = finish === 'iron';
    const step = interval * pitch;
    const origin = sign.x + clamp * pitch - step / 2;
    const r = (iron ? .329 : .236) * pitch;
    const first = Math.floor((crop.x - origin) / step);
    const colors = metal[finish];
    for (let i = first; origin + i * step < crop.x + crop.width; i++) {
        const x = origin + i * step;
        const left = Math.max(x, from), right = Math.min(x + step, to);
        if (right <= left) continue;
        const mount = x + step / 2;
        if (mount > left && mount < right) {
            if (iron) {
                tile(rectangle(mount - .14 * pitch, y, .28 * pitch, .86 * pitch), '#211819', .39, 'plaster');
                tile(disc(mount, y + .77 * pitch, .12 * pitch), '#514239', .41, 'plaster');
            } else {
                tile(disc(mount, y + .435 * pitch, .37 * pitch), '#362316', .28, 'plaster');
                tile(disc(mount, y + .49 * pitch, .306 * pitch), '#8f621e', .4, 'plaster');
            }
        }
        overhang(rectangle(left, y - r, right - left, 2 * r), colors[0], .63, { kind: 'rail', drop: .51 * pitch });
        for (let j = 1; j < colors.length; j++) {
            // Stack the lit lanes down the barrel. The lowest face
            // turns away from the lamp and falls back into shadow.
            const top = y + (j / colors.length * 2 - 1) * r;
            tile(rectangle(left, top, right - left, y + r - top), colors[j], .74 + .03 * j, 'plaster');
        }
        if (mount > left && mount < right) {
            const strap = rectangle(mount - .144 * pitch, y - r * 1.25, .288 * pitch, r * (iron ? 2.41 : 3.53));
            tile(strap, iron ? '#291f22' : '#674023', 1.1, 'plaster');
            tile(rectangle(mount - .12 * pitch, y - .24 * r, .231 * pitch, r * .61),
                iron ? '#56403b' : '#946f41', 1.18, 'plaster');
        }
    }
}

// The thin 6 projects out toward the train. Map the two strokes of
// the lower bowl onto the same tilted quadrilateral as the stem.
function six({ sign, tile, fired, overhang }: WallContext, y: number) {
    const x = sign.x - .94 * pitch;
    const point = (u: number, v: number): Point => [x + u * pitch, y + v * pitch];
    tile(rectangle(x - .71 * pitch, y - .108 * pitch, 1.14 * pitch, .22 * pitch), '#534836', .36, 'plaster');
    for (const dx of [-.58, .31]) tile(disc(x + dx * pitch, y, .09 * pitch), '#322921', .47, 'plaster');
    const edge: Polygon = [point(-.047, -.69), point(.477, -.88), point(.191, 1.08), point(-.34, 1.35)];
    overhang(edge, '#372c26', .76, { kind: 'upright', side: 'right', reach: .76 * pitch });
    const six: Polygon[] = [
        ...bowl(.639, .263, .233, .46, .57),
        [
            ...curve([.237, .639], [.24, .418], [.374, .279], [.578, .145]),
            [.676, .192], ...curve([.676, .192], [.448, .334], [.341, .479], [.341, .639]),
        ],
    ];
    fired(edge.map(([u, v]) => [u - .036 * pitch, v]), '#927c64', [{ color: '#3d3431', marks: six }], .84);
    for (const [dx, dy] of [[.213, -.71], [-.087, 1.13]]) {
        tile(rectangle(x + dx * pitch, y + dy * pitch, .058 * pitch, .15 * pitch), '#352825', .89, 'plaster');
    }
    for (const dx of [-.36, .28]) {
        tile(disc(x + dx * pitch, y + .164 * pitch, .117 * pitch), '#422e27', .94, 'plaster');
        tile(disc(x + (dx - .04) * pitch, y + .139 * pitch, .061 * pitch), '#624b3d', .97, 'plaster');
    }
}

function bracket({ tile, overhang }: WallContext, x: number, y: number) {
    const part = (dx: number, dy: number, w: number, h: number) =>
        rectangle(x + dx * pitch, y + dy * pitch, w * pitch, h * pitch);
    overhang(part(-.121, -.53, .267, 1.08), '#453631', .5, { kind: 'upright', reach: .308 * pitch });
    tile(part(-.084, -.49, .169, .98), '#88796a', .61, 'plaster');
    tile(part(-.078, -.46, .036, .85), '#b2a190', .64, 'plaster');
    for (const end of [-1, 1]) {
        const offset = end * .55;
        tile(part(-.32, offset - .094, .681, .192), '#4e423d', .65, 'plaster');
        tile(part(-.247, offset - .063, .543, .114), '#948174', .67, 'plaster');
        tile(part(-.509, offset + .02, .384, .041), '#3e3835', .68, 'plaster');
        for (const dx of [-.203, .219]) tile(disc(x + dx * pitch, y + offset * pitch, .061 * pitch), '#302422', .71, 'plaster');
    }
}

// A broad tide mark darkens the white courses towards the foot.
// https://www.nycsubway.org/perl/show?98431
function waterMarks({ sign, crop, stencil }: WallContext, bottom: number) {
    if (bottom - 5 * pitch >= crop.y + crop.height) return;
    const left = Math.floor((crop.x - sign.x) / pitch);
    const shades = ['#8e8c88', '#a39f9d', '#b9b4ac', '#cac1b9', '#d6d2ca'];
    for (let i = left; sign.x + i * pitch < crop.x + crop.width; i++) {
        const x = sign.x + i * pitch, roll = random(414 + i);
        const high = roll() < .77 ? 5 : 4;
        for (let row = 0; row < high; row++) {
            const n = Math.min(4, row + (roll() < .087 ? 1 : 0));
            stencil(rectangle(x, bottom - (row + 1) * pitch, pitch, pitch), shades[n]);
        }
        for (let n = 0; n < 6; n++) {
            const u = x + roll() * .86 * pitch, length = (.21 + high * .71 * roll()) * pitch;
            const width = (.021 + .11 * roll()) * pitch;
            stencil([[u, bottom], [u + width / 2, bottom - length], [u + width, bottom]], n % 3 ? '#d3cfc8' : '#bfb4af');
        }
    }
}

// Rust and dirt collect at a small tear in the paint and spread
// down from it. The largest patches sit just above the iron pipe.
// https://commons.wikimedia.org/wiki/File:Fulton_Street_Station_January_2025_001.jpg
function rust({ sign, crop, stencil }: WallContext, height: number) {
    if (height - pitch > crop.y + crop.height || height + pitch < crop.y) return;
    const start = Math.floor((crop.x - sign.x) / pitch) - 1;
    for (let col = start; sign.x + (col - 1) * pitch < crop.x + crop.width; col++) {
        const roll = random(col + 71241);
        const x = sign.x + (col + .57) * pitch;
        const run = .29 * roll();
        for (let i = 0; i < 12; i++) {
            const u = x + (roll() - .5) * pitch;
            const v = height - pitch * (.23 + run * roll());
            const r = pitch * (.013 + .076 * roll());
            const stain = Array.from({ length: 7 }, (_, j): Point => {
                const angle = j * Math.PI * 2 / 7;
                return [u + r * Math.cos(angle), v + r * (.31 + roll()) * Math.sin(angle)];
            });
            stencil(stain, i % 5 ? '#cabca8' : '#a18971');
        }
    }
}

const runs = {
    shadow: [['iron', 5.67, 8.24, 15.6], ['bronze', 2.84, 2.13, 15.6]],
    long: [['bronze', 3.54, 4.89, 16]],
    tail: [['iron', 5.81, 2.51, 15.3], ['yellow', 3.17, -1.74, 15.3]],
    six: [['yellow', 3.1, 9.44, 14.2]],
    brace: [['iron', 5.42, 6.98, 16.4], ['yellow', 2.96, -3.74, 15.3]],
    lilac: [['yellow', 2.96, 9.12, 15.4]],
} as const;

export function fultonPipes(view: keyof typeof runs) {
    return (context: WallContext, bottom: number) => {
        const { sign } = context;
        if (view === 'six' || view === 'long') waterMarks(context, bottom);
        if (view === 'brace') rust(context, bottom - runs.brace[0][1] * pitch);
        if (view === 'six') six(context, bottom - 11.41 * pitch);
        if (view === 'brace' || view === 'tail') {
            const [right, rise] = view === 'tail' ? [9.4, 8.96] : [13.47, 8.33];
            bracket(context, sign.x + sign.width + right * pitch, bottom - rise * pitch);
        }
        for (const pipe of runs[view]) conduit(context, bottom, pipe);
    };
}
