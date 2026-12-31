import type { Group, Material } from 'three';
import { block, disc, sample, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { desk } from './desk.ts';
import { nose, tram } from './dimensions.ts';
import type { Finishes } from './finish.ts';

const half = tram.width / 2;
const { waist } = tram;
const pillar = 1.079;

function face(x: number, y: number, proud = 0): XYZ {
    return [x, y, -nose(x, y) - proud];
}

function marking(g: Group, m: Material, x: number, y: number, w: number, h: number, proud: number) {
    const row = (v: number) => sample(20, u => face(x + (0.5 - u) * w, v, proud));
    surface(g, m, [row(y + h / 2), row(y - h / 2)]);
}

// The lower bands wrap around the corners, then meet the straight
// sides at the cab partition. The white panel ends inside the pillars.
function apron(g: Group, m: Finishes) {
    const rise = (a: number, b: number, v: number) => {
        const t = Math.min(1, Math.max(0, (v - a) / (b - a)));
        return t * t * (3 - 2 * t);
    };
    const rim = (height: (k: number) => number, inset = 0) => sample(192, t => {
        const k = Math.abs(4 * t - 2);
        const y = height(k);
        const x = Math.sign(0.5 - t) * Math.min(1, k) * (half - inset);
        const d = nose(x, y) - inset;
        return [x, y, -(d - Math.max(0, k - 1) * (d - tram.cab))];
    });
    const foot = rim(k => 0.17 - 0.035 * rise(0.36, 1, k), 0.036);
    const blue = rim(k => 0.342 + 0.242 * rise(0.5, 0.96, k) + (tram.skirt - 0.584) * rise(1, 1.48, k));
    const white = rim(k => 0.554 + 0.457 * rise(0.34, 0.83, k) + (tram.sill - 1.011) * rise(1, 1.48, k));
    const top = rim(() => waist);
    surface(g, m.blue, [blue, rim(() => 0.241), foot]);
    surface(g, m.white, [white, blue]);
    surface(g, m.surround, [top, white]);

    // The forward panel stands just proud of the black surround. A
    // quarter ellipse at each end of the bumper forms its lower edge.
    const insert = (atTop: boolean) => sample(80, u => {
        const a = (1 - 2 * u) * Math.PI / 2;
        const x = 0.819 * Math.sin(a);
        const t = Math.max(0, (Math.abs(x) - 0.37) / 0.449);
        const y = atTop ? waist : waist - (waist - 0.753) * Math.sqrt(Math.max(0, 1 - t * t));
        return face(x, y, 0.009);
    });
    surface(g, m.white, [insert(true), insert(false)]);
    for (const s of sides) {
        trim(g, m.iron, 0.004, [
            face(s * 0.481, 0.778, 0.012), face(s * 0.625, 0.64, 0.005),
            face(s * 0.749, 0.479, 0.006), face(s * 0.79, 0.327, 0.006),
            face(s * 0.774, 0.181, -0.016),
        ]);
        disc(g, m.metal, face(s * 0.629, 0.571, 0.011), 0.016, 0.012);
        block(g, m.amber, [s * 1.212, 1.02, -13.16], [0.028, 0.058, 0.132], 0.012);
    }
    block(g, m.black, [0, 0.649, -14.984], [0.806, 0.191, 0.109], 0.027);
    block(g, m.iron, [0, 0.65, -15.022], [0.774, 0.158, 0.059], 0.023);
    block(g, m.iron, [0, 0.118, -14.421], [1.647, 0.161, 0.776], 0.056);
    block(g, m.black, [0, 0.16, -13.615], [2.121, 0.083, 1.816]);
    block(g, m.black, face(0, 0.91, 0.02), [0.098, 0.053, 0.022], 0.02);
    marking(g, m.operator, 0.235, 0.968, 0.193, 0.063, 0.017);
    marking(g, m.number, 0.235, 0.866, 0.177, 0.059, 0.017);
}

function lights(g: Group, m: Finishes, front: boolean) {
    const lens = front ? m.beam : m.red;
    for (const s of sides) {
        // The open ends of the arrow are dark. Individual emitters pick
        // out the return around the inboard edge of the housing.
        const path = [
            [0.743, 1.089], [0.575, 1.07], [0.468, 1.003], [0.437, 0.96],
            [0.436, 0.865], [0.483, 0.876], [tram.lamp.x, tram.lamp.y], [0.666, 0.978],
        ];
        const outline = (x: number, y: number, width: number, angle: number, z: number) => {
            const dx = width * Math.sin(angle), dy = width * Math.cos(angle);
            return [face(s * (x - dx), y + dy, z), face(s * (x + dx), y - dy, z)];
        };
        const strip = (radius: number, z: number) => path.map(([x, y], i) => {
            const a = path[Math.max(i - 1, 0)], b = path[Math.min(i + 1, path.length - 1)];
            const taper = i === 0 || i === path.length - 1 ? 0.43 : 1;
            return outline(x, y, radius * taper, Math.atan2(b[1] - a[1], b[0] - a[0]), z);
        });
        surface(g, m.surround, strip(0.024, 0.022));
        surface(g, m.metal, strip(0.016, 0.026));
        for (let i = 1; i < path.length; i++) {
            const [x, y] = path[i - 1], [u, v] = path[i];
            const length = Math.hypot(u - x, v - y);
            const count = Math.max(1, Math.round(length / 0.03));
            const angle = Math.atan2(v - y, u - x);
            for (let j = 0; j < count; j++) {
                const t = j / count;
                if ((i === 1 && t < 0.22) || (i === path.length - 1 && t > 0.7)) continue;
                surface(g, lens, [0.08, 0.92].map(at => {
                    const k = (j + at) / count;
                    return outline(x + (u - x) * k, y + (v - y) * k, 0.011, angle, 0.035);
                }));
            }
        }
        disc(g, m.metal, face(s * 0.794, 1.124, 0.018), 0.012, 0.009);
    }
    const markerY = tram.height - 0.112;
    const brow = nose(0, markerY);
    block(g, m.surround, [0, markerY, -brow + 0.047], [0.348, 0.064, 0.104], 0.019).rotation.x = 0.46;
    block(g, lens, [0, markerY, -brow - 0.008], [0.29, 0.027, 0.022], 0.011).rotation.x = 0.46;
}

function windshield(g: Group, m: Finishes) {
    const top = (x: number) => tram.screen - 0.059 * (x / half) ** 2 - 0.133 * (x / half) ** 10;
    const arc = (height: (x: number) => number, width = half, inset = 0) =>
        sample(48, u => {
            const x = (1 - 2 * u) * width;
            return face(x, height(x), -inset);
        });
    const band = arc(top);
    // The opaque frit masks the roof and edge of the driver's shade.
    surface(g, m.surround, [
        arc(top, pillar, 0.007), arc(x => top(x) - 0.061 - 0.067 * (x / half) ** 6, pillar, 0.008),
    ]);
    const seal = arc(() => waist + 0.04);
    surface(g, m.surround, [arc(() => waist), seal]);
    surface(g, m.glass, [arc(top, pillar), arc(() => waist + 0.04, pillar)]);
    surface(g, m.white, [band, arc(x => tram.height - 0.046 - 0.158 * (x / 1.186) ** 6, 1.186, 0.047),
        arc(x => tram.height - 0.053 * (x / 1.101) ** 4, 1.101, 0.173),
        arc(() => tram.height, 0.953, 0.356),
        sample(48, u => [(1 - u * 2) * 0.953, tram.height, -tram.cab])]);
    for (const s of sides) {
        const x = s * half;
        const edge = (y: number) => face(x, y);
        const wall = (y: number, depth: number): XYZ => [x, y, -depth];
        const rim = (u: number) => pillar + u * (half - pillar);
        surface(g, m.surround, [
            sample(8, u => face(s * rim(u), top(rim(u)))),
            sample(8, u => face(s * rim(u), waist + 0.04)),
        ]);
        const line = sample(24, u => wall(top(x) + (tram.lintel - top(x)) * u * u * (3 - 2 * u),
            nose(x, top(x)) * (1 - u) + tram.cab * u));
        const edgeLine = (width: number, y: number, inset: number) => sample(24, u =>
            [width * s, y, -(nose(width, y) - inset) * (1 - u) - tram.cab * u]);
        surface(g, m.white, [line, edgeLine(1.186, 3.201, 0.047), edgeLine(1.101, 3.352, 0.173),
            edgeLine(0.953, tram.height, 0.356)]);
        const high = wall(2.579, 13.168);
        const low = wall(1.247, 13.168);
        const foot = wall(waist, 13.15);
        surface(g, m.surround, [line, sample(24, u =>
            wall(2.579, nose(x, 2.579) * (1 - u) + tram.cab * u))]);
        surface(g, m.surround, [[edge(1.247), low], [edge(waist), foot]]);
        surface(g, m.surround, [[low, high], [foot, wall(2.579, 13.15)],
            [wall(waist, tram.cab), wall(2.579, tram.cab)]]);
        surface(g, m.glass, [[edge(2.579), high], [edge(1.247), low]]);
        trim(g, m.surround, 0.021, [edge(waist), edge(2.59)]);
        block(g, m.black, [s * 1.187, 1.913, -13.286], [0.031, 1.335, 0.039]);
        block(g, m.white, [s * 1.19, 3.041, -13.09], [0.134, 0.245, 0.755], 0.057);
    }
    // Keep the sign inside the raked glass. Its own dark case prevents
    // the sky from shining through from the opposite end of the saloon.
    block(g, m.black, [0, 2.875, -nose(0.855, 2.875) + 0.215], [1.716, 0.579, 0.235])
        .rotation.x = Math.atan(tram.rake);
    marking(g, m.sign, 0, 2.836, 1.313, 0.49, -0.023);
    block(g, m.iron, [0, 2.566, -14.124], [1.513, 0.276, 0.039]);
    block(g, m.seal, [0, 2.428, -14.124], [1.521, 0.023, 0.047]);
    for (const x of [0, 0.046]) trim(g, m.black, 0.012, [
        face(x, waist - 0.016, 0.047), face(x - 0.278, 1.508, 0.062), face(x - 0.567, 1.841, 0.05),
    ]);
    block(g, m.black, face(-0.545, 1.841, 0.046), [0.097, 0.049, 0.053], 0.013);
    disc(g, m.iron, face(-0.545, 1.841, 0.075), 0.015, 0.012);
    trim(g, m.black, 0.015, [face(-0.566, 1.304, 0.02), face(-0.568, 1.841, 0.022), face(-0.57, 2.291, 0.02)]);
    trim(g, m.seal, 0.009, [face(-0.566, 1.423, 0.023), face(-0.542, 1.841, 0.056), face(-0.569, 2.174, 0.023)]);
}

export function cab(g: Group, m: Finishes, front: boolean) {
    apron(g, m);
    lights(g, m, front);
    windshield(g, m);
    block(g, m.iron, [0, waist - 0.053, -14.14], [2.056, 0.128, 0.744], 0.05);
    surface(g, m.iron, [sample(44, u => face(2.23 * u - 1.115, waist, -0.007)),
        sample(44, u => [2.23 * u - 1.115, waist, -14.014])]);
    desk(g, m);
    block(g, m.seat, [0, 1.152, -13.11], [0.55, 0.164, 0.545], 0.06);
    block(g, m.black, [0, 1.545, -12.965], [0.535, 0.845, 0.115], 0.057).rotation.x = 0.12;
    block(g, m.seal, [0, 1.565, -tram.cab], [2.33, 2.53, 0.078]);
    block(g, m.iron, [0.37, 1.94, -tram.cab - 0.042], [0.59, 0.774, 0.013]);
    block(g, m.black, [0.37, 1.94, -tram.cab - 0.052], [0.551, 0.735, 0.017]);
    block(g, m.seal, [0, 2.701, -13.216], [2.226, 0.066, 1.025]);
}
