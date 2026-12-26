import type { Group } from 'three';
import { block, disc, oval, ring, sample, sides, surface, trim, type XYZ } from '../car/parts.ts';
import type { Finishes } from './finish.ts';
import { rail } from './dimensions.ts';

// The red marker and the sealed beam share a pressed vertical mounting
// plate. Only the small central lenses light up. The reflectors stay silver.
export function lights(g: Group, m: Finishes, x: number, leading: boolean) {
    block(g, m.alloy, [x, (rail.lampY + rail.markerY) / 2, 0.009], [0.262, rail.markerY - rail.lampY, 0.021]);
    for (const [y, lens] of [[rail.markerY, leading ? m.marker : m.red], [rail.lampY, leading ? m.beam : m.chrome]] as const) {
        disc(g, m.alloy, [x, y, 0.008], 0.131, 0.023);
        disc(g, m.black, [x, y, 0.021], 0.119, 0.009);
        const reflector = [[0.114, 0.025], [0.111, 0.049], [0.103, 0.055], [0.092, 0.055],
            [0.078, 0.028], [0.057, 0.03]];
        surface(g, m.chrome, reflector.map(([r, z]) => sample(32, t => {
            const a = t * 2 * Math.PI;
            return [x + Math.cos(a) * r, y + Math.sin(a) * r, z];
        })));
        disc(g, m.sill, [x, y, 0.029], 0.075, 0.009);
        if (y === rail.markerY) {
            ring(g, m.marker, [x, y, 0.038], 0.069, 0.009);
        } else {
            // The fluting across the clear sealed beam breaks up the
            // reflection of the street even when the lights are off.
            for (let i = -3; i <= 3; i++) {
                const dx = 0.015 * i;
                const r = Math.sqrt(0.061 ** 2 - dx * dx);
                trim(g, m.alloy, 0.002, sample(4, t => {
                    const a = Math.PI * t;
                    return [x + dx, y + r * Math.cos(a), 0.038 + r * 0.431 * Math.sin(a)];
                }));
            }
        }
        oval(g, lens, [x, y, 0.038], [0.061, 0.061, 0.026]);
        for (const s of sides) {
            disc(g, m.iron, [x + s * 0.097, y, 0.055], 0.008, 0.006);
            disc(g, m.iron, [x, y + s * 0.097, 0.055], 0.008, 0.006);
        }
    }
}

function handle(g: Group, m: Finishes, x: number, low: number, top: number) {
    for (const y of [low, top]) block(g, m.sill, [x, y, 0.017], [0.044, 0.041, 0.042]);
    trim(g, m.chrome, 0.012, [[x, low, 0], [x, low, 0.072], [x, low + 0.044, 0.081],
        [x, top - 0.044, 0.081], [x, top, 0.072], [x, top, 0]]);
}

function chains(g: Group, m: Finishes) {
    for (const y of [2.612, 2.283, 1.954]) {
        for (const s of sides) {
            const x = s * 0.467;
            block(g, m.sill, [x, y, 0.028], [0.077, 0.056, 0.059]);
            disc(g, m.chrome, [x + s * 0.022, y, 0.058], 0.009, 0.009);
            ring(g, m.sill, [x, y, 0.069], 0.022, 0.006).rotation.y = Math.PI / 2;
            trim(g, m.iron, 0.012, [[x, y, 0.089], [s * 0.24, y - 0.116, 0.115], [s * 0.024, y - 0.169, 0.131]]);
            block(g, m.sill, [s * 0.022, y - 0.169, 0.13], [0.047, 0.038, 0.03]).rotation.z = s * 0.27;
        }
    }
    // A short vertical keeper joins the two upper chains.
    trim(g, m.sill, 0.01, [[0, 2.444, 0.13], [0.008, 2.305, 0.139], [0, 2.115, 0.13]]);
}

// Three safety springs are hooked back against the right cheek when
// the cab is exposed. The bottom spring hangs from the one above it.
function springs(g: Group, m: Finishes) {
    const runs: XYZ[][] = [
        [[0.565, 1.235, 0.058], [0.704, 1.18, 0.1], [0.949, 1.129, 0.113], [1.38, 1.247, 0.025]],
        [[0.565, 1.308, 0.058], [0.71, 1.326, 0.095], [0.949, 1.406, 0.098], [1.38, 1.708, 0.025]],
        [[0.565, 2.026, 0.058], [0.72, 2.041, 0.077], [0.913, 2.08, 0.095], [1.38, 2.315, 0.025]],
    ];
    for (const nodes of runs) {
        trim(g, m.spring, 0.022, nodes);
        for (const [x, y, z] of [nodes[0], nodes[3]]) {
            block(g, m.sill, [x, y, z - 0.035], [0.049, 0.068, 0.091]);
            disc(g, m.chrome, [x, y, z + 0.018], 0.019, 0.019);
        }
        block(g, m.iron, nodes[2], [0.035, 0.056, 0.055]).rotation.z = 0.37;
    }
    trim(g, m.iron, 0.009, [[0.949, 1.407, 0.103], [0.945, 1.115, 0.124], [0.946, 0.98, 0.082]]);
    for (let i = 0; i < 10; i++) {
        block(g, m.sill, [0.946, 1.369 - 0.039 * i, 0.11], [0.025, 0.015, 0.026]);
    }
}

