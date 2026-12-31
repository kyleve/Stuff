import type { Group, Material } from 'three';
import { doorLeaf } from '../car/doors.ts';
import { block, disc, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { tram } from './dimensions.ts';
import type { Finishes } from './finish.ts';

const { sill, skirt, lintel, floor } = tram;
const half = tram.width / 2;
type Module = 'cab' | 'suspended' | 'centre';

function panel(g: Group, m: Material, x: number, y: number, d: number, width: number, height: number) {
    const z = Math.sign(x) * width / 2;
    const row = (v: number): XYZ[] => [[x, v, -d + z], [x, v, -d - z]];
    surface(g, m, [row(y + height / 2), row(y - height / 2)]);
}

function doorSpan(opening: typeof tram.single) {
    // Add the rubber seal and overlap of each leaf to the clear opening.
    return opening.clear + 0.115 * opening.leaves;
}

function doors(g: Group, m: Finishes, s: number, opening: typeof tram.single, curb: number) {
    const { centre, leaves: count } = opening;
    const width = doorSpan(opening) / count;
    const start = centre - count * width / 2;
    const x = s * half;
    const upper = 2.55;
    const step = 0.279;
    const inset = (upper + step) / 2;
    block(g, m.black, [x, 0.207, -centre], [0.045, 0.144, count * width]);
    block(g, m.rail, [s * 1.229, 0.278, -centre], [0.024, 0.021, count * width - 0.05]);
    block(g, m.surround, [x, 2.61, -centre], [0.048, 0.12, count * width]);
    for (let i = 0; i < count; i++) {
        // Both end doors run back along their own saloon. Double
        // leaves part in opposite directions, clear of the accordion.
        const direction = i ? -1 : 1;
        const leaf = s === curb ? doorLeaf(g, s * 0.121, direction * opening.clear / count) : g;
        const d = start + (i + 0.5) * width;
        const border = 0.03, glazing = width - 0.26;
        for (const edge of sides) {
            block(leaf, m.black, [x, inset, -d + edge * (width - border) / 2], [0.057, upper - step, border]);
            block(leaf, m.blue, [x, inset, -d + edge * (glazing + 0.096) / 2], [0.074, upper - step, 0.1]);
            block(leaf, m.surround, [x, 1.505, -d + edge * (glazing - 0.024) / 2], [0.039, 1.769, 0.028]);
        }
        block(leaf, m.blue, [x, 0.455, -d], [0.072, 0.352, glazing]);
        block(leaf, m.blue, [x, 2.47, -d], [0.072, 0.16, glazing]);
        panel(leaf, m.glass, s * 1.221, 1.51, d, glazing - 0.045, 1.771);
        block(leaf, m.black, [s * 1.215, 0.992, -d], [0.045, 0.038, glazing]);
        const latch = d + (i === 0 ? 1 : -1) * (width / 2 - 0.109);
        disc(leaf, m.black, [s * 1.235, 1.313, -latch], 0.059, 0.021).rotation.set(0, 0, Math.PI / 2);
        disc(leaf, m.rail, [s * 1.249, 1.313, -latch], 0.042, 0.013).rotation.set(0, 0, Math.PI / 2);
        disc(leaf, m.metal, [s * 1.257, 1.313, -latch], 0.024, 0.009).rotation.set(0, 0, Math.PI / 2);
    }
    for (const side of sides) {
        const z = -centre + side * (count * width / 2 + 0.145);
        trim(g, m.rail, 0.019, [[s * 1.064, 0.38, z], [s * 0.921, 1.02, z],
            [s * 0.921, 1.905, z], [s * 1.064, 2.53, z]]);
    }
}

function jamb(g: Group, m: Finishes, s: number, start: number, end: number) {
    const centre = -(start + end) / 2;
    const width = end - start;
    const x = s * (half - 0.043);
    block(g, m.blue, [x, (skirt + 0.135) / 2, centre], [0.086, skirt - 0.135, width]);
    block(g, m.white, [x, (sill + skirt) / 2, centre], [0.086, sill - skirt, width]);
    block(g, m.surround, [x, (lintel + sill) / 2, centre], [0.086, lintel - sill, width]);
    if (width > 0.3) {
        panel(g, m.access, s * 1.207, 0.93, -centre, 0.183, 0.183);
        block(g, m.amber, [s * 1.208, 1.95, centre], [0.02, 0.134, 0.023]);
    }
}

function glazing(g: Group, m: Finishes, s: number, a: number, b: number, kind: Module) {
    const d = (a + b) / 2, length = b - a;
    const side = s * (half - 0.042);
    block(g, m.blue, [side, (skirt + 0.135) / 2, -d], [0.084, skirt - 0.135, length]);
    block(g, m.white, [side, (sill + skirt) / 2, -d], [0.084, sill - skirt, length]);
    block(g, m.surround, [side, sill + 0.046, -d], [0.084, 0.092, length]);
    block(g, m.surround, [side, lintel - 0.051, -d], [0.084, 0.102, length]);
    for (const depth of [a + 0.058, d, b - 0.058]) {
        block(g, m.surround, [side, 1.9, -depth], [0.084, 1.34, depth === d ? 0.053 : 0.116]);
    }
    panel(g, m.glass, s * 1.194, 1.9, d, length - 0.203, 1.344);
    // The window band is black outside, pale around the inside of
    // each opening. The two jambs catch the saloon light after dark.
    for (const depth of [a + 0.064, b - 0.064]) {
        block(g, m.liner, [s * 1.084, 1.904, -depth], [0.057, 1.393, 0.137]);
    }
    block(g, m.liner, [s * 1.066, 1.179, -d], [0.109, 0.093, length]);
    block(g, m.tube, [s * 0.956, 2.517, -d], [0.096, 0.047, length - 0.08]);
    const detail = s * 1.209;
    block(g, m.amber, [detail, 0.995, -d], [0.022, 0.046, 0.103]);
    for (const edge of sides) {
        const z = -d + edge * (length / 2 - 0.105);
        block(g, m.amber, [detail, 1.952, z], [0.022, 0.132, 0.026]);
        block(g, m.iron, [s * 1.202, 0.435, z], [0.006, 0.544, 0.009]);
    }
    if (kind === 'suspended') {
        const display = d - 0.71 * s;
        block(g, m.black, [s * 1.104, 2.385, -display], [0.097, 0.271, 1.311]);
        panel(g, m.sideSign, s * 1.162, 2.384, display, 1.233, 0.178);
    } else {
        block(g, m.iron, [s * 1.205, 0.395, -d], [0.012, 0.517, 2.698]);
        block(g, m.blue, [s * 1.215, 0.364, -d], [0.017, 0.443, 2.642]);
        for (const edge of sides) {
            const latch = -d + edge * 0.944;
            block(g, m.metal, [s * 1.226, 0.6, latch], [0.012, 0.024, 0.145]);
            block(g, m.white, [s * 1.204, 0.95, latch], [0.016, 0.282, 0.234], 0.007);
            block(g, m.metal, [s * 1.215, 1.037, latch], [0.012, 0.021, 0.084]);
        }
        if (kind === 'cab') {
            panel(g, m.operator, detail, 0.859, d, 0.624, 0.214);
            panel(g, m.fleet, s * 1.23, 0.343, d, 0.367, 0.138);
            panel(g, m.inverse, detail, 0.64, tram.cab + 0.304, 0.313, 0.108);
        }
    }
}

function roof(g: Group, m: Finishes, start: number, end: number, kind: Module) {
    const length = end - start;
    const d = (end + start) / 2;
    for (const s of sides) {
        // The valance rolls over the equipment trays at the roofline.
        const profile = [[half, lintel], [half, 3.046], [1.186, 3.201], [1.101, 3.352],
            [0.953, tram.height], [0.89, tram.height], [0.881, 3.162]];
        surface(g, m.white, profile.map(([x, y]) => [[s * x, y, -start], [s * x, y, -end]]));
        const stroke = (points: [number, number][]) => surface(g, m.blue, points.map(([depth, height]) =>
            [[s * 1.205, height, -depth], [s * 1.205, height + 0.106, -depth]]));
        if (kind === 'cab') {
            stroke([[start, 2.845], [end - 1.324, 2.845], [end - 1.144, 2.685]]);
            stroke([[end - 1.182, 2.999], [end - 1.005, 2.845], [end - 0.128, 2.845]]);
        } else stroke([[start, 2.845], [end, 2.845]]);
        trim(g, m.iron, 0.006, [[s * 1.2, 3.047, -start], [s * 1.2, 3.047, -end]]);
    }
    block(g, m.iron, [0, 2.934, -d], [2.239, 0.499, length]);
    block(g, m.liner, [0, 2.644, -d], [2.34, 0.097, length]);
    for (const s of sides) block(g, m.tube, [s * 0.635, 2.586, -d], [0.083, 0.027, length - 0.1]);
    block(g, m.metal, [0, 3.236, -d], [1.684, 0.246, length - 0.343], 0.06);
    if (kind === 'cab') {
        // The roof hides much of the running gear at street level.
        // The chase camera can see the fans and cable runs from above.
        for (const sign of sides) {
            const z = -d + sign * 1.017;
            block(g, m.iron, [0, 3.37, z], [1.453, 0.053, 1.594], 0.023);
            const fan = disc(g, m.black, [0, 3.397, z], 0.592, 0.04);
            fan.rotation.x = 0;
            disc(g, m.metal, [0, 3.421, z], 0.116, 0.032).rotation.x = 0;
            for (let i = 0; i < 18; i++) {
                block(g, m.iron, [0, 3.424, z], [1.156, 0.015, 0.022]).rotation.y = i * Math.PI / 18;
            }
            for (const r of [0.308, 0.449, 0.572]) {
                const rim = Array.from({ length: 32 }, (_, i): XYZ => {
                    const t = i * Math.PI / 16;
                    return [r * Math.cos(t), 3.439, z + r * Math.sin(t)];
                });
                trim(g, m.metal, 0.009, rim, true);
            }
        }
        return;
    }
    for (const side of sides) {
        const x = 0.409 * side;
        block(g, m.iron, [x, 3.362, -d], [0.689, 0.032, length - 0.683]);
        for (let i = 0; i < 25; i++) {
            const depth = d + (i / 24 - 0.5) * (length - 0.749);
            block(g, m.metal, [x, 3.385, -depth], [0.68, 0.025, 0.036]);
        }
        trim(g, m.black, 0.026, [[side * 0.805, 3.202, -start], [side * 0.839, 3.401, -d], [side * 0.805, 3.202, -end]]);
    }
}

// Alternate facing seats in the bogie modules. The intermediate
// modules keep the space beside the double doors clear for boarding.
function seats(g: Group, m: Finishes, a: number, b: number, kind: Module) {
    const d = (a + b) / 2;
    for (const s of sides) {
        const paired = kind !== 'suspended' && s > 0;
        for (const sign of sides) {
            for (const row of [0, 1]) {
                const z = -d + sign * (0.371 + row * 0.719);
                const double = paired && (kind === 'centre' || sign === 1);
                const fabric = kind === 'suspended' && s < 0 && sign === 1 ? m.priority : m.seat;
                for (const x of double ? [0.903, 0.477] : [s * 0.88]) {
                    const width = double ? 0.413 : 0.45;
                    block(g, fabric, [x, 0.833, z], [width, 0.106, 0.416]);
                    block(g, m.liner, [x, 1.164, z + sign * 0.187], [width, 0.695, 0.069])
                        .rotation.x = sign * 0.124;
                    block(g, fabric, [x, 1.184, z + sign * 0.153], [width - 0.047, 0.604, 0.055])
                        .rotation.x = sign * 0.124;
                    const grip = z + sign * 0.219;
                    trim(g, m.metal, 0.017, [[x - 0.137, 1.48, grip], [x - 0.09, 1.557, grip],
                        [x + 0.09, 1.557, grip], [x + 0.137, 1.48, grip]]);
                }
            }
        }
        trim(g, m.metal, 0.016, [[s * 0.364, 0.32, -d], [s * 0.364, 2.571, -d]]);
        trim(g, m.metal, 0.017, [[s * 0.39, 2.345, -a], [s * 0.39, 2.345, -b]]);
        block(g, m.liner, [s * 0.857, 0.545, -d], [0.518, 0.487, 2.733]);
    }
}

export function saloon(g: Group, m: Finishes, start: number, end: number, kind: Module, curb: number) {
    roof(g, m, start, end, kind);
    block(g, m.iron, [0, floor - 0.07, -(start + end) / 2], [2.32, 0.14, end - start]);
    const opening = kind === 'cab' ? tram.single : kind === 'suspended' ? tram.double : null;
    const a = kind === 'suspended' ? tram.double.centre + doorSpan(tram.double) / 2 : start;
    const b = kind === 'cab' ? tram.single.centre - doorSpan(tram.single) / 2 : end;
    for (const s of sides) {
        if (opening) {
            doors(g, m, s, opening, curb);
            block(g, m.black, [s * 1.169, 0.299, -opening.centre], [0.078, 0.02, doorSpan(opening)]);
            block(g, m.rail, [s * 1.189, 0.311, -opening.centre], [0.022, 0.006, opening.clear]);
        }
        if (kind === 'suspended') jamb(g, m, s, start, tram.double.centre - doorSpan(tram.double) / 2);
        if (kind === 'cab') jamb(g, m, s, tram.single.centre + doorSpan(tram.single) / 2, end);
        glazing(g, m, s, a, b, kind);
        if (kind === 'cab') block(g, m.black, [s * 1.196, 1.65, -end], [0.013, 2.992, 0.013]);
    }
    seats(g, m, a, b, kind);
    if (kind !== 'suspended') {
        const d = kind === 'centre' ? 0 : tram.truck;
        const halfSpacing = kind === 'centre' ? 1.85 / 2 : 1.8 / 2;
        block(g, m.iron, [0, 0.363, -d], [1.828, 0.521, 2.796]);
        for (const s of sides) {
            for (const axle of sides) {
                const z = -d + axle * halfSpacing;
                disc(g, m.black, [s * tram.gauge / 2, tram.radius, z], tram.radius, 0.132).rotation.set(0, 0, Math.PI / 2);
                disc(g, m.iron, [s * 0.79, tram.radius, z], tram.radius - 0.038, 0.053).rotation.set(0, 0, Math.PI / 2);
            }
        }
    }
}
