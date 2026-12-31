import type { Group, Material } from 'three';
import { block, disc, sample, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { type Carbody, gauge, jointLimit, sideWidth } from './dimensions.ts';
import type { Finishes } from './finish.ts';

export function truck(g: Group, m: Finishes, c: Carbody, centre: number) {
    const cross = (material: Material, p: XYZ, radius: number, depth: number) => {
        disc(g, material, p, radius, depth).rotation.set(0, 0, Math.PI / 2);
    };
    block(g, m.iron, [0, 0.424, -centre], [1.72, 0.22, 0.724]);
    for (const s of sides) {
        const x = s * (gauge / 2 + 0.03);
        block(g, m.iron, [s * 0.932, 0.487, -centre], [0.206, 0.154, 2.173]);
        block(g, m.seal, [s * 0.936, 0.109, -centre], [0.131, 0.119, 1.18]);
        for (const t of sides) {
            const z = -centre + t * c.wheelbase / 2;
            const r = c.radius;
            if (s > 0) cross(m.iron, [0, r, z], 0.072, 1.764);
            cross(m.steel, [x, r, z], r, 0.133);
            cross(m.iron, [x + s * 0.069, r, z], r - 0.038, 0.018);
            cross(m.rubber, [x + s * 0.16, r, z], 0.138, 0.184);
            cross(m.steel, [x + s * 0.26, r, z], 0.076, 0.028);
            block(g, m.iron, [s * 0.943, 0.382, z + t * 0.242], [0.17, 0.273, 0.136]);
            for (let i = 0; i < 5; i++) {
                block(g, i % 2 ? m.rubber : m.iron, [s * 0.975, 0.242 + i * 0.039, -centre + t * 0.443],
                    [0.158, 0.039, 0.235]);
            }
        }
        block(g, m.rubber, [s * 1.036, 0.485, -centre], [0.093, 0.29, 0.36]);
        for (const y of [0.419, 0.53]) cross(m.steel, [s * 1.088, y, -centre], 0.021, 0.011);
    }
}

// The centre truck carries a round turntable. The corrugations continue
// behind both shells so the outside of a tight turn never opens to daylight.
export function joint(g: Group, m: Finishes, c: Carbody) {
    truck(g, m, c, 0);
    const radius = c.width / 2 - 0.036;
    // Run the circular sleeve behind the jambs even on the outside
    // of a fully deflected joint. The Breda has the widest opening.
    const pitch = 0.064;
    const folds = Math.ceil((Math.asin(c.gap / (radius - 0.091)) + jointLimit / 2) / pitch);
    for (const s of sides) {
        const fold = (a: number, r: number): XYZ[] => [0.738, 3.044, 3.18, 3.241].map((y, i) => {
            const x = r - [0, 0, 0.045, 0.136][i];
            return [s * x * Math.cos(a), y, r * Math.sin(a)];
        });
        for (let i = -folds; i <= folds; i++) {
            const a = i * pitch;
            const flank = fold(a - 0.006, radius);
            const far = fold(a + 0.006, radius);
            surface(g, m.seal, [fold(a - pitch / 2, radius - 0.091), flank]);
            surface(g, c.id === 'boeing' ? m.steel : m.rubber, [flank, far]);
            surface(g, m.rubber, [far, fold(a + pitch / 2, radius - 0.091)]);
        }
        block(g, m.seal, [s * 0.938, 1.989, 0], [0.208, 2.19, 0.904]);
    }
    for (const y of [0.784, 3.182]) {
        disc(g, m.rubber, [0, y, 0], radius - 0.1, 0.128).rotation.x = 0;
    }
    block(g, m.rubber, [0, 3.259, 0], [2.064, 0.084, 1.095]);
}

export function coupler(g: Group, m: Finishes, c: Carbody) {
    const end = c.length / 2;
    const legacy = c.id === 'boeing';
    const z = end - 0.19;
    block(g, m.iron, [0, 0.404, -z + 0.507], [0.288, 0.193, 1.231]);
    block(g, m.rubber, [0, 0.427, -z], [0.756, 0.322, 0.256], 0.056);
    block(g, legacy ? m.iron : m.steel, [0, 0.406, -end + 0.047], [0.581, 0.289, 0.082], 0.035);
    disc(g, m.seal, [-0.118, 0.409, -end + 0.006], 0.112, 0.012);
    disc(g, m.iron, [0.125, 0.407, -end + 0.009], 0.068, 0.063);
    for (const s of sides) {
        block(g, m.seal, [s * 0.326, 0.422, -z], [0.107, 0.364, 0.356]);
        for (let i = 0; i < 4; i++) {
            block(g, m.iron, [s * 0.328, 0.403, -z - i * 0.051], [0.134, 0.26, 0.023]);
        }
        disc(g, m.rail, [s * 0.326, 0.489, -end + 0.008], 0.018, 0.009);
        trim(g, m.seal, 0.025, [[s * 0.238, 0.303, -z], [s * 0.32, 0.22, -z + 0.35],
            [s * 0.412, 0.347, -z + 0.697], [s * 0.408, 0.518, -z + 0.91]]);
    }
}

export function roof(g: Group, m: Finishes, c: Carbody) {
    const old = c.id === 'boeing';
    const crown = old ? 3.415 : 3.287;
    const w = c.width / 2;
    const arc = (d: number) => sample(32, t => {
        const a = Math.PI * t;
        return [sideWidth(c, d) * Math.cos(a), 3.119 + (crown - 3.119) * Math.sin(a), -d];
    });
    const shoulder = c.cab - c.rightDoor - 0.06;
    surface(g, m.skin, [arc(c.gap), arc(shoulder), arc(c.cab)]);
    for (const s of sides) {
        const end = old ? shoulder : c.cab;
        block(g, m.steel, [s * (w - 0.009), 3.105, -(c.gap + end) / 2], [0.036, 0.028, end - c.gap]);
        if (old) {
            for (const d of [2.74, 8.33]) {
                for (let i = 0; i < 5; i++) {
                    block(g, m.iron, [s * (w - 0.012), 3.035 + i * 0.018, -d], [0.042, 0.01, 0.373]);
                }
            }
        }
    }
    if (old) {
        for (const d of [1.24, 4.288, 7.92]) {
            block(g, m.skirt, [0, crown - 0.013, -d], [1.32, 0.058, 0.864], 0.029);
            for (let i = 0; i < 7; i++) block(g, m.steel, [0, crown + 0.015, -d + (i - 3) * 0.104], [1.254, 0.019, 0.069]);
        }
    } else {
        for (const d of [2.109, 4.764, 7.543]) {
            block(g, m.skirt, [0, 3.268, -d], [1.966, 0.181, 2.339], 0.041);
            for (const s of sides) {
                block(g, m.iron, [s * 0.477, 3.364, -d], [0.814, 0.027, 2.142]);
                for (let i = 0; i < 16; i++) {
                    block(g, m.steel, [s * 0.478, 3.388, -d + (i - 7.5) * 0.125], [0.839, 0.028, 0.062]);
                }
            }
        }
        if (c.id === 'breda') {
            block(g, m.skirt, [0, 3.348, -9.421], [1.61, 0.254, 1.128], 0.121);
            block(g, m.iron, [0, 3.396, -9.982], [1.382, 0.069, 0.03]);
            for (let i = 0; i < 8; i++) block(g, m.steel, [0, 3.406, -9.058 - 0.103 * i], [1.804, 0.069, 0.049]);
        }
    }
}

export function collector(g: Group, m: Finishes, c: Carbody) {
    const base = c.pantograph;
    const knee = base + 1.351;
    const top = base - 0.123;
    for (const d of [base, base + 0.398]) {
        block(g, m.iron, [0, 3.593, -d], [0.916, 0.087, 0.094]);
    }
    for (const s of sides) {
        const x = s * 0.427;
        for (const d of [base - 0.27, knee]) {
            block(g, m.iron, [x, 3.47, -d], [0.167, 0.143, 0.187]);
            for (let i = 0; i < 3; i++) block(g, m.rubber, [x, 3.463 + i * 0.033, -d], [0.21, 0.018, 0.227]);
        }
        block(g, m.iron, [x, 3.559, -base - 0.529], [0.083, 0.083, 1.853]);
        trim(g, m.seal, 0.041, [[s * 0.091, 3.623, -base], [s * 0.13, 4.531, -knee]]);
        trim(g, m.iron, 0.024, [[s * 0.317, 4.504, -knee], [s * 0.22, 5.317, -top]]);
        trim(g, m.iron, 0.015, [[s * 0.32, 4.478, -knee], [s * 0.237, 3.592, -base - 0.398]]);
        block(g, m.iron, [s * 0.23, 5.324, -top], [0.047, 0.079, 0.551]);
        const z = -top + s * 0.178;
        trim(g, m.seal, 0.022, [[-0.913, 5.191, z], [-0.73, 5.365, z], [-0.568, 5.397, z],
            [0.568, 5.397, z], [0.73, 5.365, z], [0.913, 5.191, z]]);
        block(g, m.iron, [0, 5.419, z], [1.242, 0.029, 0.058]);
    }
    block(g, m.iron, [0, 5.301, -top], [0.538, 0.071, 0.088]);
    disc(g, m.rubber, [0, 4.495, -knee], 0.047, 0.741).rotation.set(0, 0, Math.PI / 2);
}
