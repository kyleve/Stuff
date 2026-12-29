import { curve, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { disc, paintedWall, passagePitch as pitch, type WallContext } from './geometry.ts';

// Each band covers the same angle around the barrel. The narrow
// bands at its top and bottom turn away from the viewer.
export function barrel(
    radius: number, z: number, paint: string[],
    place: (top: number, bottom: number, color: string, depth: number) => void,
) {
    const angle = Math.PI / paint.length;
    for (const [j, color] of paint.entries()) {
        place(-radius * Math.cos(j * angle), -radius * Math.cos((j + 1) * angle), color,
            z + .27 * Math.sin((j + .5) * angle));
    }
}

const iron = ['#392830', '#634f40', '#a28b6d', '#c9b291', '#d8c09d', '#e3d0ad',
    '#efe3c4', '#fdf1d7', '#f3e5c6', '#d5bf9e', '#aa8967', '#4e3c36'];
const small = ['#261f1b', '#6c5c45', '#b19b79', '#d3c3a4', '#e4d2b1', '#dac59d', '#96795c', '#4d4035'];
const red = ['#2d2420', '#301b19', '#431d1a', '#481c18', '#591b16', '#671c16', '#762019',
    '#82221a', '#94271e', '#a02c20', '#a33528', '#af3d2f', '#b64232', '#b93d2c', '#b63623', '#b53522',
    '#ba3823', '#bf3b25', '#be3926', '#ca4f34', '#c84930', '#ae3323', '#a1301f', '#922a1b', '#792319'];
const shade = ['#140f0e', '#281d18', '#4b382b', '#76583c', '#4c392a', '#211613'];

// Follow the bends with a single strip of enamel between each
// pair of outlines. Offsetting vertically would pinch the pipe
// on a diagonal and leave a step at a coupling.
export function tubeSection(path: Polygon, x: number, y: number, ends: 'level' | 'free', scale = pitch) {
    const normal = path.map((_, i): Point => {
        if (ends === 'level' && (i === 0 || i === path.length - 1)) return [0, 1];
        const [a, b] = path[Math.max(0, i - 1)];
        const [u, v] = path[Math.min(path.length - 1, i + 1)];
        const length = Math.hypot(u - a, v - b);
        return [(b - v) / length, (u - a) / length];
    });
    const edge = (distance: number) => path.map(([u, v], i): Point => [
        x + (u + distance * normal[i][0]) * scale,
        y + (v + distance * normal[i][1]) * scale,
    ]);
    return (top: number, bottom: number) => [...edge(top), ...edge(bottom).reverse()];
}

function run({ sign, tile, crop }: WallContext, path: Polygon, r: number, z: number, colors: string[]) {
    const strip = tubeSection(path, sign.x, sign.y, 'level');
    barrel(r, z, colors, (top, bottom, color, depth) => {
        tile(strip(top, bottom), color, depth, paintedWall);
        // Repeat complete lengths on either side. The bevel at the
        // first elbow must survive a change in the export margin.
        const [x, y] = path[0], [u, v] = path[path.length - 1];
        const extend = (a: number, b: number) =>
            tile(rectangle(sign.x + a * pitch, sign.y + (b + top) * pitch, 16 * pitch, (bottom - top) * pitch),
                color, depth, paintedWall);
        for (let t = x; sign.x + t * pitch > crop.x; t -= 16) extend(t - 16, y);
        for (let t = u; sign.x + t * pitch < crop.x + crop.width; t += 16) extend(t, v);
    });
}

function ceiling({ sign, tile, crop, overhang }: WallContext, y: number, paint: string, shadow: number) {
    for (let i = Math.floor((crop.x - sign.x) / (16 * pitch)); sign.x + i * 16 * pitch < crop.x + crop.width; i++) {
        const x = sign.x + i * 16 * pitch;
        const lip = sign.y + y * pitch;
        for (let top = lip; top > crop.y; top -= 8 * pitch) {
            tile(rectangle(x, top - 8 * pitch, 16 * pitch, 8 * pitch), paint, -.14, paintedWall);
        }
        overhang(rectangle(x, lip - .14 * pitch, 16 * pitch, .14 * pitch), '#3e3026', .06, { kind: 'soffit', reach: shadow * pitch });
    }
}

// At the west corner three conduits drop across the first T.
// The lower pair have separate collars to the right of the bend.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-08-23)_12.jpg
export function cranberryPipes(context: WallContext) {
    const { sign, tile } = context;
    const part = (x: number, y: number, w: number, h: number, color: string, z: number) =>
        tile(rectangle(sign.x + x * pitch, sign.y + y * pitch, w * pitch, h * pitch), color, z, 'plaster');
    ceiling(context, -1.39, '#35282a', .84);
    run(context, curve(.32, -3.33, 2.16, -3.33, 3.96, -1.09, 5.96, -1.09), .457, .045, shade);
    run(context, [[-1, -1.7], [4, -1.7]], .106, .06, shade);
    run(context, [[-1, -2.16], [4, -2.16]], .146, .11, shade);
    run(context, curve(.15, -3.18, 2.58, -3.18, 4.18, -.87, 6.25, -.87), .254, .23, ['#6f5c45', '#847052', '#3c302a']);
    run(context, curve(.84, -2.99, 2.76, -2.99, 4.28, -.46, 6.07, -.46), .116, .28, shade);
    for (const [j, y] of [-3.23, -3.75].entries()) {
        const low = y + 2.11;
        run(context, curve(.31, y, 2.16, y, 3.96, low, 5.96, low), .323, .54 + .12 * j, iron);
        for (const x of [5.89, 8.15]) {
            part(x - .051, low - .322, .784, .644, '#322317', .95);
            barrel(.332, 1.02, iron, (a, b, color, h) => part(x, low + a, .684, b - a, color, h));
            for (const u of [x + .036, x + .643]) part(u, low - .255, .019, .466, '#eddaaf', 1.36);
        }
    }
    // The enamel has worn away along the lower lips and at the
    // collared joints. Keep the pattern stable across wider exports.
    const roll = random(971);
    for (let i = 0; i < 106; i++) {
        const x = 4.4 + 5.93 * roll();
        const y = -.827 - .25 * Math.max(6 - x, 0) ** 2 + (roll() - .5) * .121 - (i % 4 ? 0 : .515);
        const w = .02 + .095 * roll();
        tile([[x, y], [x + w * .48, y - .053 * roll()], [x + w, y], [x + .014, y + .031]]
            .map(([u, v]) => [sign.x + u * pitch, sign.y + v * pitch]),
            i % 3 ? '#74533d' : '#faedcd', 1.37, 'plaster');
    }
    part(3.02, -2.19, .29, 1.32, '#14111a', .49);
    part(3.29, -2.17, .094, 1.15, '#453a36', .56);
    run(context, curve(.25, -4.92, 2.7, -4.92, 4.15, -2.88, 6.52, -2.88), .143, 1.12, small);
}

// Three clamped joints carry the rising red line across the
// landing and into the long level run over the painted directions.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2023-04-17)_05_-_Lower_Mezzanine.jpg
export function hotelPipes(context: WallContext) {
    const { tile, sign } = context;
    const at = (x: number, y: number): Point => [sign.x + x * pitch, sign.y + y * pitch];
    const box = (x: number, y: number, w: number, h: number, color: string, z: number) =>
        tile(rectangle(...at(x, y), w * pitch, h * pitch), color, z, 'plaster');
    ceiling(context, -1.57, '#594630', .54);
    for (let i = -1; sign.x + i * pitch < context.crop.x + context.crop.width; i++) {
        box(i, -1.54, 1, .519, '#a89271', .013);
        box(i, -1.54, .031, .519, '#5a4833', .042);
    }
    run(context, [[0, -.145], [9, -.145]], .137, .23, small);
    run(context, curve(4.97, -.56, 6.44, -.56, 6.46, -1.72, 7.72, -1.72), .123, .24, small);
    run(context, [[0, -2.06], [13, -2.06]], .145, .32, ['#211e1c', '#392c21', '#483926', '#30241d']);
    run(context, curve(2.91, -1.37, 5.93, -1.37, 6.62, -2.5, 9.66, -2.5), .149, .38, small);
    const roll = random(52);
    for (const x of [6.93, 8.94, 16.27, 18.13]) {
        box(x - .092, -2.69, .14, .681, '#271c15', .51);
        box(x - .057, -2.53, .064, .53, '#cbb993', .56);
        box(x - .121, -2.04, .21, .118, '#927a52', .58);
    }
    for (let i = 0; i < 88; i++) {
        const x = 6.7 + roll() * 15.8;
        box(x, -2.1 + roll() * .073, .074, .032, '#847561', .52);
    }
    box(1.78, -4.02, 1.75, 3.93, '#87765b', .64);
    box(1.91, -.61, 1.54, .58, '#cdb990', .72);
    for (const [x, y] of [[1.27, -2.01], [15.28, -4.28]]) {
        box(x - .14, -5.97, .31, y + 6.01, '#511313', .73);
        box(x + .014, -5.9, .171, y + 5.92, '#bc3821', .84);
    }
    // Two broken, reflected lines run along the lower half of
    // the enamel. Continue them around the bend between couplings.
    const bend = curve(3.56, -2.09, 5.68, -2.09, 5.97, -4.31, 8.3, -4.31);
    run(context, bend, .997, .93, red);
    const flare = tubeSection(bend, sign.x, sign.y, 'level');
    for (const [d, color] of [[.13, '#d75a48'], [.756, '#ff9163']] as const) {
        tile(flare(d, d + .028), color, 1.24, paintedWall);
        for (const [x, y, width] of [[-1.74, -2.09, 5.26], [8.63, -4.31, 12]]) {
            const edge = (offset: number) => Array.from({ length: 72 }, (_, i) =>
                at(x + width * i / 71, y + d + offset + (roll() - .5) * .074));
            tile([...edge(0), ...edge(.038).reverse()], color, 1.22, paintedWall);
        }
    }
    const bracket: Polygon = [[14.01, -3.27], [14.8, -3.67], [15.12, -4.01], [15.21, -4.48],
        [15.42, -4.46], [15.32, -3.97], [15.01, -3.61], [14.35, -3.27]];
    tile(bracket.map(([x, y]) => at(x, y)), '#701810', 1.38, 'plaster');
    box(15.12, -5.85, .36, 1.64, '#962417', 1.39);
    box(15.15, -5.78, .054, 1.53, '#c04832', 1.4);

    function collar(x: number, y: number, slope: number) {
        const co = Math.cos(slope), si = Math.sin(slope);
        const point = (u: number, v: number) => at(x + u * co - v * si, y + v * co + u * si);
        function plate(u: number, v: number, w: number, h: number, color: string, level: number) {
            tile([point(u, v), point(u + w, v), point(u + w, v + h), point(u, v + h)], color, level, 'plaster');
        }
        plate(-.454, -1.07, .908, 2.14, '#4d0d0b', 1.3);
        barrel(1.194, 1.38, red, (a, b, color, z) => plate(-.356, a, .712, b - a, color, z));
        for (const u of [-.36, .317]) plate(u, -.83, .068, 1.7, '#741813', 1.69);
        plate(-.268, -1.31, .536, 1.15, '#66170e', 1.72);
        plate(-.199, -1.12, .087, .614, '#be3922', 1.8);
        plate(-.03, -1.18, .22, .71, '#3e1111', 1.79);
        plate(.152, -1.034, .059, .61, '#b82e1f', 1.81);
        plate(-.21, .745, .398, .052, '#e46445', 1.77);
        plate(-.29, .138, .08, .068, '#ce5944', 1.77);
        for (const [v, radius, color] of [[-.17, .32, '#7b1d15'], [-.13, .248, '#50130e'], [-.082, .18, '#972819'], [-.027, .106, '#af3622']] as const) {
            tile(disc(...point(0, v), radius * pitch), color, 1.83, 'plaster');
        }
        tile(disc(...point(-.105, -.024), .047 * pitch), '#f37b4b', 1.91, 'plaster');
        for (let i = 0; i < 22; i++) {
            const u = (roll() - .5) * .68, v = .73 + .234 * roll();
            tile([point(u, v), point(u + .057, v - .027), point(u + .05, v + .029)], '#da694b', 1.91, 'plaster');
        }
    }
    collar(3.22, -2.09, 0);
    collar(5.91, -3.12, -.69);
    collar(8.41, -4.25, .32);
    // The hanger and electrical line pass in front of the pipe on the left.
    box(1.05, -4.04, .45, 3.04, '#611d15', 1.48);
    box(1.28, -3.89, .17, 2.73, '#9c3124', 1.53);
    box(3.19, -4.62, .31, 1.46, '#35251c', 1.65);
    box(3.24, -4.52, .19, 1.25, '#99815a', 1.7);
    tile(disc(...at(3.34, -4.27), .068 * pitch), '#3b2919', 1.73, 'plaster');
    run(context, curve(-1.23, -4.39, 1.71, -4.39, 1.59, -6.56, 4.72, -6.56), .196, 1.65, small);
}
