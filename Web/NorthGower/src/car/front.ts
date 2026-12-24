import type { Group } from 'three';
import { deck, flank, intake } from './body.ts';
import { headlights } from './headlights.ts';
import { block, disc, oval, ring, sample, sides, surface, trim, type Finishes, type XYZ } from './parts.ts';

function airCleaner(g: Group, m: Finishes) {
    const z = -0.874, radius = 0.161;
    const edge = sample(56, t => deck(0.171 * Math.cos(t * Math.PI * 2), z + 0.171 * Math.sin(t * Math.PI * 2), 0.002));
    trim(g, m.black, 0.0046, edge.slice(1), true);
    surface(g, m.seam, [edge, edge.map(([x, y, p]) => [x * 0.89, y + 0.003, z + (p - z) * 0.89])]);
    const pleats = (y: number) => sample(360, t => {
        const r = radius - 0.0025 * Math.cos(t * Math.PI * 180);
        return [r * Math.cos(t * Math.PI * 2), y, z + r * Math.sin(t * Math.PI * 2)];
    });
    surface(g, m.filter, [pleats(0.715), pleats(0.826)]);
    for (const y of [0.723, 0.828]) {
        ring(g, m.black, [0, y - 0.003, z], radius, 0.005).rotation.x = Math.PI / 2;
        ring(g, m.chrome, [0, y, z], radius + 0.002, 0.005).rotation.x = Math.PI / 2;
    }
    disc(g, m.polished, [0, 0.83, z], radius, 0.008).rotation.x = 0;
    oval(g, m.chrome, [0, 0.834, z], [0.153, 0.011, 0.153]);
    ring(g, m.alloy, [0, 0.842, z], 0.081, 0.002).rotation.x = Math.PI / 2;
    disc(g, m.black, [0, 0.845, z], 0.017, 0.003).rotation.x = 0;
    disc(g, m.polished, [0, 0.852, z], 0.009, 0.014).rotation.x = 0;
    for (const s of sides) oval(g, m.chrome, [s * 0.013, 0.856, z], [0.011, 0.005, 0.004]).rotation.z = s * 0.45;
}

function grille(g: Group, m: Finishes) {
    block(g, m.black, [0, 0.341, -2.132], [0.93, 0.164, 0.066], 0.029);
    for (let i = -31; i <= 31; i++) {
        block(g, m.vinyl, [i * 0.014, 0.343, -2.165], [0.002, 0.138, 0.004]);
    }
    for (let i = 0; i < 10; i++) {
        block(g, m.vinyl, [0, 0.279 + 0.014 * i, -2.165], [0.867, 0.002, 0.005]);
    }
    for (const side of sides) {
        const x = side * 0.227;
        disc(g, m.black, [x, 0.361, -2.167], 0.058, 0.013);
        ring(g, m.chrome, [x, 0.361, -2.173], 0.051, 0.0037);
        oval(g, m.polished, [x, 0.361, -2.173], [0.048, 0.048, 0.011]);
        for (let i = -5; i <= 5; i++) {
            const span = Math.sqrt(0.048 ** 2 - (i * 0.008) ** 2);
            trim(g, m.alloy, 0.001, [[x - span, 0.361 + i * 0.008, -2.177],
                [x, 0.361 + i * 0.008, -2.185], [x + span, 0.361 + i * 0.008, -2.177]]);
        }
        block(g, m.black, [side * 0.352, 0.351, -2.17], [0.034, 0.153, 0.059], 0.014).rotation.x = -0.19;
        block(g, m.chrome, [side * 0.367, 0.352, -2.182], [0.008, 0.151, 0.028], 0.004).rotation.x = -0.19;
    }
}

function indicators(g: Group, m: Finishes, side: number) {
    const x = side * 0.511;
    disc(g, m.black, [x, 0.345, -2.114], 0.077, 0.05);
    ring(g, m.chrome, [x, 0.345, -2.139], 0.069, 0.0054);
    oval(g, m.amber, [x, 0.345, -2.14], [0.063, 0.063, 0.016]);
    for (let i = 1; i <= 7; i++) {
        const r = i * 0.008;
        ring(g, m.amber, [x, 0.345, -2.14 - 0.016 * Math.sqrt(1 - (r / 0.063) ** 2)], r, 0.0012);
    }
    const lens = (u: number, v: number) => {
        const z = -2.064 + 0.212 * u + 0.014 * (1 - u) * v;
        const h = 0.009 + 0.058 * (1 - (1 - u) ** 3);
        const y = 0.468 + 0.009 * u + h * v;
        return flank(side, y, z, 0.012 + 0.0015 * Math.sin(Math.PI * v) * Math.sin(36 * Math.PI * u));
    };
    const bottom = sample(72, t => lens(t, 0));
    const top = sample(72, t => lens(t, 1));
    const rows = [bottom, sample(72, t => lens(t, 0.52)), top];
    surface(g, m.amber, side > 0 ? rows : rows.reverse());
    const rim = [...bottom, ...sample(7, t => lens(1, t)).slice(1, -1), ...top.reverse()];
    trim(g, m.chrome, 0.0032, rim, true);
    oval(g, m.alloy, lens(0.916, 0.515), [0.004, 0.004, 0.004]);
}

function inlets(g: Group, m: Finishes) {
    for (const side of sides) {
        const edge = (u: number, v: number) => {
            const width = intake.halfWidth * (1 - 0.061 * v);
            const x = side * (intake.x + width * u);
            const z = intake.z - 0.005 - 0.007 * u ** 10 - v * (0.033 - 0.017 * u ** 8);
            return deck(x, z, 0.0036);
        };
        const lip = sample(28, t => edge(2 * t - 1, 0));
        surface(g, m.black, [lip, sample(28, t => edge(2 * t - 1, 1))]);
        trim(g, m.paint, 0.0042, lip);
        for (let i = 0; i < 14; i++) {
            const x = side * (0.133 + 0.021 * i);
            const z = -0.673 + 0.04 * (i / 13) ** 2;
            trim(g, m.black, 0.0038, sample(4, t => deck(x, z + 0.033 * t, 0.003)));
        }
    }
    ring(g, m.chrome, deck(0, -1.844, 0.008), 0.046, 0.0045).rotation.x = -1.248;
    trim(g, m.chrome, 0.005, [
        deck(-0.073, -1.85, 0.013), deck(0.009, -1.834, 0.013),
        deck(-0.007, -1.855, 0.013), deck(0.073, -1.84, 0.013),
    ]);
}

export function frontDetails(g: Group, m: Finishes) {
    airCleaner(g, m);
    inlets(g, m);
    grille(g, m);
    const bumper: XYZ[] = [
        [-0.734, 0.451, -1.848], [-0.701, 0.447, -1.971], [-0.652, 0.441, -2.076],
        [-0.52, 0.439, -2.14], [-0.26, 0.432, -2.168], [0, 0.433, -2.179],
        [0.26, 0.432, -2.168], [0.52, 0.439, -2.14], [0.652, 0.441, -2.076],
        [0.701, 0.447, -1.971], [0.734, 0.451, -1.848],
    ];
    trim(g, m.chrome, 0.022, bumper);
    trim(g, m.paint, 0.022, [[-0.591, 0.345, -2.056], [-0.402, 0.255, -2.115],
        [0, 0.241, -2.131], [0.402, 0.255, -2.115], [0.591, 0.345, -2.056]]);
    for (const side of sides) indicators(g, m, side);
    return headlights(g, m);
}
