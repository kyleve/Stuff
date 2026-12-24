import { CatmullRomCurve3, MathUtils, Vector3, type Group } from 'three';
import { axles, exhaust, front, rear } from './dimensions.ts';
import { lampEdges, lampStations, seatHeight } from './headlights.ts';
import { block, oval, sample, sides, surface, trim, type Finishes, type XYZ } from './parts.ts';

export const nose = -2.13;
export const tail = 1.885;
export const tailAngle = Math.atan(0.345);
export const lampHeight = 0.581;

// Longitudinal stations through the steel shell. The fender crests rise above
// the bonnet, fall at the waist and flare again over the rear wheels.
// z, half breadth, deck height, crest height, sill height
const stations = [
    [nose, 0.52, 0.475, 0.447, 0.34],
    [-2.085, 0.62, 0.504, 0.496, 0.269],
    [-1.97, 0.699, 0.552, 0.56, 0.222],
    [-1.82, 0.745, 0.603, 0.611, 0.196],
    [-1.58, 0.774, 0.653, 0.679, 0.182],
    [-1.34, 0.782, 0.696, 0.722, 0.177],
    [-1.15, 0.782, 0.719, 0.733, 0.177],
    [-0.9, 0.765, 0.745, 0.736, 0.18],
    [-0.67, 0.749, 0.765, 0.746, 0.185],
    [-0.46, 0.744, 0.79, 0.778, 0.188],
    [-0.15, 0.737, 0.799, 0.789, 0.19],
    [0.22, 0.74, 0.804, 0.798, 0.194],
    [0.61, 0.759, 0.824, 0.817, 0.198],
    [0.99, 0.805, 0.849, 0.85, 0.202],
    [1.24, 0.812, 0.86, 0.862, 0.206],
    [1.52, 0.786, 0.852, 0.846, 0.228],
    [1.61, 0.766, 0.838, 0.835, 0.279],
    [1.73, 0.736, 0.822, 0.818, 0.296],
    [1.83, 0.711, 0.81, 0.808, 0.301],
    [tail, 0.695, 0.787, 0.77, 0.318],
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
    const crown = centre + (crest - centre) * t ** 3 * (4 - 3 * t)
        - Math.max(0, Math.abs(u) - 0.735) ** 2 * 1.85;
    const edge = centre - 0.025 * u ** 2 - 0.094 * u ** 6;
    return MathUtils.lerp(crown, edge, MathUtils.smoothstep(z, 1.67, tail));
}

export const intake = { z: -1.907, x: 0.139, halfWidth: 0.108 };

function scoop(x: number, z: number) {
    const t = intake.z - z;
    if (t < 0 || t > 0.16) return 0;
    const distance = Math.abs(Math.abs(x) - intake.x);
    const shoulder = MathUtils.smoothstep(distance, intake.halfWidth - 0.01, intake.halfWidth + 0.029);
    return 0.037 * (1 - shoulder) * MathUtils.smoothstep(t, 0, 0.023) * (1 - MathUtils.smoothstep(t, 0.023, 0.16));
}

export function deck(x: number, z: number, lift = 0): XYZ {
    const u = x / profile(z, 1);
    return [x, seatHeight(x, z, bonnet(z, u)) - scoop(x, z) + lift, z];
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
    const tuck = Math.max(0, 0.455 - y) / 0.31;
    const waist = 0.011 * Math.exp(-(((y - 0.505) / 0.103) ** 2));
    const rollover = 0.082 + 0.086 * MathUtils.smoothstep(Math.abs(z), 1.59, 1.9);
    const under = Math.min(1.18, Math.max(0, 0.541 - y) / 0.225);
    const narrowing = MathUtils.lerp(rollover * tuck ** 2, 0.162 * under ** 2, MathUtils.smoothstep(z, 1.525, 1.645));
    const archFlare = (rolledLip + flare) * (1 - MathUtils.smoothstep(z, 1.572, 1.635));
    const x = width * (1 - 0.08 * wrap ** 2) - narrowing + waist + archFlare;
    return [side * (x + lift), y, z];
}

// Keep the inlet shoulders on matching columns while the width to the
// next headlamp varies. Sliding columns leave ripples in the reflected sky.
const inletSteps = [0, 0.009, 0.017, 0.026, 0.036, 0.047, 0.091, 0.161, 0.232, 0.239, 0.248, 0.259, 0.269, 0.281];
const flankSteps = 16;
const wingSteps = 7;
const seam = flankSteps + 1 + wingSteps;

