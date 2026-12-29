import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';
import type { Recess } from './trackside.ts';

// July 2018. The drain streaks run over multiple materials and
// several changes of course. Paint them over the glaze so the joints
// remain visible. The darkest cluster is just left of the opening.
// https://commons.wikimedia.org/wiki/File:West_4_Street_NYC_Subway.jpg
function wall(context: WallContext) {
    const { sign, stencil } = context;
    fascia(context);
    const roll = random(4371);
    const at = (x: number, y: number): Point => [sign.x + x * pitch, sign.y + y * pitch];
    for (const [x, start, end, width, count] of [
        [-21.28, 6.2, 10, 2.94, 6], [-17.5, 10, 14, 2.7, 18], [-14.68, 10.95, 14, 1.43, 22], [-7.91, 10.69, 14, .41, 8],
        [-5.12, -.59, 14, 2.51, 14], [-2.73, -9.2, 14, 3.3, 49], [.39, -9.1, 6, 1.94, 7],
        [6.94, -9.11, 6, .74, 11], [8.81, .05, 14, 2.67, 24], [19, 2, 10.86, 8, 6],
    ]) {
        for (let i = 0; i < count; i++) {
            const u = x + (roll() - .5) * width;
            const top = start + (end - start) * roll() * .88;
            const bottom = top + (.3 + .7 * roll()) * (end - top);
            const radius = .014 + .048 * roll();
            const color = roll() < .17 ? '#65442d' : roll() < .4 ? '#aa885e' : '#caad8c';
            const side = (w: number) => Array.from({ length: 16 }, (_, j) => {
                const t = j / 15;
                return at(u + w * (.38 + roll()) + .038 * (roll() - .9 * t), top + t * (bottom - top));
            });
            stencil([...side(-radius), ...side(radius).reverse()], color);
        }
    }
}

// Two long folded panels span the white running bond. The channel
// above them is dark even when both rows of lamps are on.
function fascia({ sign, crop, tile, overhang }: WallContext) {
    const middle = sign.x + sign.width / 2;
    const width = 28 * pitch;
    const first = Math.floor((crop.x - middle) / width);
    for (let i = first; middle + i * width < crop.x + crop.width; i++) {
        const x = middle + i * width;
        const strip = (y: number, h: number, color: string) =>
            tile(rectangle(x, sign.y + y * pitch, width, h * pitch), color, .37, 'plaster');
        strip(-15.16, 3.64, '#382f30');
        strip(-13.87, 1.46, '#464042');
        overhang(rectangle(x, sign.y - 12.31 * pitch, width, 3.13 * pitch), '#504542', .31,
            { kind: 'ledge', reach: 3.86 * pitch });
        strip(-12.17, 1.44, '#9b8b80');
        strip(-12.11, .084, '#cabbaa');
        strip(-10.59, 1.21, '#b3a398');
        strip(-10.46, .091, '#cbb7a6');
        for (const u of [.39, .51]) {
            tile(rectangle(x + u * width, sign.y - 12.18 * pitch, .07 * pitch, 2.84 * pitch), '#7a6a58', .48, 'plaster');
        }
    }
}

