import { Group } from 'three';
import { block, disc, ring, sample, sides, trim, weld, type XYZ } from '../car/parts.ts';
import { powell } from './dimensions.ts';
import type { Finishes } from './finish.ts';
import { rod } from './joinery.ts';

const { front, partition, floor, eave } = powell;
const length = partition - front;
const middle = (partition + front) / 2;

function benches(g: Group, m: Finishes) {
    for (const s of sides) {
        // Slats wrap around the front of the seat. The seats face the
        // street, leaving a working aisle between their high wooden backs.
        for (let k = 0; k < 7; k++) {
            const x = 0.453 + 0.061 * k;
            const y = floor + 0.433 + 0.008 * Math.sin(k * Math.PI / 6);
            block(g, m.lamplit, [s * x, y, middle], [0.058, 0.036, length - 0.112]);
            block(g, m.lamplit, [s * (0.421 - 0.011 * k), y + 0.052 + 0.061 * k, middle],
                [0.036, 0.059, length - 0.112]).rotation.z = s * 0.17;
        }
        block(g, m.mahogany, [s * 0.835, floor + 0.389, middle], [0.042, 0.067, length - 0.1]);
        rod(g, m.lamplit, 0.031, [s * 0.352, 1.584, front + 0.06], [s * 0.352, 1.584, partition - 0.06]);
        for (let i = 0; i <= 4; i++) {
            const z = front + 0.087 + (length - 0.174) * i / 4;
            block(g, m.rail, [s * 0.626, 1.054, z], [0.445, 0.066, 0.044]);
            block(g, m.iron, [s * 0.785, 0.865, z], [0.046, 0.34, 0.038]);
            rod(g, m.iron, 0.019, [s * 0.799, 0.711, z], [s * 0.436, 1.028, z]);
            rod(g, m.mahogany, 0.023, [s * 0.396, 1.046, z], [s * 0.315, 1.577, z]);
            for (const x of [0.464, 0.81]) {
                rod(g, m.gold, 0.006, [s * x, 1.126, z], [s * x, 1.148, z]);
            }
        }
    }
}

function runningBoards(g: Group, m: Finishes) {
    for (const s of sides) {
        const x = s * 1.015;
        block(g, m.blue, [s * 0.964, 0.608, middle], [0.081, 0.106, length - 0.07]);
        block(g, m.silver, [s * 1.068, 0.346, middle], [0.301, 0.049, length - 0.034]);
        block(g, m.black, [s * 1.067, 0.377, middle], [0.25, 0.015, length - 0.039]);
        for (let i = 0; i <= 4; i++) {
            const z = front + 0.04 + (length - 0.08) * i / 4;
            block(g, m.iron, [s * 0.87, 0.592, z], [0.298, 0.045, 0.068]);
            rod(g, m.iron, 0.019, [s * 0.819, 0.56, z], [s * 1.097, 0.317, z]);
            rod(g, m.silver, 0.018, [x, 0.318, z], [x, eave, z]);
            if (i > 0 && i < 4) {
                block(g, m.rail, [x, 1.594, z], [0.068, 1.807, 0.075], 0.009);
                for (const y of [0.886, 1.457, 2.131, 2.42]) {
                    block(g, m.iron, [x, y, z], [0.081, 0.047, 0.083]);
                }
                trim(g, m.iron, 0.019, [[x, 2.16, z], [x, 2.34, z + 0.07], [x, 2.475, z + 0.227]]);
                trim(g, m.iron, 0.019, [[x, 2.16, z], [x, 2.34, z - 0.07], [x, 2.475, z - 0.227]]);
            }
            for (const y of [0.878, 1.446, 2.131]) {
                rod(g, m.black, 0.021, [x, y, z], [x + s * 0.101, y, z]);
            }
            rod(g, m.ivory, 0.017, [x + s * 0.1, 0.878, z], [x + s * 0.1, 2.126, z]);
        }
    }
}

// Each operating handle pivots in its own slotted quadrant. The rack,
// pedal, sand box and emergency lever stay bolted to the floor.
function quadrant(g: Group, m: Finishes, grip: boolean) {
    const x = grip ? 0 : 0.205, z = -2.527, pivot = floor + 0.086;
    const length = grip ? 1.07 : 0.94;
    const lever = new Group();
    lever.name = grip ? 'Grip' : 'Track brake';
    lever.position.set(x, pivot, z);
    const rake = grip ? 0.234 : 0.277;
    rod(lever, m.iron, 0.019, [0, 0, 0], [0, length, -rake]);
    rod(lever, m.silver, 0.013, [0.03, 0.183, -0.016], [0.03, length, -rake + 0.071]);
    rod(lever, m.lamplit, 0.032, [0, length - 0.147, -rake + 0.033], [0, length + 0.042, -rake]);
    rod(lever, m.gold, 0.033, [0, length + 0.043, -rake], [0, length + 0.066, -rake]);
    disc(lever, m.silver, [0.03, 0.184, -0.016], 0.036, 0.032).rotation.set(0, Math.PI / 2, 0);
    g.add(weld(lever));
    block(g, m.black, [x, floor + 0.024, z], [0.136, 0.042, 0.885]);
    for (const side of sides) {
        const arc = sample(21, t => [x + side * 0.044, pivot + 0.36 * Math.cos(t - 0.5), z + 0.55 * Math.sin(t - 0.5)]);
        trim(g, m.iron, 0.017, arc);
        for (const p of arc) block(g, m.silver, p, [0.032, 0.04, 0.01]);
        for (const p of [arc[0], arc[arc.length - 1]]) rod(g, m.iron, 0.014, p, [p[0], floor, p[2]]);
    }
    return lever;
}

export function platform(g: Group, m: Finishes) {
    benches(g, m);
    runningBoards(g, m);
    const grip = quadrant(g, m, true), brake = quadrant(g, m, false);
    block(g, m.silver, [0.185, floor + 0.016, -1.807], [0.174, 0.025, 0.514]);
    block(g, m.black, [0.185, floor + 0.033, -1.807], [0.115, 0.012, 0.448]);
    rod(g, m.iron, 0.025, [0.185, floor, -1.74], [0.185, 0.901, -2.003]);
    block(g, m.black, [0.185, 0.909, -2.003], [0.144, 0.041, 0.171]).rotation.x = 0.327;
    rod(g, m.iron, 0.018, [-0.21, floor, -2.306], [-0.21, 1.237, -2.643]);
    rod(g, m.wine, 0.025, [-0.21, 1.237, -2.643], [-0.21, 1.363, -2.723]);
    block(g, m.boards, [-0.181, floor + 0.119, -3.645], [0.319, 0.225, 0.449]);
    // The overhead line runs back to the conductor. The short pull
    // beside the grip reaches the brass bell on the leading roof.
    rod(g, m.mahogany, 0.005, [-0.217, 2.435, front], [-0.217, 2.435, partition]);
    const line: XYZ = [-0.217, 2.435, -2.42];
    rod(g, m.black, 0.008, line, [-0.217, 2.136, -2.42]);
    ring(g, m.lamplit, [-0.217, 2.085, -2.42], 0.052, 0.009);
    return { grip, brake };
}
