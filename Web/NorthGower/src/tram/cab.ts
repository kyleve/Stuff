import type { Group, Material } from 'three';
import { block, disc, sample, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { nose, tram } from './dimensions.ts';
import type { Finishes } from './finish.ts';

const half = tram.width / 2;
const waist = 1.274;
const pillar = 1.079;

function face(x: number, y: number, proud = 0): XYZ {
    return [x, y, -nose(x, y) - proud];
}

function marking(g: Group, m: Material, x: number, y: number, w: number, h: number, proud: number) {
    const row = (v: number) => sample(20, u => face(x + (0.5 - u) * w, v, proud));
    surface(g, m, [row(y + h / 2), row(y - h / 2)]);
}

// A continuous black ribbon runs from the bumper, under the lights,
// around the corners and into the bottom edge of the window band.
function apron(g: Group, m: Finishes) {
    const rim = (atCentre: number, atSide: number, inset = 0) => sample(152, t => {
        const k = Math.abs(4 * t - 2);
        const a = Math.min(1, Math.max(0, (k - 0.37) / 1.06));
        const y = atCentre + (atSide - atCentre) * a * a * (3 - 2 * a);
        const x = Math.sign(0.5 - t) * Math.min(1, k) * (half - inset);
        const d = nose(x, y) - inset;
        return [x, y, -(d - Math.max(0, k - 1) * (d - tram.cab))];
    });
    const foot = rim(0.141, 0.135, 0.039);
    const blue = rim(0.311, tram.skirt);
    const white = rim(0.534, tram.sill);
    const black = rim(0.735, waist);
    surface(g, m.blue, [blue, rim(0.216, 0.235), foot]);
    surface(g, m.white, [white, blue]);
    surface(g, m.surround, [black, white]);
    surface(g, m.white, [rim(waist, waist), black]);
    for (const s of sides) {
        trim(g, m.iron, 0.005, [
            face(s * 0.523, 0.54, 0.008), face(s * 0.714, 0.368, 0.008),
            face(s * 0.765, 0.345, 0.008), face(s * 0.796, 0.194, 0.006),
        ]);
        block(g, m.amber, [s * 1.212, 1.02, -13.16], [0.028, 0.058, 0.132], 0.012);
    }
    block(g, m.black, [0, 0.628, -14.985], [1.012, 0.166, 0.109], 0.035);
    block(g, m.iron, [0, 0.105, -14.441], [1.79, 0.111, 0.595], 0.052);
    block(g, m.black, [0, 0.16, -13.545], [2.121, 0.083, 1.952]);
    block(g, m.black, [0, 0.951, -15.008], [0.087, 0.043, 0.022], 0.01);
    marking(g, m.operator, 0.177, 1.021, 0.218, 0.076, 0.008);
    marking(g, m.number, 0.177, 0.894, 0.195, 0.076, 0.008);
}

function lights(g: Group, m: Finishes, front: boolean) {
    const lens = front ? m.beam : m.red;
    for (const s of sides) {
        // Both arrows follow the curvature of the nose. Taper the two
        // ends of the LED strip towards the outside of each lamp.
        const strip = (material: Material, path: number[][], h: number) => {
            surface(g, material, path.map(([x, y, w]) => [face(s * x, y + w, h), face(s * x, y - w, h)]));
        };
        strip(m.surround, [
            [0.516, 0.864, 0.036], [0.528, 0.91, 0.106], [0.553, 0.945, 0.15],
            [0.613, 0.966, 0.169], [0.718, 1.014, 0.146], [0.82, 1.057, 0.112],
            [0.899, 1.089, 0.084], [1.053, 1.164, 0.012],
        ], 0.016);
        strip(m.white, [
            [0.572, 0.959, 0.034], [0.616, 0.981, 0.058], [0.71, 1.022, 0.063],
            [0.807, 1.067, 0.04], [0.91, 1.104, 0.01],
        ], 0.025);
        strip(lens, [[0.555, 0.853, 0.017], [0.646, 0.879, 0.021], [0.775, 0.938, 0.022], [0.899, 1.006, 0.005]], 0.035);
        strip(lens, [[0.541, 0.942, 0.078], [0.573, 1.041, 0.045], [0.645, 1.101, 0.023],
            [0.708, 1.124, 0.021], [0.814, 1.141, 0.016], [0.962, 1.149, 0.003]], 0.036);
        disc(g, m.metal, face(s * 1.083, 1.218, 0.015), 0.017, 0.014);
    }
    block(g, m.surround, [0, 3.377, -14.569], [0.393, 0.067, 0.132], 0.021);
    block(g, lens, [0, 3.377, -14.632], [0.347, 0.036, 0.026], 0.012);
}

function windshield(g: Group, m: Finishes) {
    const top = (x: number) => tram.screen - 0.059 * (x / half) ** 2 - 0.133 * (x / half) ** 10;
    const arc = (height: (x: number) => number, width = half, inset = 0) =>
        sample(48, u => {
            const x = (1 - 2 * u) * width;
            return face(x, height(x), -inset);
        });
    const band = arc(top);
    const seal = arc(() => waist + 0.04);
    surface(g, m.surround, [arc(() => waist), seal]);
    surface(g, m.glass, [arc(top, pillar), arc(() => waist + 0.04, pillar)]);
    surface(g, m.white, [band, arc(x => 3.463 - 0.168 * (x / half) ** 6, 1.186, 0.047),
        arc(x => 3.521 - 0.055 * (x / half) ** 4, 1.101, 0.173),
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
        surface(g, m.white, [line, edgeLine(1.186, 3.295, 0.047), edgeLine(1.101, 3.466, 0.173),
            edgeLine(0.953, tram.height, 0.356)]);
        const high = wall(2.579, 13.168);
        const low = wall(1.382, 13.168);
        const foot = wall(waist, 13.15);
        surface(g, m.surround, [line, sample(24, u =>
            wall(2.579, nose(x, 2.579) * (1 - u) + tram.cab * u))]);
        surface(g, m.surround, [[edge(1.382), low], [edge(waist), foot]]);
        surface(g, m.surround, [[low, high], [foot, wall(2.579, 13.15)],
            [wall(waist, tram.cab), wall(2.579, tram.cab)]]);
        surface(g, m.glass, [[edge(2.579), high], [edge(1.382), low]]);
        trim(g, m.surround, 0.021, [edge(waist), edge(2.59)]);
        block(g, m.black, [s * 1.187, 1.96, -13.286], [0.031, 1.239, 0.039]);
        block(g, m.white, [s * 1.19, 3.094, -12.959], [0.134, 0.245, 0.755], 0.057);
    }
    // Keep the sign inside the raked glass. Its own dark case prevents
    // the sky from shining through from the opposite end of the saloon.
    block(g, m.black, [0, 2.986, -14.206], [1.67, 0.684, 0.26]).rotation.x = 0.173;
    marking(g, m.sign, 0, 2.928, 1.313, 0.49, -0.023);
    for (const x of [0, 0.048]) trim(g, m.black, 0.013, [
        face(x, waist + 0.025, 0.047), face(x - 0.37, 1.62, 0.063), face(x - 0.723, 1.929, 0.038),
    ]);
    trim(g, m.black, 0.019, [face(-0.685, 1.476, 0.02), face(-0.714, 1.951, 0.022), face(-0.753, 2.467, 0.02)]);
}

export function cab(g: Group, m: Finishes, front: boolean) {
    apron(g, m);
    lights(g, m, front);
    windshield(g, m);
    block(g, m.iron, [0, 1.223, -14.2], [2.15, 0.131, 0.794], 0.05);
    surface(g, m.iron, [sample(44, u => face(2.23 * u - 1.115, waist, -0.007)),
        sample(44, u => [2.23 * u - 1.115, waist, -14.014])]);
    block(g, m.black, [0, 1.312, -14.044], [1.183, 0.167, 0.409], 0.054);
    for (const side of sides) {
        block(g, m.iron, [side * 0.713, 1.259, -14.051], [0.276, 0.087, 0.442], 0.032);
        for (let i = 0; i < 4; i++) {
            const key = block(g, i === 0 ? m.amber : m.seal, [side * 0.709, 1.312, -13.911 - i * 0.08], [0.118, 0.021, 0.045]);
            key.rotation.x = 0.12;
        }
    }
    block(g, m.seat, [0, 1.152, -13.11], [0.55, 0.164, 0.545], 0.06);
    block(g, m.seat, [0, 1.545, -12.894], [0.535, 0.845, 0.115], 0.057).rotation.x = 0.12;
    block(g, m.iron, [0, 1.565, -tram.cab], [2.33, 2.53, 0.078]);
    block(g, m.liner, [0, 2.701, -13.281], [2.283, 0.066, 1.41]);
}
