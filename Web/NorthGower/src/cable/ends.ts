import type { Group } from 'three';
import { block, disc, oval, ring, sides } from '../car/parts.ts';
import { powell } from './dimensions.ts';
import type { Finishes } from './finish.ts';
import { endSign, rod, sash } from './joinery.ts';

const { front, rear, cabinEnd, sill, eave, head, tail } = powell;

function headlight(g: Group, m: Finishes) {
    const { y } = head;
    const z = head.z + 0.021;
    disc(g, m.ivory, [0, y, z + 0.039], 0.123, 0.036);
    ring(g, m.gold, [0, y, z + 0.022], 0.124, 0.006);
    disc(g, m.black, [0, y, z + 0.02], 0.095, 0.025);
    ring(g, m.iron, [0, y, z + 0.006], 0.087, 0.016);
    ring(g, m.silver, [0, y, z - 0.005], 0.077, 0.008);
    oval(g, m.beam, [0, y, z], [0.068, 0.068, 0.021]);
}

export function dash(g: Group, m: Finishes) {
    block(g, m.ivory, [0, 1.043, front], [1.899, 0.795, 0.069]);
    endSign(g, m.front, 1.043, front - 0.041, 1.864, 0.756);
    headlight(g, m);
    block(g, m.mahogany, [0, sill - 0.019, front], [1.91, 0.063, 0.106]);
    block(g, m.wine, [0, 2.467, front], [1.931, 0.075, 0.071]);
    for (const i of [-1, 0, 1]) {
        const x = i * 0.623;
        sash(g, m, 0.552, (u, y, d) => [x - u, y, front - d], i === 0 ? 0 : 2);
        for (const s of sides) {
            block(g, m.rail, [x + s * 0.253, 1.919, front - 0.031], [0.048, 0.898, 0.018]);
        }
    }
    for (const s of sides) {
        for (const x of [0.3115, 0.9345]) {
            block(g, m.wine, [s * x, 1.998, front], [0.073, 1.079, 0.087]);
        }
        block(g, m.ivory, [s * 0.924, 1.048, front - 0.049], [0.017, 0.729, 0.02]);
        for (const y of [0.734, 1.353]) {
            disc(g, m.silver, [s * 0.926, y, front - 0.059], 0.012, 0.007);
        }
        rod(g, m.iron, 0.022, [s * 0.95, 0.671, front], [s * 0.95, 1.451, front]);
        // The pale fender hangs below the black timber bumper.
        rod(g, m.black, 0.037, [s * 0.535, 0.567, front], [s * 0.535, 0.213, front]);
        block(g, m.ivory, [s * 0.336, 0.229, front - 0.027], [0.663, 0.235, 0.065], 0.032);
    }
    block(g, m.ivory, [0, 0.282, front - 0.019], [1.184, 0.146, 0.062]);
    block(g, m.black, [0, 0.203, front - 0.063], [0.074, 0.121, 0.014], 0.007);
    block(g, m.black, [0, 0.568, -4.093], [2.149, 0.167, 0.196], 0.011);
    block(g, m.iron, [0, 0.57, -4.18], [0.202, 0.116, 0.047]);
    block(g, m.black, [0, 0.57, -4.207], [0.146, 0.06, 0.016]);
}

export function platformGate(g: Group, m: Finishes) {
    const middle = (rear + cabinEnd) / 2, depth = rear - cabinEnd;
    block(g, m.black, [0, 0.566, rear], [2.005, 0.147, 0.165]);
    block(g, m.iron, [0, 0.541, rear + 0.075], [0.195, 0.137, 0.108]);
    block(g, m.ivory, [0, 1.081, rear], [1.841, 0.796, 0.054]);
    endSign(g, m.rear, 1.081, rear + 0.033, 1.829, 0.791);
    rod(g, m.rail, 0.026, [-0.974, 1.579, rear], [0.974, 1.579, rear]);
    for (const s of sides) {
        const x = s * 0.966;
        rod(g, m.ivory, 0.021, [x, 0.613, rear], [x, eave, rear]);
        for (const y of [0.81, 1.341, 1.577]) {
            rod(g, m.silver, 0.016, [x, y, rear], [s * 0.853, y, rear]);
        }
        rod(g, m.gold, 0.011, [s * 0.496, 1.458, rear], [s * 0.496, 1.579, rear]);
        block(g, m.iron, [s * 0.983, 0.365, middle], [0.389, 0.061, depth - 0.04]);
        block(g, m.silver, [s * 1.167, 0.387, middle], [0.032, 0.042, depth - 0.039]);
        for (const z of [cabinEnd + 0.056, rear - 0.056]) {
            rod(g, m.iron, 0.026, [s * 0.814, 0.567, z], [s * 1.085, 0.34, z]);
        }
    }
    // The conductor's platform is open on the curb side. A scissor
    // gate protects the other side from passing traffic.
    rod(g, m.black, 0.019, [-0.954, 0.673, rear], [-0.954, 1.823, rear]);
    const step = (depth - 0.073) / 6;
    for (let i = 0; i < 5; i++) {
        const z = cabinEnd + 0.036 + i * step;
        for (const s of sides) {
            const x = -0.958 + s * 0.014;
            rod(g, m.black, 0.013, [x, 0.691, z + step * (1 - s)], [x, 1.817, z + step * (1 + s)]);
        }
        for (const y of [0.7, 1.254, 1.81]) {
            rod(g, m.silver, 0.019, [-0.982, y, z + step], [-0.94, y, z + step]);
        }
    }
    const lampZ = tail.z - 0.025;
    rod(g, m.iron, 0.016, [0, 2.612, lampZ], [0, tail.y, lampZ]);
    disc(g, m.black, [0, tail.y, lampZ - 0.031], 0.065, 0.053);
    ring(g, m.silver, [0, tail.y, lampZ], 0.056, 0.009);
    oval(g, m.red, [0, tail.y, lampZ], [0.05, 0.05, 0.025]);
}
