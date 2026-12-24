import { CatmullRomCurve3, MathUtils, Vector3, type Group } from 'three';
import { axles, front, rear } from './dimensions.ts';
import { block, oval, sample, sides, surface, trim, type Finishes, type XYZ } from './parts.ts';

export const nose = -2.13;
export const tail = 1.885;

// Longitudinal stations through the steel shell. The fender crests rise above
// the bonnet, fall at the waist and flare again over the rear wheels.
// z, half breadth, deck height, crest height, sill height
const stations = [
    [nose, 0.52, 0.475, 0.447, 0.34],
    [-2.085, 0.62, 0.518, 0.506, 0.269],
    [-1.97, 0.699, 0.566, 0.592, 0.218],
    [-1.82, 0.745, 0.607, 0.672, 0.191],
    [-1.58, 0.774, 0.67, 0.756, 0.173],
    [-1.34, 0.782, 0.708, 0.798, 0.168],
    [-1.15, 0.782, 0.733, 0.799, 0.168],
    [-0.9, 0.765, 0.768, 0.798, 0.17],
    [-0.57, 0.747, 0.813, 0.801, 0.169],
    [-0.15, 0.737, 0.821, 0.794, 0.167],
    [0.22, 0.74, 0.826, 0.802, 0.166],
    [0.66, 0.759, 0.845, 0.838, 0.18],
    [1, 0.805, 0.86, 0.867, 0.186],
    [1.24, 0.812, 0.852, 0.858, 0.192],
    [1.52, 0.786, 0.813, 0.822, 0.201],
    [1.73, 0.745, 0.787, 0.785, 0.218],
    [1.83, 0.702, 0.789, 0.77, 0.302],
    [tail, 0.67, 0.786, 0.754, 0.346],
];

function profile(z: number, column: number) {
    let i = 0;
    while (i < stations.length - 2 && stations[i + 1][0] < z) i++;
    const [a, b] = [stations[i], stations[i + 1]];
    const pre = stations[Math.max(0, i - 1)];
    const post = stations[Math.min(stations.length - 1, i + 2)];
    const span = b[0] - a[0];
    const t = MathUtils.clamp((z - a[0]) / span, 0, 1);
    const left = (b[column] - pre[column]) / (b[0] - pre[0]) * span;
    const right = (post[column] - a[column]) / (post[0] - a[0]) * span;
    return a[column] + (b[column] - a[column]) * t * t * (3 - 2 * t)
        + t * (1 - t) * ((1 - t) * left - t * right);
}

function bonnet(z: number, u: number) {
    const centre = profile(z, 2);
    const crest = profile(z, 3);
    const t = Math.min(1, Math.abs(u) / 0.735);
    const bump = Math.exp(-(((z + 0.92) / 0.23) ** 2 + ((u + 0.305) / 0.15) ** 2));
    return centre + (crest - centre) * t ** 3 * (4 - 3 * t)
        - Math.max(0, Math.abs(u) - 0.735) ** 2 * 1.85 + 0.049 * bump;
}

export function deck(x: number, z: number, lift = 0): XYZ {
    const u = x / profile(z, 1);
    return [x, bonnet(z, u) + lift, z];
}

function bottom(z: number) {
    const axle = z < 0 ? front : rear;
    const { radius, base, rise } = axle.arch;
    const d = Math.abs(z - axle.z);
    if (d >= radius + 0.006) return profile(z, 4);
    if (d > radius) return base + (profile(z, 4) - base) * (d - radius) / 0.006;
    return base + rise * Math.sqrt(1 - (d / radius) ** 2);
}

export function flank(side: number, y: number, z: number, lift = 0): XYZ {
    const width = profile(z, 1);
    const top = bonnet(z, 0.92);
    const axle = z < 0 ? front : rear;
    const { radius, base, rise } = axle.arch;
    const arch = Math.hypot(z - axle.z, Math.max(0, y - base) * radius / rise);
    const rolledLip = 0.015 * Math.exp(-(((arch - radius - 0.015) / 0.046) ** 2));
    const flare = (z < 0 ? 0.006 : 0.034) * Math.exp(-(((arch - radius) / 0.14) ** 2));
    const wrap = Math.max(0, y - (top - 0.15)) / 0.15;
    const tuck = Math.max(0, 0.468 - y) / 0.3;
    const x = width * (1 - 0.08 * wrap ** 2) - 0.091 * tuck ** 2 + rolledLip + flare;
    return [side * (x + lift), y, z];
}

function hullSection(z: number) {
    const width = profile(z, 1);
    const top = bonnet(z, 0.92);
    const low = bottom(z);
    const sidewall = (side: number) => sample(16, t => flank(side, top + (low - top) * t, z));
    const crown = sample(40, t => {
        const x = width * 1.84 * (t - 0.5);
        // Open the passenger compartment between the sills.
        const limit = 0.613 - Math.max(z - 1.07, 0) * 0.36;
        const cut = MathUtils.clamp(Math.min((z + 0.412) * 7, (1.52 - z) * 6, (limit - Math.abs(x)) * 18), 0, 1);
        return deck(x, z, -cut * 0.414);
    });
    return [...sidewall(-1).reverse(), ...crown.slice(1, -1), ...sidewall(1)];
}