export function guards(g: Group, m: Finishes) {
    chains(g, m);
    springs(g, m);
    for (const s of sides) handle(g, m, s * 0.455, 2.695, 3.084);
    handle(g, m, -0.471, 1.24, 1.719);
    trim(g, m.sill, 0.013, [[-1.253, 1.939, 0.014], [-1.232, 1.94, 0.066],
        [-1.003, 1.94, 0.06], [-0.921, 1.94, 0.024]]);
    // The pantograph wiper parks against the outside edge of the driver's glass.
    disc(g, m.black, [-1.004, 3.207, 0.029], 0.033, 0.07);
    for (const dx of [0, 0.031]) trim(g, m.iron, 0.009,
        [[-1.016 + dx, 3.207, 0.058], [-1.119 + dx, 2.926, 0.081], [-1.173 + dx, 2.615, 0.06]]);
    block(g, m.black, [-1.173, 2.565, 0.013], [0.012, 0.774, 0.026]).rotation.z = -0.044;
}

// Horizontal ribs (anti-climbers) project under the end door. The
// diamond tread extends from their bowed front edge back to the sill.
export function footplate(g: Group, m: Finishes) {
    const row = (y: number, lip: number) => sample(32, t => {
        const x = 1.158 * (t - 0.5);
        return [x, y, 0.345 - 0.36 * x * x - lip];
    });
    for (let j = 0; j < 3; j++) {
        const y = 0.96 + 0.059 * j;
        surface(g, m.alloy, [row(y, 0.087), row(y, 0.004), row(y + 0.006, 0),
            row(y + 0.021, 0), row(y + 0.027, 0.004), row(y + 0.027, 0.087)]);
        surface(g, m.iron, [row(y + 0.027, 0.061), row(y + 0.059, 0.061)]);
    }
    const top = rail.floor - 0.011;
    const front = row(top, 0.006);
    const back = front.map(([x, y]): XYZ => [x, y, -0.025]);
    block(g, m.alloy, [0, top - 0.008, -rail.recess / 2], [2 * rail.jamb, 0.016, rail.recess]);
    surface(g, m.alloy, [row(top - 0.034, 0.008), row(top - 0.006, 0), front, back]);
    for (const s of sides) {
        block(g, m.iron, [0.489 * s, 1.04, 0.081], [0.154, 0.18, 0.217]);
        for (let i = -8; i < 9; i++) {
            block(g, m.sill, [0.041 * i, top + 0.004, -0.043], [0.009, 0.008, 0.656]).rotation.y = s * 0.192;
        }
    }
}

export function coupler(g: Group, m: Finishes) {
    block(g, m.black, [0, 0.769, -0.223], [0.703, 0.314, 0.65]);
    block(g, m.iron, [0, 0.739, 0.128], [0.397, 0.256, 0.437], 0.021);
    block(g, m.oxide, [0, 0.711, 0.33], [0.348, 0.193, 0.104], 0.022);
    block(g, m.rubber, [0, 0.526, 0.23], [0.372, 0.128, 0.264]);
    block(g, m.black, [0.057, 0.747, 0.383], [0.161, 0.137, 0.018]);
    // Offset jaws, air ports and electrical contact block below.
    block(g, m.oxide, [-0.12, 0.804, 0.3], [0.219, 0.119, 0.143], 0.029);
    block(g, m.iron, [-0.108, 0.815, 0.36], [0.136, 0.081, 0.075]).rotation.z = -0.43;
    block(g, m.sill, [0.151, 0.79, 0.36], [0.046, 0.122, 0.081]);
    block(g, m.iron, [0, 0.521, 0.369], [0.406, 0.138, 0.027]);
    for (const s of sides) {
        disc(g, m.sill, [s * 0.112, 0.642, 0.38], 0.04, 0.036);
        disc(g, m.black, [s * 0.112, 0.642, 0.399], 0.028, 0.009);
        trim(g, m.rubber, 0.027, [[s * 0.51, 0.883, -0.032], [s * 0.454, 0.511, -0.085],
            [s * 0.274, 0.472, -0.049], [s * 0.143, 0.641, 0.214]]);
        block(g, m.iron, [s * 0.937, 0.88, -0.249], [0.841, 0.119, 0.296]);
    }
    for (let i = -4; i <= 4; i++) disc(g, m.oxide, [i * 0.039, 0.53, 0.388], 0.01, 0.011);
    for (const x of [-1.128, -0.956]) block(g, m.iron, [x, 0.833, -0.06], [0.028, 0.27, 0.046]);
    block(g, m.iron, [-1.042, 0.698, -0.06], [0.203, 0.036, 0.046]);
}
