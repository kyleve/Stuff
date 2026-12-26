import { Group } from 'three';
import { rail } from '../car/vehicles.ts';
import { block, disc, sides, surface, trim, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { attach } from './panels.ts';

// One moulded fibreglass shell. The seat edge curls under at the front.
function seat(g: Group, m: Finishes, p: XYZ, yaw: number, orange: boolean) {
    const seat = new Group();
    const profile: [number, number][] = [[0.3, 0.19], [0.395, 0.21], [0.44, 0.16], [0.406, -0.12],
        [0.43, -0.19], [0.505, -0.214], [0.75, -0.242], [0.814, -0.274]];
    const rows = [-0.222, -0.192, 0, 0.192, 0.222].map(x => profile.map(([y,z]): XYZ => {
        const lip = Math.abs(x) > 0.2 ? 0.016 : 0;
        return [x, y + lip, z + lip];
    }));
    surface(seat, orange ? m.tangerine : m.yellow, rows);
    seat.rotation.y = yaw;
    seat.position.set(...p);
    attach(g, seat);
}

function seating(g: Group, m: Finishes, x: number, center: number) {
    const side = Math.sign(x);
    // Three longitudinal seats between two pairs of transverse seats.
    for (let i = -1; i <= 1; i++) seat(g, m, [x, rail.floor, center + i * 0.45], -side * Math.PI / 2, i === 0);
    block(g, m.liner, [x, 1.475, center], [0.485, 0.105, 1.42]);
    for (const s of sides) {
        const z = center + s * 0.95;
        for (let i = 0; i < 2; i++) {
            seat(g, m, [x - side * 0.464 * i, rail.floor, z], s > 0 ? 0 : Math.PI, i === 0);
        }
        block(g, m.liner, [x - side * 0.24, 1.468, z], [0.96, 0.115, 0.465]);
        block(g, m.liner, [x - side * 0.24, 1.738, z - s * 0.29], [0.958, 0.549, 0.049]);
        trim(g, m.chrome, 0.016, [[side * 0.471, 1.487, z + s * 0.093], [side * 0.471, 1.701, z],
            [side * 0.471, 1.978, z - s * 0.272], [side * 0.511, 2.02, z - s * 0.29],
            [side * 1.39, 2.02, z - s * 0.29]]);
        block(g, m.chrome, [side * 0.486, 2.645, z - s * 0.29], [0.031, 1.276, 0.031]);
    }
}

export function interior(g: Group, m: Finishes) {
    for (const s of sides) {
        for (let i = -1; i <= 1; i++) {
            seating(g, m, s * 1.185, i * rail.doorPitch);
        }
        block(g, m.chrome, [s * 0.535, 3.102, 0], [0.034, 0.038, 19.24]);
        for (let i = -4; i <= 4; i++) {
            block(g, m.tube, [s * 0.801, 3.224, i * 2.125], [0.234, 0.045, 2.08]);
            block(g, m.chrome, [s * 0.535, 3.17, i * 2.125], [0.034, 0.136, 0.034]);
        }
        // Keep the narrow cab at the opposite end and the gangway open to view.
        block(g, m.alloy, [s * 0.944, 2.205, -9.592], [1.027, 2.106, 0.064]);
        block(g, m.iron, [s * 0.949, 2.392, -9.538], [0.666, 0.668, 0.034]);
    }
    block(g, m.alloy, [-0.948, 2.207, 9.551], [1.026, 2.106, 0.063]);
    block(g, m.alloy, [-0.457, 2.207, 10.192], [0.044, 2.106, 1.287]);
    block(g, m.liner, [0, 3.295, 0], [2.841, 0.085, 19.24]);
    // Instrument desk below the windscreen.
    block(g, m.iron, [0.901, 1.743, -10.755], [0.986, 0.613, 0.449]);
    block(g, m.black, [0.9, 2.018, -10.678], [0.981, 0.115, 0.494]);
    for (const x of [0.567, 0.799, 1.031]) {
        disc(g, m.sill, [x, 2.061, -10.61], 0.106, 0.071);
        disc(g, m.liner, [x, 2.061, -10.562], 0.092, 0.026);
        block(g, m.iron, [x, 2.068, -10.545], [0.01, 0.083, 0.014]).rotation.z = (x - 0.67) * 4;
    }
    block(g, m.chrome, [1.213, 2.136, -10.513], [0.027, 0.156, 0.027]);
    block(g, m.rubber, [1.212, 2.217, -10.532], [0.05, 0.051, 0.107]);
}