function inside({ tile, stencil, overhang }: WallContext, { top, back, right }: Recess) {
    const point = (x: number, y: number): Point => [right + x * pitch, top + (8.25 + y) * pitch];
    const roll = random(472);
    const rough = (x: number, y: number, width: number, height: number, color: string) => {
        const chip = Array.from({ length: 14 }, (_, i) => {
            const angle = i * Math.PI / 7;
            const v = Math.max(x < 0 ? .02 : -.96, y + height * Math.sin(angle) * (.19 + .4 * roll()));
            return point(x + width * Math.cos(angle) * (.16 + .42 * roll()), v);
        });
        tile(chip, color, -.35, 'cement');
    };

    // The right jamb is blackened all the way up the opening. The
    // painted base steps up by one square at the same joint.
    const seam: Polygon = Array.from({ length: 80 }, (_, i) => back(6.71 + .23 * roll() + .63 * (i / 80) ** 8, 8 - i / 10));
    stencil([...seam, back(8, 0), back(8, 8)], '#2e2825');
    overhang([back(7.74, 0), point(0, -8.25), point(0, -.9), back(7.53, 8)],
        '#1e1719', .21, { kind: 'upright', reach: 1.44 * pitch, side: 'left' });
    overhang([point(-8.62, -8.17), back(.07, 0), back(.04, 8), point(-8.61, 0)],
        '#372b1f', .24, { kind: 'upright', reach: .84 * pitch, side: 'right' });
    const edge = Array.from({ length: 172 }, (_, i) => point(i * 32.36 / 171, -1 + .09 * roll()));
    tile([...edge, point(32.36, .11), point(0, .11)], '#40322c', .08, 'plaster');
    for (const x of [-8.58, -1.58]) {
        tile([point(x, -1.2), point(x + 1.58, 0), point(x + 2.11, 9), point(x, 9)], '#120e10', -.39, 'plaster');
    }

    // Chipped black paint exposes lighter cement. The longer mineral
    // trails to the right fade below the edge of the platform.
    for (const [start, length, count] of [[-29, 5, 63], [-7, 5.34, 62], [4, 9, 110], [11, 17, 270]]) {
        for (let i = 0; i < count; i++) {
            const x = start + length * roll();
            const y = (x < 0 ? .26 : -.73) + (x > 13 ? 6 : 3) * roll() ** 2;
            const dark = roll() < .58;
            rough(x, y, .09 + .69 * roll(), .16 + (x > 11 ? 2.97 : 1.13) * roll(),
                dark ? '#53463c' : roll() < .21 ? '#b9a384' : '#857666');
        }
    }
    for (let i = 0; i < 126; i++) {
        const x = 10.6 + 17.6 * roll(), y = -.89 + 4.22 * roll();
        tile([point(x - .063, y), point(x + .031, y), point(x - .39 * roll(), 4.34 + 4.75 * roll())],
            i % 2 ? '#756252' : '#372b25', -.04, 'plaster');
    }
    tile([point(7.27, 6.94), point(7.53, 6.19), point(10.18, 6.31), point(10.71, 7.28),
        point(10.71, 8.69), point(7.28, 9.14)], '#181415', .06, 'plaster');
    paintMarks(tile, point);
}

// The two chalky marks on the black base survive only in fragments.
// Follow the interrupted strokes, without assigning a reading to them.
function paintMarks(tile: WallContext['tile'], point: (x: number, y: number) => Point) {
    const roll = random(728);
    const stroke = (path: Point[], pink = false) => {
        for (let i = 1; i < path.length; i++) {
            const [x, y] = path[i - 1];
            const dx = path[i][0] - x, dy = path[i][1] - y;
            const steps = Math.ceil(6 * Math.hypot(dx, dy));
            for (let j = 0; j < steps; j++) {
                const t = j / steps;
                const u = x + dx * t, v = y + dy * t;
                const r = .11 + .106 * roll();
                const piece = Array.from({ length: 9 }, (_, k) =>
                    point(u + r * (.51 + .57 * roll()) * Math.cos(k * .7), v + r * (.51 + .57 * roll()) * Math.sin(k * .7)));
                tile(piece, pink ? '#b3535f' : roll() < .28 ? '#bb5134' : '#df7054', .1, 'plaster');
            }
        }
    };
    stroke([[-23.8, 4.42], [-23.61, 2.15], [-24.14, 1.95], [-24.24, 2.92],
        [-23.03, 3.09], [-23.29, 4.06], [-22.41, 4.43], [-21.63, 4.13], [-22.09, 3.43]]);
    stroke([[-21.22, .56], [-20.85, 1.43], [-19.96, .98], [-18.94, .62], [-18.26, .69], [-18.6, 1.42]]);
    stroke([[-20.14, 3.1], [-18.51, 3.05]]);
    stroke([[-19.27, 2.32], [-19.42, 4.27]]);
    stroke([[-18.29, 2.05], [-17.65, 2.12], [-17.27, 2.68], [-17.78, 3.06],
        [-17.01, 3.54], [-17.19, 4.06], [-18.02, 4.23]]);
    stroke([[-15.78, 2.23], [-16.62, 2.24], [-16.79, 3.01], [-16.04, 3.17],
        [-15.59, 3.79], [-15.75, 4.4], [-16.83, 4.37]]);
    stroke(Array.from({ length: 17 }, (_, i) =>
        [-11.45 + 1.19 * Math.sin(i * .4), 3.19 + 1.32 * Math.cos(i * .4)]), true);
    stroke([[-12.1, 2.95], [-11.91, 3.85], [-11.44, 3.35], [-11.18, 3.85], [-10.89, 2.96]], true);
    stroke([[-11.47, 4.42], [-11.21, 5.92], [-11.8, 5.46], [-11.21, 6.07], [-10.88, 5.37]], true);
}

export const platformWeathering = { wall, inside };