function hullSection(z: number) {
    const width = profile(z, 1);
    const top = bonnet(z, 0.92);
    const low = bottom(z);
    const sidewall = (side: number) => sample(flankSteps, t => flank(side, top + (low - top) * t, z));
    const [inner, outer] = lampEdges(z);
    const crown = (x: number) => {
        // Open the passenger compartment between the sills.
        const limit = 0.613 - Math.max(z - 1.07, 0) * 0.36;
        const cut = MathUtils.clamp(Math.min((z + 0.441) * 7, (1.52 - z) * 6, (limit - Math.abs(x)) * 18), 0, 1);
        // Behind the seats the floor steps up over the rear wheel tubs.
        const recess = MathUtils.lerp(0.414, 0.066, MathUtils.smoothstep(z, 0.76, 0.95));
        return deck(x, z, -cut * recess);
    };
    const wing = (side: number) => sample(wingSteps, t => crown(side * (outer + (width * 0.92 - outer) * t))).slice(0, -1);
    const steps = inletSteps.length;
    const blend = MathUtils.smoothstep(z, intake.z, intake.z + 0.15);
    const centre = sample(2 * steps, t => {
        const u = 2 * t - 1;
        const fixed = inletSteps[Math.round(Math.abs(u) * steps)] ?? inner;
        return crown(MathUtils.lerp(Math.sign(u) * fixed, inner * u, blend));
    });
    const row = [...sidewall(-1).reverse(), ...wing(-1).reverse(), ...centre, ...wing(1), ...sidewall(1)];
    // The top of the Kamm tail overhangs the lights. Blend the rake into
    // the rear quarter behind the wheel, leaving the arch circular.
    const rake = MathUtils.smoothstep(z, 1.604, tail) * Math.tan(tailAngle);
    for (const point of row) {
        const rolled = 0.017 * (1 - MathUtils.smoothstep(point[1], 0.355, 0.436));
        point[2] += (point[1] - lampHeight) * rake + rolled * MathUtils.smoothstep(z, 1.73, tail);
    }
    return row;
}