export function shell(g: Group, m: Finishes) {
    const slices = Array.from({ length: 163 }, (_, i) => nose + (tail - nose) * i / 162);
    for (const { z: axle, arch: { radius: archRadius, band } } of axles) {
        for (const side of sides) {
            slices.push(axle + side * (archRadius + 0.006));
            for (let i = 0; i <= 16; i++) slices.push(axle + side * (archRadius + band) * (0.78 + 0.016 * i));
        }
        for (let i = 0; i <= 40; i++) slices.push(axle + archRadius * Math.cos(i * Math.PI / 40));
    }
    const rows = slices.sort((a, b) => a - b).map(hullSection);
    const { geometry } = surface(g, m.paint, rows);
    // The arch adds closely spaced sections between the regular stations.
    // Give each direction equal weight so a tight pair of slices cannot
    // leave vertical streaks in the reflected sky.
    const normals = geometry.getAttribute('normal');
    const a = new Vector3(), b = new Vector3(), along = new Vector3(), across = new Vector3();
    const tangent = (out: Vector3, before: XYZ, centre: XYZ, after: XYZ) => {
        const p = out.set(...centre);
        a.set(...before).sub(p).normalize();
        b.set(...after).sub(p).normalize();
        return out.subVectors(b, a);
    };
    for (let i = 1; i < rows.length - 1; i++) {
        const row = rows[i];
        for (let j = 1; j < row.length - 1; j++) {
            tangent(along, rows[i - 1][j], row[j], rows[i + 1][j]);
            tangent(across, row[j - 1], row[j], row[j + 1]);
            const n = along.cross(across).normalize();
            normals.setXYZ(i * row.length + j, n.x, n.y, n.z);
        }
    }
    // Roll the rear skin under the split bumpers. Keep an uninterrupted
    // painted panel for the lamps, without a trunk lid on this fastback.
    for (const [edge, end] of [[nose, -1], [tail, 1]]) {
        const periphery = hullSection(edge);
        const sections: XYZ[][] = [];
        for (let i = 0; i <= 10; i++) {
            const r = i / 10;
            sections.push(periphery.map(([x, y, z]) => [
                x * (1 - r), y * (1 - r) + (end === 1 ? 0.523 : 0.4) * r,
                z + end * (0.018 * Math.sin(r * Math.PI) + r * 0.017),
            ]));
        }
        surface(g, m.paint, sections);
    }
    block(g, m.black, [0, 0.192, -0.06], [1.19, 0.095, 3.45], 0.04);
    for (const side of sides) {
        for (const { z: axle, arch: { radius: archRadius } } of axles) {
            const arc = sample(45, t => {
                const z = axle - archRadius * Math.cos(t * Math.PI);
                return flank(side, bottom(z), z, 0.002);
            });
            for (const end of sides) {
                const z = axle + end * (archRadius + 0.006);
                const point = flank(side, profile(z, 4), z);
                if (end === -1) arc.unshift(point);
                else arc.push(point);
            }
            const inner: XYZ[] = arc.map(([, y, z]) => [side * 0.48, y - 0.008, z]);
            surface(g, m.black, [arc, inner]);
            trim(g, m.paint, 0.009, arc);
            block(g, m.black, [side * 0.49, 0.406, axle], [0.06, 0.47, 2 * archRadius], 0.03);
        }
        const line = (y: number, z: number) => flank(side, y, z, 0.002);
        const door = new CatmullRomCurve3([
            [0.76, -0.18], [0.679, -0.31], [0.574, -0.392], [0.28, -0.413],
            [0.223, -0.38], [0.217, 0.42], [0.221, 0.646], [0.267, 0.683],
            [0.52, 0.699], [0.772, 0.707],
        ].map(([y, z]) => new Vector3(0, y, z)));
        trim(g, m.seam, 0.0028, door.getPoints(52).map(p => line(p.y, p.z)));
        trim(g, m.seam, 0.0028, [line(0.772, 0.707), deck(side * 0.686, 0.707, 0.002), deck(side * 0.644, 0.707, 0.002)]);
        const handle = line(0.68, 0.54);
        oval(g, m.seam, handle, [0.006, 0.021, 0.074]);
        oval(g, m.chrome, [handle[0] + side * 0.012, 0.687, 0.54], [0.018, 0.012, 0.083]);
        oval(g, m.chrome, line(0.626, 0.585), [0.007, 0.014, 0.014]);
        const mount = line(0.739, -0.145);
        trim(g, m.chrome, 0.013, [mount, [side * 0.794, 0.774, -0.13], [side * 0.837, 0.815, -0.119]]);
        oval(g, m.chrome, [side * 0.84, 0.833, -0.122], [0.072, 0.051, 0.04]);
        oval(g, m.black, [side * 0.84, 0.833, -0.094], [0.068, 0.046, 0.012]);
        oval(g, m.alloy, [side * 0.84, 0.835, -0.089], [0.063, 0.042, 0.01]);
        trim(g, m.seam, 0.0025, sample(32, t => deck(side * (0.356 + t * 0.141), -1.578 + 0.954 * t, 0.002)));
    }
    for (const z of [-1.578, -0.624]) {
        const width = z === -1.578 ? 0.356 : 0.497;
        trim(g, m.seam, 0.0025, sample(35, t => deck(width * (2 * t - 1), z, 0.002)));
    }
}
