import type { Group, Material } from 'three';
import { deck } from './body.ts';
import { oval, sample, sides, surface, trim, type Finishes, type XYZ } from './parts.ts';

// Each patch shares its boundary curves with its neighbours. This keeps the
// chrome and rubber seals on the glass even at the corners of the rear screen.
type Patch = (u: number, v: number) => XYZ;

function panel(g: Group, m: Material, at: Patch, u0 = 0, u1 = 1, v0 = 0, v1 = 1) {
    const rows = Array.from({ length: 13 }, (_, i) =>
        sample(24, t => at(u0 + t * (u1 - u0), v0 + i / 12 * (v1 - v0))));
    surface(g, m, rows);
}

// Use the same sampled outline for the surrounding sheet metal, optional
// glass and seal. Extra rows near the ends keep small corner radii smooth.
function opening(g: Group, m: Finishes, at: Patch, low: number, high: number,
    limits: (t: number, v: number) => [number, number], glazed = true) {
    panel(g, m.paint, at, 0, 1, 0, low);
    panel(g, m.paint, at, 0, 1, high, 1);
    const left: XYZ[] = [], right: XYZ[] = [], sill: XYZ[] = [], rail: XYZ[] = [];
    const before: XYZ[][] = [], after: XYZ[][] = [], pane: XYZ[][] = [];
    for (let i = 0; i <= 32; i++) {
        const t = (1 - Math.cos(i * Math.PI / 32)) / 2;
        const v = low + t * (high - low);
        const [a, b] = limits(t, v);
        const strip = sample(28, u => at(a + (b - a) * u, v));
        before.push(sample(4, u => at(u * a, v)));
        after.push(sample(4, u => at(b + u * (1 - b), v)));
        if (glazed) pane.push(strip);
        left.push(at(a, v));
        if (a === b) continue;
        right.push(at(b, v));
        if (i === 0) sill.push(...strip.slice(1, -1).reverse());
        else if (i === 32) rail.push(...strip.slice(1, -1));
    }
    surface(g, m.paint, before);
    surface(g, m.paint, after);
    if (glazed) surface(g, m.glass, pane);
    return [...left, ...rail, ...right.reverse(), ...sill];
}

function screen(g: Group, m: Finishes, at: Patch, margin: number, low: number, high: number) {
    const seal = opening(g, m, at, low, high, t => {
        const h = Math.max(0, 1 - Math.min(t, 1 - t) / 0.1);
        const inset = margin + 0.049 * (1 - Math.sqrt(1 - h * h));
        return [inset, 1 - inset];
    });
    trim(g, m.black, 0.007, seal, true);
    const rim: XYZ[] = seal.map(([x, y, z]) => [x * 1.007, y + 0.0055, z + (z - 0.59) * 0.0035]);
    trim(g, m.polished, 0.0036, rim, true);
}

const front: Patch = (u, v) => {
    const s = u * 2 - 1;
    const x = s * (0.653 - 0.105 * v);
    const base = -0.654 + 0.317 * s ** 2;
    const z = base * (1 - v) + (-0.119 + 0.175 * s ** 2) * v - 0.024 * v * (1 - v);
    const y = deck(s * 0.653, base)[1] * (1 - v) + (1.182 - 0.033 * s ** 4) * v + 0.036 * v * (1 - v);
    return [x, y, z];
};

const rear: Patch = (u, v) => {
    const s = u * 2 - 1;
    const base = 1.823 - 0.161 * s ** 2;
    const z = base * (1 - v) + (0.882 - 0.129 * s ** 2) * v;
    const y = deck(s * 0.574, base)[1] * (1 - v) + (1.182 - 0.042 * s ** 4) * v + 0.048 * v * (1 - v);
    return [s * (0.574 - 0.033 * v), y, z];
};

function roof(u: number, v: number): XYZ {
    const a = front(u, 1), b = rear(u, 1);
    return [
        a[0] + (b[0] - a[0]) * v,
        a[1] + (b[1] - a[1]) * v + (0.214 - 0.092 * v) * v * (1 - v),
        a[2] + (b[2] - a[2]) * v,
    ];
}

// Both openings follow the same belt line and roof rail. Locate the door
// jamb in metres along the car to keep it straight as the roof narrows.
function sideWindows(g: Group, m: Finishes, side: number, at: Patch) {
    for (const aft of [false, true]) {
        const low = aft ? 0.082 : 0.085, high = aft ? 0.825 : 0.866;
        const panelAt: Patch = (u, v) => {
            const start = at(0, v)[2], end = at(1, v)[2];
            const post = (0.61 + 0.018 * v - start) / (end - start);
            return at(aft ? post + (1 - post) * u : post * u, v);
        };
        const seal = opening(g, m, panelAt, low, high, (t, v) => {
            const width = panelAt(1, v)[2] - panelAt(0, v)[2];
            if (!aft) return [(0.036 + 0.096 * t ** 16) / width, 1 - 0.022 / width];
            const a = 0.021 / width;
            // The aft glass swells towards a rounded point below halfway up.
            const arc = Math.sqrt(1 - ((t - 0.34) / (t < 0.34 ? 0.34 : 0.66)) ** 2);
            return [a, a + (0.925 - a) * arc];
        }, aft);
        trim(g, m.black, 0.009, seal, true);
        trim(g, m.polished, 0.0054, seal.map(([x, y, z]) => [x + side * 0.009, y + 0.001, z]), true);
        if (aft) oval(g, m.chrome, panelAt(0.885, 0.34), [0.009, 0.009, 0.009]);
    }
}

export function cabin(g: Group, m: Finishes) {
    panel(g, m.paint, roof);
    screen(g, m, front, 0.029, 0.033, 0.931);
    screen(g, m, rear, 0.113, 0.219, 0.809);
    for (let i = 0; i < 4; i++) {
        const edge = (v: number) => sample(8, t => {
            const [x, y, z] = rear(0.5 + (i - 1.5) * 0.122 + 0.104 * (t - 0.5), v);
            return [x, y + 0.003, z + 0.004];
        });
        surface(g, m.black, [edge(0.867), edge(0.917)]);
        trim(g, m.paint, 0.004, edge(0.921));
    }
    for (const side of sides) {
        const edge = side > 0 ? 1 : 0;
        const rail = front(edge, 0), bEnd = rear(edge, 1);
        const quarter: Patch = (u, v) => {
            const a = front(edge, v);
            const b = roof(edge, u);
            const end = 1.295 * (1 - v) + bEnd[2] * v + 0.148 * v * (1 - v);
            const z = a[2] + (end - a[2]) * u;
            const base = rail[1] * (1 - u) + 0.852 * u - 0.024 * Math.sin(u * Math.PI);
            const x = (rail[0] + side * 0.039 * u) * (1 - v) + b[0] * v;
            const y = base * (1 - v) + b[1] * v + 0.036 * v * (1 - v);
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
        sideWindows(g, m, side, quarter);
        const wiper = sample(14, t => {
            const [wx, wy, wz] = front(0.23 + side * 0.208 + t * 0.41, 0.072 + 0.05 * t);
            return [wx, wy + 0.006, wz - 0.009];
        });
        trim(g, m.black, 0.006, wiper);
        trim(g, m.chrome, 0.0035, [wiper[7], [side * 0.326, 0.792, -0.586]]);
    }
}