function tubWall(axle: typeof front) {
    // The front tyre also needs room to swing inboard at full steering lock.
    return axle.track / 2 - axle.halfWidth - (axle === front ? 0.164 : 0.033);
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
    slices.push(...lampStations);
    for (let i = -1; i <= 10; i++) slices.push(intake.z - 0.004 * i);
    const rows = slices.sort((a, b) => a - b).map(hullSection);
    // Stop at the inner and outer lips of each lamp opening. Elsewhere
    // the two edges meet and the sheet metal continues uninterrupted.
    const { geometry } = surface(g, m.paint, rows, [seam, rows[0].length - seam]);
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
            const [x, , z] = row[j];
            if (j === seam - 1 || j === seam || j === row.length - seam - 1 || j === row.length - seam) {
                tangent(across, deck(x - 0.001, z), deck(x, z), deck(x + 0.001, z));
            } else {
                tangent(across, row[j - 1], row[j], row[j + 1]);
            }
            const n = along.cross(across).normalize();
            normals.setXYZ(i * row.length + j, n.x, n.y, n.z);
        }
    }
    // Roll the rear skin under the split bumpers. Keep an uninterrupted
    // painted panel for the lamps, without a trunk lid on this fastback.
    for (const [edge, end] of [[nose, -1], [tail, 1]]) {
        const periphery = hullSection(edge);
        if (end === 1) {
            // Continue under the rear panel between the two bumpers.
            // Closing straight to the middle would leave a triangular opening.
            const [x, base] = periphery[0];
            const lip = sample(108, t => {
                const u = 2 * t - 1;
                const clearance = exhaust.radius + 0.009;
                const distance = Math.abs(x * u) - exhaust.offset;
                const cutout = Math.sqrt(Math.max(0, clearance ** 2 - distance ** 2));
                const h = 0.302 + (base - 0.302) * u ** 8 + cutout;
                return [x * u, h, tail + (h - lampHeight) * Math.tan(tailAngle) + 0.017];
            });
            // Fill the cutouts up to a level row before converging on
            // the centre. A fan across a concave cutout folds over itself.
            const ledge: XYZ[] = lip.map(([px, h]) => {
                const height = Math.max(h, 0.354 - Math.abs(px / x) ** 4 * 0.036);
                return [px, height, tail + (height - lampHeight) * Math.tan(tailAngle) + 0.017];
            });
            surface(g, m.paint, [lip, ledge]);
            periphery.push(...ledge.slice(1));
            surface(g, m.paint, [lip, lip.map(([px, h]) => [px, h - 0.009, 1.712]),
                lip.map(([px, h]) => [px, h - 0.028, 1.61])]);
        }
        const sections: XYZ[][] = [];
        for (let i = 0; i <= 10; i++) {
            const r = i / 10;
            sections.push(periphery.map(([x, y, z]) => {
                const h = y * (1 - r) + (end === 1 ? lampHeight : 0.4) * r;
                const roll = MathUtils.smoothstep(y, 0.355, 0.436);
                const back = tail + (h - lampHeight) * Math.tan(tailAngle) + 0.017 * Math.min(1, r * 10 + 1 - roll);
                return [x * (1 - r), h, end === 1 ? back : z - 0.018 * Math.sin(r * Math.PI) - r * 0.017];
            }));
        }
        surface(g, m.paint, sections);
    }
    // Narrow the floor between the rear wheel tubs. The wider tyres sit
    // inboard on the shorter axle without moving the outside of the arch.
    block(g, m.black, [0, 0.229, -0.033], [1.19, 0.095, 1.58], 0.04);
    for (const axle of axles) {
        const width = 2 * tubWall(axle) - 0.027;
        block(g, m.black, [0, 0.262, axle.z], [width, 0.081, 0.939], 0.037);
    }
    block(g, m.black, [0, 0.306, rear.z], [rear.track, 0.086, 0.09], 0.041);
    oval(g, m.vinyl, [0, 0.284, rear.z], [0.139, 0.119, 0.136]);
    for (const side of sides) {
        for (const wheel of axles) {
            const { z: axle, radius, arch: { radius: archRadius } } = wheel;
            const tub = tubWall(wheel);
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
            // The visible lip overlaps the rear tread in profile. Turn
            // immediately inboard, then clear the tyre through 8 cm of
            // suspension travel before spanning the full wheel width.
            const lining: XYZ[] = arc.map(([, y, z]) => {
                const span = Math.sqrt(Math.max(0, 1 - ((z - axle) / archRadius) ** 2));
                const top = Math.max(y, radius + (radius + 0.08) * span);
                return flank(side, top, z, -0.016);
            });
            const lip = arc.map(([, y, z]) => flank(side, y, z, -0.006));
            const inner: XYZ[] = lining.map(([, y, z]) => [side * tub, y, z]);
            const wall: XYZ[] = inner.map(([x, , z]) => [x, 0.231, z]);
            surface(g, m.black, [lip, lining, inner, wall]);
            trim(g, m.paint, 0.0049, arc);
        }
        const line = (y: number, z: number) => flank(side, y, z, 0.002);
        const door = new CatmullRomCurve3([
            [0.765, -0.307], [0.711, -0.401], [0.658, -0.456], [0.578, -0.485],
            [0.41, -0.486], [0.284, -0.473], [0.246, -0.456], [0.244, -0.35],
            [0.25, 0.48], [0.252, 0.618], [0.256, 0.636], [0.298, 0.637],
            [0.46, 0.635], [0.66, 0.633], [0.755, 0.625], [0.794, 0.611],
        ].map(([y, z]) => new Vector3(0, y, z)));
        trim(g, m.seam, 0.0019, door.getPoints(76).map(p => line(p.y, p.z)));
        trim(g, m.seam, 0.0019, [line(0.794, 0.611), deck(side * 0.687, 0.61, 0.002), deck(side * 0.657, 0.61, 0.002)]);
        const handle = line(0.711, 0.507);
        oval(g, m.recess, handle, [0.01, 0.03, 0.066]);
        const bar = sample(16, t => flank(side, 0.714, 0.431 + 0.142 * t, 0.004 + 0.018 * Math.sin(Math.PI * t)));
        trim(g, m.chrome, 0.0078, bar);
        oval(g, m.polished, line(0.713, 0.578), [0.015, 0.016, 0.017]);
        oval(g, m.seam, flank(side, 0.713, 0.578, 0.017), [0.002, 0.006, 0.0015]);

        const mount = line(0.732, -0.095);
        block(g, m.black, mount, [0.043, 0.014, 0.137], 0.006);
        block(g, m.chrome, [mount[0] + side * 0.008, 0.743, -0.095], [0.046, 0.019, 0.134], 0.009);
        trim(g, m.chrome, 0.015, [mount, [side * 0.766, 0.761, -0.102], [side * 0.808, 0.813, -0.116]]);
        const mirror: XYZ = [side * 0.814, 0.843, -0.116];
        oval(g, m.chrome, mirror, [0.073, 0.051, 0.026]).rotation.y = -side * 0.33;
        for (const [offset, material] of [[0.018, m.black], [0.022, m.alloy]] as const) {
            block(g, material, [mirror[0] - side * 0.007, mirror[1], mirror[2] + offset],
                [0.127, 0.083, 0.009], 0.004).rotation.y = -side * 0.33;
        }
    }
    // Round the four corners of the bonnet seam as it runs between the lamps.
    const bonnetEdge = new CatmullRomCurve3([
        [-0.3, -1.578], [0, -1.581], [0.3, -1.578], [0.347, -1.555], [0.367, -1.494],
        [0.47, -0.776], [0.477, -0.69], [0.442, -0.644], [0.19, -0.679], [0, -0.684],
        [-0.19, -0.679], [-0.442, -0.644], [-0.477, -0.69], [-0.47, -0.776],
        [-0.367, -1.494], [-0.347, -1.555],
    ].map(([x, z]) => new Vector3(x, 0, z)), true);
    trim(g, m.seam, 0.0021, bonnetEdge.getPoints(108).slice(1).map(v => deck(v.x, v.z, 0.002)), true);
}
