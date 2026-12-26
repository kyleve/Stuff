import { Group } from 'three';
import { rail } from './dimensions.ts';
import { block, disc, sides, surface, trim, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { aperture, attach, vent } from './panels.ts';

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

function operatingCab(body: Group, m: Finishes, side: number) {
    const cab = new Group();
    // Full-width cab at each end. The shut partition stops the bright saloon
    // lights from showing through where the driver's desk should be.
    for (const s of sides) {
        block(cab, m.sill, [s * 0.944, 2.225, 9.592], [1.027, 2.158, 0.064]);
        block(cab, m.liner, [s * 0.944, 2.225, 9.551], [1.027, 2.158, 0.024]);
        block(cab, m.iron, [s * 0.944, 2.49, 9.636], [0.719, 0.894, 0.034], 0.045);
        block(cab, m.chrome, [s * 0.427, 2.209, 9.599], [0.035, 2.144, 0.127]);
    }
    block(cab, m.sill, [0, 2.238, 9.57], [0.852, 2.182, 0.034]);
    aperture(cab, m, [0, 2.672, 9.638], [0.829, 1.272], [0.584, 0.927], 0.081, m.alloy);
    block(cab, m.rubber, [0, 2.672, 9.593], [0.611, 0.961, 0.014]);
    block(cab, m.alloy, [0, 1.594, 9.621], [0.829, 0.887, 0.034]);
    block(cab, m.sill, [0, 3.241, 10.137], [2.797, 0.041, 1.062]);
    vent(cab, m, [0.891, 2.814, 9.668], 0.43, 0.182, 5);

    // Adjustable seat, control stand, brake gauges and handles. The
    // operator is on the train's right when looking out through the glass.
    block(cab, m.iron, [-0.889, 1.454, 9.987], [0.261, 0.606, 0.263]);
    block(cab, m.rubber, [-0.889, 1.81, 9.987], [0.526, 0.117, 0.465], 0.039);
    block(cab, m.rubber, [-0.889, 2.11, 9.799], [0.519, 0.603, 0.088], 0.042);
    block(cab, m.iron, [-0.872, 1.591, 10.574], [0.885, 0.866, 0.398]);
    block(cab, m.black, [-0.872, 2.019, 10.584], [0.917, 0.109, 0.451], 0.028);
    for (const x of [-0.586, -0.799, -1.012]) {
        disc(cab, m.sill, [x, 2.079, 10.637], 0.098, 0.088);
        disc(cab, m.liner, [x, 2.079, 10.589], 0.083, 0.016);
        block(cab, m.iron, [x, 2.079, 10.573], [0.01, 0.083, 0.014]).rotation.z = (x + 0.699) * 4;
    }
    for (const x of [-1.199, -0.521]) {
        block(cab, m.chrome, [x, 2.158, 10.458], [0.029, 0.184, 0.029]);
        block(cab, m.rubber, [x, 2.248, 10.431], [0.051, 0.054, 0.133]);
    }
    if (side < 0) cab.rotation.y = Math.PI;
    attach(body, cab);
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
        operatingCab(g, m, s);
    }
    block(g, m.liner, [0, 3.295, 0], [2.841, 0.085, 19.24]);
}
