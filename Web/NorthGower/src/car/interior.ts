import { Group } from 'three';
import { block, disc, oval, ring, sample, sides, surface, trim, weld, type Finishes, type XYZ } from './parts.ts';

function rollBar(g: Group, m: Finishes) {
    const bend = (side: number) => sample(8, t => [
        side * (0.389 + 0.094 * Math.cos(t * Math.PI / 2)),
        1.006 + 0.094 * Math.sin(t * Math.PI / 2), 0.768,
    ]);
    trim(g, m.cage, 0.022, [
        [-0.483, 0.411, 0.768], [-0.483, 0.915, 0.768], ...bend(-1),
        ...bend(1).reverse(), [0.483, 0.915, 0.768], [0.483, 0.411, 0.768],
    ]);
    for (const side of sides) {
        const x = side * 0.483;
        trim(g, m.cage, 0.019, [[x, 1.058, 0.768], [x, 1.047, 0.845], [x, 0.79, 1.244]]);
    }
}

function instruments(g: Group, m: Finishes) {
    block(g, m.black, [0, 0.706, -0.324], [1.22, 0.184, 0.41], 0.046);
    block(g, m.vinyl, [-0.163, 0.713, -0.12], [0.768, 0.172, 0.077], 0.028);
    for (const x of [-0.422, -0.266, -0.128, 0, 0.128]) {
        const r = x < -0.2 ? 0.064 : 0.046;
        disc(g, m.black, [x, 0.719, -0.082], r, 0.017);
        ring(g, m.alloy, [x, 0.719, -0.073], r, 0.003);
        for (let i = -5; i <= 5; i++) {
            const a = 0.45 * i;
            block(g, m.gauges, [x + 0.84 * r * Math.sin(a), 0.719 + 0.84 * r * Math.cos(a), -0.072],
                [0.002, 0.008, 0.002]).rotation.z = -a;
        }
        trim(g, m.amber, 0.0015, [[x, 0.719, -0.07], [x - 0.66 * r, 0.705, -0.07]]);
    }
    block(g, m.black, [0.388, 0.73, -0.128], [0.322, 0.1, 0.069], 0.016);
    block(g, m.chrome, [0.388, 0.754, -0.089], [0.061, 0.009, 0.011], 0.004);
    block(g, m.black, [0, 0.472, 0.141], [0.186, 0.104, 0.831], 0.024);
    block(g, m.alloy, [0, 0.522, 0.113], [0.124, 0.007, 0.124], 0.003);
    for (let i = 0; i < 5; i++) {
        disc(g, m.vinyl, [0, 0.529 + i * 0.009, 0.113], 0.055 - 0.008 * i, 0.009).rotation.x = 0;
    }
    trim(g, m.chrome, 0.007, [[0, 0.565, 0.113], [0, 0.676, 0.143]]);
    oval(g, m.black, [0, 0.678, 0.143], [0.024, 0.022, 0.024]);
    trim(g, m.black, 0.009, [[0, 1.145, -0.126], [0, 1.076, -0.09]]);
    block(g, m.black, [0, 1.069, -0.088], [0.213, 0.062, 0.035], 0.013);
    block(g, m.alloy, [0, 1.069, -0.069], [0.201, 0.049, 0.006], 0.003);
}

function steeringWheel(g: Group, m: Finishes) {
    const column = new Group();
    column.position.set(-0.335, 0.763, 0.059);
    column.rotation.x = -0.38;
    g.add(column);
    trim(g, m.black, 0.026, [[-0.335, 0.704, -0.099], [-0.335, 0.763, 0.059]]);
    const wheel = new Group();
    wheel.name = 'Steering wheel';
    ring(wheel, m.wood, [0, 0, 0], 0.168, 0.013);
    ring(wheel, m.chrome, [0, 0, 0.0125], 0.168, 0.0012);
    for (const a of [0.19, Math.PI - 0.19, -Math.PI / 2]) {
        const spoke = (r: number, w: number, z: number): XYZ => [
            r * Math.cos(a) - w * Math.sin(a), r * Math.sin(a) + w * Math.cos(a), z,
        ];
        surface(wheel, m.polished, [
            [spoke(0, -0.027, 0.021), spoke(0, 0.027, 0.021)],
            [spoke(0.166, -0.011, 0), spoke(0.166, 0.011, 0)],
        ]);
    }
    disc(wheel, m.alloy, [0, 0, 0.022], 0.049, 0.019);
    disc(wheel, m.black, [0, 0, 0.035], 0.042, 0.013);
    ring(wheel, m.chrome, [0, 0, 0.042], 0.017, 0.001);
    block(wheel, m.chrome, [0, 0, 0.042], [0.047, 0.003, 0.002]);
    column.add(weld(wheel));
    return wheel;
}

export function interior(g: Group, m: Finishes) {
    rollBar(g, m);
    instruments(g, m);
    block(g, m.black, [0, 0.435, 0.163], [1.199, 0.054, 1.238], 0.021);
    block(g, m.vinyl, [0, 0.791, 1.048], [1.18, 0.038, 0.851], 0.018);
    for (const side of sides) {
        block(g, m.black, [side * 0.597, 0.617, 0.32], [0.073, 0.343, 0.947], 0.031);
        const x = 0.326 * side;
        block(g, m.vinyl, [x, 0.498, 0.27], [0.47, 0.13, 0.48], 0.06);
        block(g, m.vinyl, [x, 0.737, 0.501], [0.474, 0.49, 0.105], 0.05).rotation.x = 0.18;
        block(g, m.vinyl, [x, 0.984, 0.538], [0.259, 0.126, 0.089], 0.049).rotation.x = 0.2;
        for (let i = -3; i <= 3; i++) {
            oval(g, m.black, [x + i * 0.048, 0.767, 0.455], [0.024, 0.191, 0.014]).rotation.x = 0.18;
        }
    }
    return steeringWheel(g, m);
}
