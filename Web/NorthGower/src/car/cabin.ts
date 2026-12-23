import type { Group, Material } from 'three';
import { deck } from './body.ts';
import { block, oval, ring, sample, sides, surface, trim, type Finishes, type XYZ } from './parts.ts';

// Each patch shares its boundary curves with its neighbours. This keeps the
// chrome and rubber seals on the glass even at the corners of the rear screen.
type Patch = (u: number, v: number) => XYZ;

function panel(g: Group, m: Material, at: Patch, u0 = 0, u1 = 1, v0 = 0, v1 = 1) {
    const rows = Array.from({ length: 13 }, (_, i) =>
        sample(24, t => at(u0 + t * (u1 - u0), v0 + i / 12 * (v1 - v0))));
    surface(g, m, rows);
}

function framed(g: Group, m: Finishes, at: Patch, left: number, right: number, low: number, high: number) {
    panel(g, m.paint, at, 0, 1, 0, low);
    panel(g, m.paint, at, 0, 1, high, 1);
    panel(g, m.paint, at, 0, left, low, high);
    panel(g, m.paint, at, right, 1, low, high);
    panel(g, m.glass, at, left, right, low, high);
    const edges = [
        sample(24, t => at(left + (right - left) * t, low)),
        sample(12, t => at(right, low + (high - low) * t)),
        sample(24, t => at(right - (right - left) * t, high)),
        sample(12, t => at(left, high - (high - low) * t)),
    ];
    const seal = edges.flatMap(edge => edge.slice(1));
    trim(g, m.black, 0.013, seal, true);
    const rim: XYZ[] = seal.map(([x, y, z]) => [x * 1.013, y + 0.009, z + (z - 0.59) * 0.007]);
    trim(g, m.chrome, 0.0048, rim, true);
}

const front: Patch = (u, v) => {
    const s = u * 2 - 1;
    const x = s * (0.653 - 0.105 * v);
    const base = -0.527 + 0.268 * s ** 2;
    const z = base * (1 - v) + (0.058 + 0.087 * s ** 2) * v - 0.04 * v * (1 - v);
    const y = deck(s * 0.653, base)[1] * (1 - v) + (1.195 - 0.044 * s ** 4) * v + 0.044 * v * (1 - v);
    return [x, y, z];
};

const rear: Patch = (u, v) => {
    const s = u * 2 - 1;
    const base = 1.756 - 0.183 * s ** 2;
    const z = base * (1 - v) + (0.82 - 0.082 * s ** 2) * v;
    const y = deck(s * 0.574, base)[1] * (1 - v) + (1.189 - 0.042 * s ** 4) * v + 0.038 * v * (1 - v);
    return [s * (0.574 - 0.033 * v), y, z];
};

function roof(u: number, v: number): XYZ {
    const a = front(u, 1), b = rear(u, 1);
    return [
        a[0] + (b[0] - a[0]) * v,
        a[1] + (b[1] - a[1]) * v + 0.132 * v * (1 - v),
        a[2] + (b[2] - a[2]) * v,
    ];
}

export function cabin(g: Group, m: Finishes) {
    panel(g, m.paint, roof);
    framed(g, m, front, 0.026, 0.974, 0.045, 0.942);
    framed(g, m, rear, 0.054, 0.946, 0.204, 0.916);
    for (const side of sides) {
        const edge = side > 0 ? 1 : 0;
        const quarter: Patch = (u, v) => {
            const a = front(edge, v);
            const b = roof(edge, u);
            const z = a[2] * (1 - u) + u * (1.27 * (1 - v) + b[2] * v) + 0.15 * u * v * (1 - v);
            const x = a[0] + (b[0] - front(edge, 1)[0]) * v + side * 0.028 * u * (1 - v);
            const y = a[1] * (1 - u) + (0.842 * (1 - v) + 1.147 * v) * u
                + 0.132 * u * (1 - u) * v;
            return [x, y, z];
        };
        const pillar: Patch = (u, v) => {
            const a = quarter(1, v), b = rear(edge, v);
            return [
                a[0] + (b[0] - a[0]) * u + side * 0.08 * u * (1 - u) * (1 - v),
                a[1] + (b[1] - a[1]) * u + 0.024 * u * (1 - u) * (1 - v),
                a[2] + (b[2] - a[2]) * u,
            ];
        };
        panel(g, m.paint, pillar);
        // Continue the rear buttresses down into the fenders.
        for (const patch of [quarter, pillar]) {
            panel(g, m.paint, (u, v) => {
                const [x, y, z] = patch(u, 0);
                return [x - side * v * 0.025, y - v * 0.07, z];
            });
        }
        framed(g, m, quarter, 0.035, 0.903, 0.088, 0.9);
        const post = sample(14, t => {
            const v = 0.09 + 0.81 * t;
            const start = quarter(0, v), end = quarter(1, v);
            return quarter((0.676 - start[2]) / (end[2] - start[2]), v);
        });
        trim(g, m.black, 0.017, post);
        trim(g, m.chrome, 0.01, post.map(([x, y, z]) => [x + side * 0.012, y, z]));
        trim(g, m.chrome, 0.005, sample(24, t => quarter(t, 0.984)));
        const x = 0.326 * side;
        block(g, m.vinyl, [x, 0.498, 0.27], [0.47, 0.13, 0.48], 0.06);
        block(g, m.vinyl, [x, 0.737, 0.501], [0.474, 0.49, 0.105], 0.05).rotation.x = 0.18;
        block(g, m.vinyl, [x, 1.001, 0.556], [0.284, 0.144, 0.109], 0.049).rotation.x = 0.2;
        for (let i = -3; i <= 3; i++) {
            oval(g, m.black, [x + i * 0.048, 0.767, 0.455], [0.024, 0.191, 0.014]).rotation.x = 0.18;
        }
        const wiper = sample(14, t => {
            const [wx, wy, wz] = front(0.23 + side * 0.208 + t * 0.41, 0.072 + 0.05 * t);
            return [wx, wy + 0.006, wz - 0.009];
        });
        trim(g, m.black, 0.006, wiper);
        trim(g, m.chrome, 0.0035, [wiper[7], [x, 0.82, -0.504]]);
    }
    block(g, m.black, [0, 0.749, -0.246], [1.22, 0.157, 0.4], 0.053);
    block(g, m.vinyl, [0, 0.745, 1.048], [1.18, 0.13, 0.851], 0.055);
    for (const side of sides) {
        block(g, m.black, [side * 0.597, 0.625, 0.41], [0.073, 0.343, 1.127], 0.031);
    }
    ring(g, m.vinyl, [-0.335, 0.767, 0.046], 0.172, 0.014).rotation.x = 0.38;
    oval(g, m.alloy, [-0.335, 0.767, 0.046], [0.056, 0.052, 0.033]);
    block(g, m.black, [0, 1.09, -0.031], [0.213, 0.062, 0.035], 0.013);
}
