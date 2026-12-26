import { Group, Mesh, type BufferGeometry } from 'three';
import { block, disc, oval, ring, sample, sides, surface, trim, weld, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { aperture, attach, decal } from './panels.ts';
import { cabDepth, cabSlope, rail } from './dimensions.ts';

function lights(g: Group, m: Finishes, x: number, leading: boolean) {
    block(g, m.sill, [x, 1.75, 0.018], [0.252, 0.31, 0.021]);
    for (const [y, lens] of [[1.89, leading ? m.marker : m.red], [1.61, leading ? m.beam : m.chrome]] as const) {
        disc(g, m.sill, [x, y, 0.018], 0.131, 0.023);
        disc(g, m.black, [x, y, 0.035], 0.112, 0.022);
        ring(g, m.chrome, [x, y, 0.043], 0.107, 0.012);
        ring(g, m.alloy, [x, y, 0.053], 0.095, 0.008);
        oval(g, lens, [x, y, 0.047], [0.087, 0.087, 0.022]);
        for (const side of sides) disc(g, m.iron, [x + side * 0.119, y, 0.032], 0.008, 0.008);
    }
}

function handrail(g: Group, m: Finishes, p: XYZ, y: number) {
    const [x, low, z] = p;
    trim(g, m.chrome, 0.014, [[x, low, z], [x, low, z + 0.072], [x, low + 0.044, z + 0.081],
        [x, y - 0.044, z + 0.081], [x, y, z + 0.072], [x, y, z]]);
}

function guards(g: Group, m: Finishes) {
    // Even the leading cab carries three chains across the recessed door.
    // The safety springs rest on hooks below the destination window.
    for (const y of [2.754, 2.389, 2.023]) {
        for (const s of sides) {
            block(g, m.sill, [s * 0.466, y, 0.029], [0.068, 0.054, 0.062]);
            ring(g, m.chrome, [s * 0.457, y, 0.077], 0.021, 0.006).rotation.y = Math.PI / 2;
        }
        trim(g, m.iron, 0.0105, [[-0.457, y, 0.081], [-0.21, y - 0.114, 0.106], [0, y - 0.169, 0.123],
            [0.21, y - 0.114, 0.106], [0.457, y, 0.081]]);
        ring(g, m.sill, [0, y - 0.161, 0.125], 0.021, 0.005);
    }
    for (const [start, end] of [[1.171, 1.286], [1.245, 1.688], [2.038, 2.338]]) {
        const dy = end - start;
        const nodes: XYZ[] = [[0.57, start, 0.053], [0.847, start + dy * 0.25 - 0.083, 0.109],
            [1.18, start + dy * 0.62 - 0.044, 0.087], [1.412, end, -0.035]];
        trim(g, m.sill, 0.018, nodes);
        for (let i = 0; i < nodes.length; i++) {
            const point = nodes[i];
            if (i === 0 || i === 3) block(g, m.sill, point, [0.063, 0.054, 0.093]);
            else block(g, m.chrome, point, [0.03, 0.053, 0.052]).rotation.z = dy;
        }
    }
}

function coupler(g: Group, m: Finishes) {
    for (let j = 0; j < 4; j++) {
        block(g, m.iron, [0, 1.01 + 0.041 * j, 0.136], [1.067, 0.022, 0.455]);
    }
    for (let i = -10; i <= 10; i++) {
        block(g, m.sill, [i * 0.049, 1.147, 0.139], [0.021, 0.016, 0.433]);
    }
    block(g, m.black, [0, 0.773, -0.215], [0.694, 0.362, 0.65]);
    block(g, m.iron, [0, 0.758, 0.134], [0.37, 0.267, 0.456], 0.024);
    block(g, m.oxide, [0, 0.707, 0.365], [0.412, 0.252, 0.092], 0.022);
    block(g, m.rubber, [0, 0.523, 0.251], [0.394, 0.122, 0.274]);
    block(g, m.black, [0.057, 0.751, 0.414], [0.16, 0.146, 0.012]);
    for (const s of sides) {
        disc(g, m.sill, [s * 0.112, 0.662, 0.404], 0.04, 0.044);
        disc(g, m.black, [s * 0.112, 0.662, 0.429], 0.028, 0.009);
        trim(g, m.rubber, 0.027, [[s * 0.51, 0.883, -0.032], [s * 0.454, 0.511, -0.085],
            [s * 0.274, 0.472, -0.049], [s * 0.143, 0.641, 0.214]]);
    }
    for (let i = 0; i < 9; i++) disc(g, m.oxide, [(i - 4) * 0.039, 0.53, 0.39], 0.01, 0.009);
    for (const x of [-1.128, -0.956]) block(g, m.iron, [x, 0.833, -0.06], [0.028, 0.27, 0.046]);
    block(g, m.iron, [-1.042, 0.698, -0.06], [0.203, 0.036, 0.046]);
}

// Form the pressing and all its fittings together, in end-local space.
// For z' = z + f(x) the inverse transpose subtracts f'(x) * nz from nx.
// Preserving the original split normals keeps the trim edges crisp.
function formCab(face: Group) {
    for (const child of weld(face).children) {
        if (!(child instanceof Mesh)) continue;
        const geometry = child.geometry as BufferGeometry;
        const points = geometry.getAttribute('position');
        const normals = geometry.getAttribute('normal');
        for (let i = 0; i < points.count; i++) {
            const x = points.getX(i);
            points.setZ(i, points.getZ(i) + cabDepth(x) - rail.endWall);
            normals.setX(i, normals.getX(i) - cabSlope(x) * normals.getZ(i));
        }
        geometry.normalizeNormals();
    }
}

// The end door closes into a recess behind the windshield posts. It and
// the coupler stay straight even though the car front wraps around them.
function endDoor(g: Group, m: Finishes) {
    const z = -0.242;
    aperture(g, m, [0, 2.669, z], [0.825, 1.234], [0.616, 0.992], 0.081, m.steel);
    block(g, m.steel, [0, 1.596, z - 0.012], [0.823, 0.914, 0.024]);
    block(g, m.sill, [0, 1.139, z - 0.026], [0.832, 0.026, 0.074]);
    block(g, m.iron, [-0.283, 1.956, z + 0.006], [0.164, 0.022, 0.016]);
    block(g, m.marker, [0.267, 2.071, z + 0.005], [0.147, 0.033, 0.009]);
    for (const y of [1.295, 2.316, 3.072]) block(g, m.chrome, [-0.377, y, z + 0.017], [0.065, 0.072, 0.034]);
}

export function cabEnd(body: Group, m: Finishes, leading: boolean) {
    const face = new Group();
    for (const s of sides) {
        const x = s * 0.85;
        aperture(face, m, [x, 2.659, 0], [0.844, 1.338], [0.708, 1.152], 0.089);
        block(face, m.steel, [x, 1.4685, -0.012], [0.844, 1.043, 0.024]);
        for (const y of [1.36, 1.927]) {
            block(face, m.alloy, [s * 1.08, y, 0.008], [0.381, 0.022, 0.012]);
            block(face, m.sill, [s * 1.074, y - 0.015, 0.004], [0.392, 0.008, 0.007]);
        }
        lights(face, m, s * 0.72, leading);
        handrail(face, m, [s * 0.474, 1.232, 0], 1.582);
        handrail(face, m, [s * 0.474, 2.84, 0], 3.286);
        block(face, m.sill, [s * 0.424, 2.213, -0.14], [0.029, 2.157, 0.28]);
    }
    // The rolled edge laps over the end of the flat window glass.
    surface(face, m.steel, [[3.282, -0.033], [3.293, 0], [rail.eave, 0]].map(([y,z]) =>
        sample(48, f => [-rail.brow * Math.cos(Math.PI * f), y, z])));
    block(face, m.sill, [0, 3.306, -0.153], [0.869, 0.036, 0.264]);
    block(face, m.black, [0, 1.038, -0.063], [0.865, 0.182, 0.11]);
    // The sign sits inside the glazing on the viewer's right at both ends.
    block(face, m.black, [0.85, 2.662, -0.127], [0.741, 1.182, 0.105]);
    decal(face, m.rollsign, [0.85, 2.658, -0.061], 0.707, 1.061);
    // Pantograph wiper, driver's left windscreen as viewed from outside.
    disc(face, m.black, [-0.79, 3.296, 0.022], 0.036, 0.077);
    for (const dx of [0, 0.029]) trim(face, m.iron, 0.009,
        [[-0.79 + dx, 3.296, 0.064], [-0.632 + dx, 2.913, 0.082], [-0.587 + dx, 2.618, 0.077]]);
    block(face, m.black, [-0.587, 2.62, 0.044], [0.022, 0.702, 0.034]).rotation.z = -0.025;
    guards(face, m);
    formCab(face);
    endDoor(face, m);
    coupler(face, m);
    face.rotation.y = leading ? Math.PI : 0;
    face.position.z = leading ? -rail.endWall : rail.endWall;
    attach(body, face);
}
