import { DataTexture, Group, LinearFilter, MathUtils } from 'three';
import { disc, ring, sample, sides, surface, trim, weld, type Finishes, type XYZ } from './parts.ts';

// The moving bucket and the opening in the fender meet on this inclined
// ellipse. The housing turns about a shaft below it, parallel to the slope.
const x = 0.474, y = 0.611, z = -1.806;
const radius = 0.157, reach = 0.214, slope = 0.318;
const angle = Math.atan(slope);
const length = reach / Math.cos(angle);
const depth = 0.036;

export const lampStations = Array.from({ length: 41 }, (_, i) => z - reach * Math.cos(i * Math.PI / 40));

export function lampEdges(station: number) {
    const span = radius * Math.sqrt(Math.max(0, 1 - ((station - z) / reach) ** 2));
    return [x - span, x + span];
}

export function seatHeight(across: number, station: number, skin: number) {
    const r = Math.hypot((Math.abs(across) - x) / radius, (station - z) / reach);
    const plane = y + slope * (station - z);
    return MathUtils.lerp(plane, skin, MathUtils.smoothstep(r, 1, 1.28));
}

// Express the vertical face of the sealed beam in the tilted shaft frame.
// The centre sits just above the rim. The lower half projects into the bowl.
function face(x: number, h: number, forward: number): XYZ {
    return [x, depth + h * Math.cos(angle) + forward * Math.sin(angle),
        h * Math.sin(angle) - forward * Math.cos(angle)];
}

// The prismatic glass spreads the bulb into vertical bands as well as
// a brighter horizontal strip across the middle of the reflector.
function beamPattern() {
    const size = 256;
    const texels = new Uint8Array(size * size * 4);
    for (let i = 0; i < size * size; i++) {
        const u = (i % size) * 2 / size - 1;
        const v = Math.floor(i / size) * 2 / size - 1;
        const d = Math.hypot(u, v);
        const prism = Math.sin(78 * u + Math.sin(13 * v) * 0.3);
        const centre = Math.exp(-5 * u ** 2 - 19 * (v + 0.04) ** 2);
        const stripe = Math.exp(-130 * (v + 0.05 * prism) ** 2);
        const shell = Math.exp(-100 * (d - 0.82) ** 2);
        const power = 0.054 + 0.18 * shell + 0.74 * centre + 0.31 * stripe;
        const glow = Math.min(255, 255 * power * (0.78 + 0.22 * prism));
        texels.set([glow, glow, glow, 255], i * 4);
    }
    const pattern = new DataTexture(texels, size, size);
    pattern.magFilter = pattern.minFilter = LinearFilter;
    pattern.needsUpdate = true;
    return pattern;
}

function reflector(bucket: Group, m: Finishes) {
    const lens = new Group();
    lens.position.set(...face(0, 0.023, -0.026));
    lens.rotation.x = angle;
    disc(lens, m.black, [0, 0, 0.01], 0.096, 0.025);
    ring(lens, m.black, [0, 0, -0.001], 0.093, 0.0037);
    ring(lens, m.polished, [0, 0, -0.003], 0.0875, 0.0047);
    // Vertical prisms in the rounded lens catch individual highlights.
    const rows: XYZ[][] = [];
    for (let i = 0; i <= 16; i++) {
        const v = 2 * i / 16 - 1;
        rows.push(sample(96, t => {
            const u = 2 * t - 1;
            const h = v * Math.sqrt(1 - u * u);
            const sag = 0.0135 * (1 - u * u - h * h);
            const flute = 0.00096 * Math.cos(48 * Math.PI * t);
            return [0.086 * u, 0.086 * h, -0.003 - sag - flute];
        }));
    }
    surface(lens, m.beam, rows);
    bucket.add(weld(lens));
}

function housing(m: Finishes) {
    const bucket = new Group();
    const loop = (r: number, h: number) => sample(64, t =>
        [r * (radius - 0.0035) * Math.cos(2 * Math.PI * t), h, r * (length - 0.004) * Math.sin(2 * Math.PI * t)]);
    // Blend from a circular bezel to an oval outer flange. The upper arc
    // forms the little brow and the lower arc scoops down into the nose.
    const bowl: XYZ[][] = [];
    for (let i = 0; i <= 16; i++) {
        const u = i / 16, v = 1 - u;
        bowl.push(sample(64, t => {
            const c = Math.cos(t * 2 * Math.PI), s = Math.sin(t * 2 * Math.PI);
            const a = face(0.096 * c, 0.023 + 0.096 * s, -0.026);
            const b = face(0.119 * c, 0.023 + 0.126 * s, -0.021 - 0.021 * s);
            const d: XYZ = [(radius - 0.009) * c, depth + 0.003, (length - 0.01) * s];
            const control: XYZ = [0.125 * c, depth + 0.004 + Math.max(s, 0) * 0.055, 0.159 * s];
            return a.map((p, j) => v ** 3 * p + 3 * u * v ** 2 * b[j]
                + 3 * u ** 2 * v * control[j] + u ** 3 * d[j]) as XYZ;
        }));
    }
    bowl.push(loop(1, depth));
    surface(bucket, m.paint, bowl);
    surface(bucket, m.recess, [loop(1, depth), loop(1, -depth)]);
    const cover = Array.from({ length: 13 }, (_, i) => {
        const r = 1 - i / 12;
        return loop(r, -depth - 0.016 * (1 - r * r));
    });
    surface(bucket, m.paint, cover);
    reflector(bucket, m);
    return weld(bucket);
}

export function headlights(g: Group, m: Finishes) {
    m.beam.emissiveMap = beamPattern();
    const buckets = sides.map(side => {
        const rim = sample(80, t => {
            const dz = reach * Math.sin(t * 2 * Math.PI);
            return [x * side + radius * Math.cos(t * 2 * Math.PI), y + slope * dz, z + dz];
        });
        trim(g, m.seam, 0.0034, rim.slice(1), true);
        surface(g, m.black, [rim, rim.map(([px, py, pz]) => [px, py - 0.19, pz]),
            rim.map(() => [side * x, y - 0.201, z])]);
        const shaft = new Group();
        shaft.position.set(side * x, y - depth * Math.cos(angle), z + depth * Math.sin(angle));
        shaft.rotation.x = -angle;
        const pivot = housing(m);
        pivot.name = side < 0 ? 'Left headlight' : 'Right headlight';
        shaft.add(pivot);
        g.add(shaft);
        return pivot;
    });
    // The two shafts are linked. Both buckets turn the same way and the
    // lamps only light once the housings have finished their half-turn.
    return (fraction: number) => {
        for (const bucket of buckets) bucket.rotation.z = Math.PI * (fraction - 1);
        m.beam.emissiveIntensity = fraction >= 1 ? 1.94 : 0;
    };
}
