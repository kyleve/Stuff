import { Group } from 'three';
import { deck, flank } from './body.ts';
import { block, disc, oval, ring, sample, sides, surface, trim, weld, type Finishes, type XYZ } from './parts.ts';

function headlight(m: Finishes) {
    const lamp = new Group();
    oval(lamp, m.paint, [0, 0, 0.037], [0.135, 0.132, 0.136]);
    disc(lamp, m.black, [0, 0, -0.067], 0.115, 0.082);
    ring(lamp, m.chrome, [0, 0, -0.108], 0.098, 0.01);
    oval(lamp, m.beam, [0, 0, -0.109], [0.09, 0.09, 0.018]);
    return weld(lamp);
}

export function frontDetails(g: Group, m: Finishes) {
    const rollover = sides.map(side => {
        const socket = sample(39, t => {
            const a = t * Math.PI * 2;
            return deck(side * (0.513 + Math.cos(a) * 0.14 * (1 + 0.15 * Math.sin(a))),
                -1.722 + Math.sin(a) * 0.221, 0.003);
        });
        trim(g, m.seam, 0.004, socket.slice(0, -1), true);
        const pivot = new Group();
        pivot.position.set(...deck(side * 0.516, -1.71, -0.05));
        const lamp = headlight(m);
        lamp.position.y = 0.11;
        pivot.add(lamp);
        return { side, pivot };
    });
    const bumper: XYZ[] = [
        [-0.714, 0.451, -1.868], [-0.713, 0.45, -1.967], [-0.652, 0.441, -2.076],
        [-0.52, 0.439, -2.123], [-0.26, 0.432, -2.158], [0, 0.433, -2.176],
        [0.26, 0.432, -2.158], [0.52, 0.439, -2.123], [0.652, 0.441, -2.076],
        [0.713, 0.45, -1.967], [0.714, 0.451, -1.868],
    ];
    trim(g, m.chrome, 0.026, bumper);
    block(g, m.black, [0, 0.344, -2.133], [0.896, 0.147, 0.061], 0.028);
    for (let i = 0; i < 6; i++) {
        block(g, m.vinyl, [0, 0.281 + 0.021 * i, -2.165], [0.846, 0.005, 0.007]);
    }
    trim(g, m.paint, 0.022, [[-0.591, 0.345, -2.056], [-0.402, 0.255, -2.115],
        [0, 0.241, -2.131], [0.402, 0.255, -2.115], [0.591, 0.345, -2.056]]);
    for (const side of sides) {
        block(g, m.black, [side * 0.402, 0.361, -2.169], [0.04, 0.144, 0.06], 0.014).rotation.x = -0.19;
        const pos: XYZ = [side * 0.542, 0.354, -2.107];
        disc(g, m.black, pos, 0.077, 0.05);
        ring(g, m.chrome, [pos[0], pos[1], -2.131], 0.067, 0.006);
        oval(g, m.amber, [pos[0], pos[1], -2.131], [0.06, 0.06, 0.016]);
        const signal = sample(14, t => flank(side, 0.472, -2.089 + 0.214 * t, 0.007));
        surface(g, m.amber, [signal, sample(14, t => flank(side, 0.475 + 0.056 * Math.sin(t * Math.PI),
            -2.089 + 0.214 * t, 0.008))]);
        // Twin air inlets cut into the nose, ahead of the bonnet seam.
        const lip = sample(20, t => deck(side * (0.027 + t * 0.252), -1.914 - 0.016 * Math.sin(t * Math.PI), 0.021));
        surface(g, m.black, [lip, lip.map(([x, , z]) => deck(x, z - 0.047, 0.005))]);
        surface(g, m.paint, [lip, lip.map(([x, , z]) => deck(x, z + 0.1, 0.002))]);
        trim(g, m.paint, 0.005, lip);
        for (let i = 0; i < 14; i++) {
            const x = side * (0.061 + 0.025 * i);
            trim(g, m.black, 0.004, sample(4, t => deck(x, -0.609 + 0.045 * t, 0.003)));
        }
    }
    ring(g, m.chrome, deck(0, -1.849, 0.012), 0.052, 0.0045).rotation.x = -1.28;
    trim(g, m.chrome, 0.006, [
        deck(-0.08, -1.855, 0.018), deck(0.009, -1.839, 0.018),
        deck(-0.007, -1.858, 0.018), deck(0.08, -1.844, 0.018),
    ]);
    return rollover;
}
