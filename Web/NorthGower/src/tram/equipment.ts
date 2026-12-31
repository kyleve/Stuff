import type { Group } from 'three';
import { block, disc, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { tram } from './dimensions.ts';
import type { Finishes } from './finish.ts';

// Each accordion pivots on the bisector. The outer folds slide under
// the surrounding panels on the inside of a corner and emerge outside.
export function bellows(g: Group, m: Finishes, depth: number) {
    const crest = [
        [-1.015, 0.168], [-1.121, 0.218], [-1.121, 3.058], [-1.103, 3.215],
        [-1.054, 3.311], [-0.966, 3.35], [-0.859, 3.371],
    ];
    const profile = [...crest, ...crest.map(([x, y]) => [-x, y]).reverse(), crest[0]];
    const fold = (z: number, rise: number): XYZ[] =>
        profile.map(([x, y]) => [x + Math.sign(x) * rise, y + (y > 3 ? rise : 0), z - depth]);
    const pitch = tram.gap / 6;
    for (let i = -5; i <= 5; i++) {
        const z = i * pitch;
        const a = fold(z - 0.006, 0.026);
        const b = fold(z + 0.006, 0.026);
        surface(g, m.seal, [fold(z - pitch / 2, -0.037), a]);
        surface(g, m.metal, [a, b]);
        surface(g, m.black, [b, fold(z + pitch / 2, -0.037)]);
    }
    block(g, m.iron, [0, 0.262, -depth], [1.964, 0.095, 1.133]);
}

// Single-arm collector on the suspended module. The sprung twin strips
// at the top have downturned horns on either end.
export function pantograph(g: Group, m: Finishes) {
    const d = -(tram.inner + tram.outer) / 2;
    const base = d + 1.066;
    const elbow = d - 0.657;
    const top = { y: 5.196, z: d + 0.704 };
    for (const s of sides) {
        const x = s * 0.468;
        for (const depth of [base, elbow]) {
            block(g, m.iron, [x, 3.529, depth], [0.163, 0.173, 0.182]);
            for (let i = 0; i < 4; i++) block(g, m.black, [x, 3.475 + i * 0.034, depth], [0.214, 0.013, 0.206]);
        }
        block(g, m.iron, [x, 3.639, (base + elbow) / 2], [0.065, 0.082, base - elbow + 0.29]);
        trim(g, m.black, 0.039, [[s * 0.098, 3.72, base], [s * 0.125, 4.478, elbow]]);
        trim(g, m.iron, 0.023, [[s * 0.34, 4.473, elbow], [s * 0.204, 5.109, top.z]]);
        trim(g, m.iron, 0.016, [[s * 0.295, 4.45, elbow], [s * 0.231, 3.71, d + 0.78]]);
        trim(g, m.black, 0.021, [[x, 3.659, d - 0.202], [s * 0.091, 3.813, base - 0.224]]);
        block(g, m.iron, [s * 0.209, 5.104, top.z], [0.048, 0.072, 0.441]);
        const z = top.z + s * 0.185;
        const y = top.y;
        trim(g, m.iron, 0.018, [[-0.942, y - 0.17, z], [-0.822, y - 0.04, z], [-0.588, y, z],
            [0.588, y, z], [0.822, y - 0.04, z], [0.942, y - 0.17, z]]);
        block(g, m.black, [0, y + 0.019, z], [1.227, 0.033, 0.049]);
        trim(g, m.iron, 0.015, [[-0.619, y - 0.032, z], [0, y - 0.047, z], [0.619, y - 0.032, z]]);
    }
    disc(g, m.iron, [0, 3.717, base], 0.066, 1.069).rotation.set(0, 0, Math.PI / 2);
    disc(g, m.black, [0, 4.47, elbow], 0.058, 0.793).rotation.set(0, 0, Math.PI / 2);
    trim(g, m.iron, 0.012, [[0, 4.531, elbow + 0.126], [0, 5.102, top.z + 0.14]]);
}
