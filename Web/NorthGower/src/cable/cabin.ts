import type { Group } from 'three';
import { block, sample, sides, surface, trim } from '../car/parts.ts';
import { powell } from './dimensions.ts';
import type { Finishes } from './finish.ts';
import { rod, sash, sideSign } from './joinery.ts';

const { halfCabin, partition, cabinEnd, sill, eave, floor } = powell;
const middle = (partition + cabinEnd) / 2, length = cabinEnd - partition;

function panels(g: Group, m: Finishes, s: number) {
    const x = s * halfCabin;
    block(g, m.black, [x - s * 0.073, 0.53, middle], [0.138, 0.177, length]);
    block(g, m.blue, [x - s * 0.02, 0.75, middle], [0.062, 0.283, length]);
    sideSign(g, m.operator, x + s * 0.016, 0.747, middle, length - 0.268, 0.143);
    block(g, m.wine, [x, 1.163, middle], [0.071, 0.554, length]);
    // Gold leaf around the recessed side panels and the fleet numbers.
    const face = x + s * 0.041;
    for (const t of sides) {
        const z = middle + t * (length / 2 - 0.068);
        const edge = z - t * 0.074;
        for (const y of [0.938, 1.392]) {
            rod(g, m.gold, 0.005, [face, y, middle], [face, y, edge]);
        }
        rod(g, m.gold, 0.005, [face, 0.938, edge], [face, 1.012, z]);
        rod(g, m.gold, 0.005, [face, 1.012, z], [face, 1.318, z]);
        rod(g, m.gold, 0.005, [face, 1.318, z], [face, 1.392, edge]);
        sideSign(g, m.sideNumber, face, 1.167, middle + t * 1.48, 0.368, 0.184);
    }
    block(g, m.mahogany, [face, 1.162, middle], [0.038, 0.517, 2.366]);
    sideSign(g, m.advert, face + s * 0.025, 1.162, middle, 2.332, 0.48);
    block(g, m.gold, [x, sill - 0.008, middle], [0.099, 0.036, length + 0.015]);

    const spacing = (length - 0.082) / 4;
    for (let i = 0; i <= 4; i++) {
        const z = partition + 0.041 + i * spacing;
        block(g, m.rail, [x, 1.988, z], [0.074, 1.05, 0.082]);
        if (i < 4) {
            sash(g, m, spacing - 0.08, (u, y, d) => [x + s * d, y, z + spacing / 2 - s * u], 0);
        }
    }
    block(g, m.ivory, [x, 2.461, middle], [0.085, 0.081, length]);
}

function doorway(g: Group, m: Finishes, s: number) {
    const z = s < 0 ? partition : cabinEnd;
    for (const t of sides) {
        const x = t * 0.647;
        block(g, m.oak, [x, 1.069, z], [0.612, 0.773, 0.074]);
        block(g, m.mahogany, [x, 1.05, z + s * 0.041], [0.487, 0.561, 0.018]);
        block(g, m.oak, [x, 1.05, z + s * 0.052], [0.453, 0.528, 0.016]);
        block(g, m.rail, [x, sill, z], [0.62, 0.039, 0.106]);
        block(g, m.wine, [t * 0.355, 1.577, z], [0.067, 1.831, 0.092]);
        sash(g, m, 0.559, (u, y, d) => [x + s * u, y, z + s * d], 4);
        rod(g, m.iron, 0.014, [t * 0.359, 1.067, z + s * 0.115], [t * 0.359, 1.903, z + s * 0.115]);
        for (const y of [1.067, 1.903]) {
            rod(g, m.gold, 0.016, [t * 0.359, y, z], [t * 0.359, y, z + s * 0.117]);
        }
    }
    const arch = sample(12, t => [s * 0.646 * (t - 0.5), 2.274 + 0.36 * t * (1 - t), z + s * 0.038]);
    surface(g, m.wine, [arch.map(([x, , v]) => [x, eave, v]), arch]);
    trim(g, m.gold, 0.012, arch);
}

export function cabin(g: Group, m: Finishes) {
    for (const s of sides) {
        panels(g, m, s);
        doorway(g, m, s);
        // Longitudinal benches in the saloon face one another.
        block(g, m.mahogany, [s * 0.768, 0.88, middle], [0.352, 0.4, length - 0.08]);
        for (let i = 0; i < 8; i++) {
            block(g, m.lamplit, [s * (0.537 + i * 0.052), 1.091, middle], [0.049, 0.039, length - 0.09]);
            block(g, m.lamplit, [s * (0.9 + i * 0.006), 1.131 + i * 0.045, middle], [0.043, 0.042, length - 0.09]);
        }
        for (const z of [partition + 0.323, cabinEnd - 0.323]) {
            trim(g, m.ivory, 0.017, [[s * 0.496, floor, z], [s * 0.496, 1.133, z],
                [s * 0.447, 1.216, z], [s * 0.447, 1.786, z], [s * 0.497, 2.415, z], [s * 0.589, eave, z]]);
        }
        rod(g, m.gold, 0.014, [s * 0.501, 2.429, partition], [s * 0.501, 2.429, cabinEnd]);
    }
}
