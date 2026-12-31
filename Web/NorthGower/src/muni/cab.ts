import type { Group, Material } from 'three';
import { block, disc, ring, sample, sides, surface, trim, type XYZ } from '../car/parts.ts';
import { type Carbody, doorClearance, faceDepth, sideWidth } from './dimensions.ts';
import { coupler } from './equipment.ts';
import type { Finishes } from './finish.ts';

function shell(g: Group, m: Finishes, c: Carbody) {
    const old = c.id === 'boeing', modern = c.id === 'siemens';
    const half = old ? 0.879 : modern ? 0.733 : 0.785;
    const top = old ? 3.412 : modern ? 3.381 : 3.284;
    const waist = old ? c.band.top : modern ? 1.333 : 1.49;
    const crown = (x: number) => {
        const t = x / half;
        return top - (old ? 0.062 : modern ? 0.096 : 0.014) * t * t - (modern ? 0.073 : 0.046) * t ** 10;
    };
    // The face of the Siemens fans out towards the red brow. Use the
    // same section for the mask, side glass, signs, lighting and wiper.
    const point = (x: number, y: number, lift = 0): XYZ => {
        const flare = modern ? 0.126 * Math.max(0, y - waist) / (top - waist) : 0;
        const u = x * (1 + flare);
        return [u, y, -faceDepth(c, u, y) - lift];
    };
    type Profile = number | ((x: number) => number);
    function face(material: Material, bottom: Profile, ceiling: Profile, width = 2 * half, x = 0, lift = 0) {
        const row = (y: Profile) => sample(24, t => {
            const u = x + (0.5 - t) * width;
            return point(u, typeof y === 'number' ? y : y(u), lift);
        });
        surface(g, material, [row(ceiling), row(bottom)]);
    }
    const sill = old ? 0.546 : modern ? 0.766 : c.band.bottom;
    const fascia = modern ? m.mask : m.skin;
    const arch = modern ? 0.117 : old ? 0.078 : 0.048;
    const lintel = old ? 2.779 : modern ? 2.646 : 2.716;
    const band = c.band;
    if (old) {
        face(m.skin, sill, band.bottom);
        face(m.belt, band.bottom, 1.191);
        face(m.stripe, 1.191, 1.235);
        face(m.belt, 1.235, waist);
    } else if (modern) {
        face(m.mask, sill, 0.956);
        face(m.mask, 0.956, 1.227);
        face(m.mask, 1.227, waist);
    } else {
        face(m.belt, sill, band.top);
        face(m.skin, band.top, 1.092);
        face(m.mask, 1.092, waist);
    }
    face(fascia, waist, waist + 0.046);
    face(m.seal, waist + 0.046, waist + 0.091);
    const tint = (x: number) => lintel + 0.032 * (1 - (x / half) ** 2);
    if (modern) {
        const reveal = (x: number) => waist + 0.098 + 0.123 * Math.pow(Math.abs(x / half), 0.57);
        face(m.mask, waist + 0.091, reveal);
        face(m.glass, reveal, tint);
        trim(g, m.seal, 0.017, sample(20, t => {
            const x = half * (1 - 2 * t);
            return point(x, reveal(x), 0.006);
        }));
    } else face(m.glass, waist + 0.091, tint);
    face(m.mask, tint, x => crown(x) - arch);
    const archLine = (inset: number) => sample(32, t => {
        const x = half * (1 - t * 2);
        return point(x, crown(x) - inset, 0.008);
    });
    surface(g, modern ? m.belt : fascia, [archLine(0), archLine(arch + 0.011)]);
    trim(g, m.seal, 0.024, archLine(arch + 0.004));
    const display = old ? 0.306 : modern ? 0.217 : 0.251;
    const base = old ? 2.837 : modern ? 2.761 : 2.825;
    face(m.sign, base, base + display, half * (old ? 1.697 : 1.649), 0, 0.022);
    const width = sideWidth(c, c.cab);
    // The Boeing has almost flat sides up to the roll box. The much
    // narrower Breda and Siemens windshields are framed by swept cheeks.
    for (const s of sides) {
        const edge = s * half;
        const corner = (t: number, y: number, lift = 0): XYZ => {
            const [edgeX, , z] = point(half, y);
            const bulge = modern ? 0.141 : old ? 0.087 : 0.029;
            const x = edgeX + (width - edgeX) * (t + bulge * Math.sin(t * Math.PI));
            return [s * (x + lift), y, z - (c.cab + z) * t - lift * 0.36];
        };
        const row = (y: number, from = 0, to = 1, tilt = 0, lift = 0) => sample(8, u => {
            const t = from + u * (to - from);
            return corner(t, y + tilt * t, lift);
        });
        function coat(material: Material, bottom: number, ceiling: number) {
            surface(g, material, [row(ceiling), row(bottom)]);
        }
        const sideBase = old ? 1.677 : modern ? waist : 1.553;
        const tilt = old ? 0 : modern ? 0.197 : 0.112;
        const sideTop = old ? 2.872 : modern ? 2.745 : 2.976;
        const a = old ? 0.112 : modern ? 0.165 : 0.126;
        const b = old && s > 0 ? 0.811 : modern ? 0.982 : 0.951;
        if (old) {
            coat(m.skin, sill, band.bottom);
            coat(m.belt, band.bottom, 1.191);
            coat(m.stripe, 1.191, 1.235);
            coat(m.belt, 1.235, waist);
            coat(m.skin, waist, sideBase);
        } else if (modern) {
            const cut = (y: number, t: number) => row(y, t, 1);
            surface(g, m.skin, [cut(band.bottom, 0.031), cut(0.752, 0.468), cut(0.557, 0.668),
                cut(0.391, 0.501), cut(0.293, 0.643)]);
            surface(g, m.iron, [row(0.839, 0, 0.626, 0, -0.065), row(0.514, 0.06, 0.778, 0, -0.084)]);
            coat(m.belt, band.bottom, 0.956);
            coat(m.belt, 0.956, band.top);
            surface(g, m.belt, [row(sideBase, 0, a), row(1.227, 0, 0.376), row(band.top, 0, 0.579)]);
            surface(g, m.skin, [row(sideBase, a), row(1.227, 0.376), row(band.top, 0.579)]);
        } else {
            coat(m.belt, sill, band.top);
            coat(m.skin, band.top, waist);
            coat(m.skin, waist, sideBase);
            surface(g, m.skirt, [row(sill, 0.385), row(0.246, 0.698)]);
        }
        const bottom = (t: number, u: number) => row(sideBase, t, u, tilt);
        const upper = (t: number, u: number) => row(sideTop, t, u);
        if (modern) {
            surface(g, m.belt, [bottom(0, a), row(sideBase, 0, a)]);
            surface(g, m.skin, [bottom(a, 1), row(sideBase, a)]);
        } else if (tilt) surface(g, m.skin, [bottom(0, 1), row(sideBase)]);
        surface(g, modern ? m.belt : m.skin, [upper(0, a), bottom(0, a)]);
        surface(g, modern ? m.mask : m.skin, [upper(b, 1), bottom(b, 1)]);
        surface(g, m.glass, [upper(a, b), bottom(a, b)]);
        const seam = modern ? a : 0;
        surface(g, m.skin, [row(3.119, seam), upper(seam, 1)]);
        if (modern) surface(g, m.belt, [row(3.119, 0, a), upper(0, a)]);
        // Window gaskets have rounded corners, including the small
        // quarter light ahead of the Boeing's first pair of doors.
        const low = (t: number) => sideBase + t * tilt;
        const gasket = [[a, low(a) + 0.09], [a, sideTop - 0.071], [a + 0.05, sideTop],
            [b - 0.05, sideTop], [b, sideTop - 0.071], [b, low(b) + 0.09],
            [b - 0.06, low(b)], [a + 0.06, low(a)]];
        const perimeter = gasket.flatMap(([t, y], i) => {
            const [v, h] = gasket[(i + 1) % gasket.length];
            return sample(5, k => corner(t + (v - t) * k, y + (h - y) * k, 0.002)).slice(0, -1);
        });
        trim(g, m.seal, modern ? 0.025 : 0.029, perimeter, true);
        if (!old) {
            trim(g, m.seal, 0.021, [corner(0.68, low(0.68)), corner(0.68, sideTop)]);
            if (modern) {
                trim(g, m.seal, 0.028, row(1.749, a, b, 0.079));
                surface(g, m.operator, [row(1.221, 0.609, 0.943, 0.083, 0.034),
                    row(1.155, 0.609, 0.943, 0.083, 0.034)].map(points => s < 0 ? points : points.reverse()));
            }
            for (let i = 0; i < 3; i++) {
                const t = modern ? 0.777 : 0.835;
                const p = corner(t, modern ? [0.937, 1.135, 1.415][i] : 0.996 + i * 0.195, 0.015);
                block(g, m.iron, p, [0.075, modern ? 0.087 : 0.108, 0.139], 0.017);
            }
        }
        trim(g, m.seal, 0.037, [point(edge * 0.96, waist + 0.092, 0.009),
            point(edge * 0.969, waist + 0.165, 0.009), point(edge * 0.969, top - arch - 0.246, 0.009),
            point(edge * 0.919, crown(edge * 0.94) - arch, 0.009)]);
        const pillar = (y: number) => sample(3, u => point(edge * (1 - u * 0.049), y, 0.007));
        surface(g, m.mask, [pillar(crown(half) - arch), pillar(waist)]);
        const crest = sample(12, t => {
            const a = Math.PI * t / 2;
            return [s * width * Math.cos(a), 3.119 + ((old ? 3.415 : 3.287) - 3.119) * Math.sin(a), -c.cab];
        });
        const ridge = sample(12, t => point(edge * (1 - t), crown(edge * (1 - t))));
        if (modern) {
            // Carry the red brow over the top corner, blending its edge
            // back into the silver roof instead of ending it at a point.
            const brow = ridge.map((p, i): XYZ => {
                const t = seam * Math.max(0, 1 - i / 4) ** 2;
                return [p[0] + (crest[i][0] - p[0]) * t, p[1] + (crest[i][1] - p[1]) * t,
                    p[2] + (crest[i][2] - p[2]) * t];
            });
            surface(g, m.belt, [ridge.slice(0, 5), brow.slice(0, 5)]);
            surface(g, m.skin, [brow, crest]);
        } else surface(g, m.skin, [ridge, crest]);
        const fillet = (t: number): XYZ => [
            ridge[0][0] * (1 - t) + crest[0][0] * t, ridge[0][1] * (1 - t) + crest[0][1] * t,
            ridge[0][2] * (1 - t) + crest[0][2] * t,
        ];
        const roofStrip = (material: Material, a: number, b: number) =>
            surface(g, material, [row(3.119, a, b), sample(8, t => fillet(a + (b - a) * t))]);
        if (old) {
            roofStrip(m.skin, 0, 0.105);
            roofStrip(m.iron, 0.105, 0.804);
            roofStrip(m.skin, 0.804, 1);
        } else roofStrip(m.skin, seam, 1);
        if (modern) roofStrip(m.belt, 0, seam);
        if (old) {
            for (let i = 0; i < 3; i++) {
                const a = 0.338 + i * 0.144;
                surface(g, m.skirt, [row(1.493, a, a + 0.097, 0, 0.014), row(1.281, a, a + 0.097, 0, 0.014)]);
            }
            trim(g, m.steel, 0.021, row(3.098));
        }
    }
    return { face, point };
}

export function cab(g: Group, m: Finishes, c: Carbody, front: boolean) {
    const { face, point } = shell(g, m, c);
    const old = c.id === 'boeing';
    const digital = c.id === 'siemens';
    const mark = front ? m.a : m.b;
    const { head, tail: rear } = c;
    if (old) {
        face(m.belt, 1.179, 1.246, 0.587, 0, 0.006);
        face(m.worm, 1.087, 1.369, 0.524, 0, 0.023);
        face(mark, 1.323, 1.424, 0.364, 0.622, 0.013);
    } else if (digital) {
        face(m.worm, 0.89, 1.081, 0.416, 0, 0.041);
        face(mark, 3.033, 3.154, 0.389, 0, 0.026);
    } else {
        face(m.worm, 1.167, 1.378, 0.421, 0, 0.021);
        face(mark, 1.603, 1.707, 0.435, 0, -0.124);
        block(g, m.seal, [0, 1.652, -c.nose + 0.164], [0.471, 0.134, 0.039]);
        face(m.warning, 0.965, 1.085, 0.635, -0.387, 0.025);
    }
    for (let i = 0; i < 3; i++) {
        const y = (old ? 0.544 : digital ? 0.812 : 0.809) - i * 0.038;
        block(g, c.id === 'breda' ? m.stripe : m.seal, [0, y, -faceDepth(c, 0, y)],
            [old ? 1.773 : 1.539, 0.032, 0.117]);
    }
    for (const s of sides) {
        const lens = (x: number, y: number, r: number, material: Material) => {
            const p = point(x * s, y, 0.031);
            disc(g, m.seal, p, r + 0.022, 0.048);
            ring(g, old ? m.bright : m.steel, point(x * s, y, 0.054), r + 0.011, old ? 0.013 : 0.008);
            disc(g, material, point(x * s, y, 0.055), r, 0.006);
            if (old) {
                ring(g, m.steel, point(x * s, y, 0.059), r - 0.009, 0.005);
                for (let i = -4; i <= 4; i++) {
                    const u = i * r / 5;
                    const h = Math.sqrt(r ** 2 - u ** 2) * 0.783;
                    block(g, m.bright, point(x * s + u, y, 0.062), [0.003, 2 * h, 0.004]);
                }
            }
        };
        if (old) {
            lens(head.x, head.y, 0.105, front ? m.beam : m.steel);
            lens(rear.x, rear.y, 0.105, front ? m.stripe : m.red);
        } else if (digital) {
            const l = front ? head : rear;
            const bank = (y: number, taper: number) => sample(8, t => point(s * (0.367 + t * 0.351 - taper), y, 0.028));
            surface(g, m.rubber, [bank(1.273, 0), bank(0.931, 0.033)]);
            trim(g, m.iron, 0.011, bank(1.263, 0));
            trim(g, m.iron, 0.012, bank(0.944, 0.033));
            for (const y of [1.002, 1.211]) trim(g, m.steel, 0.007, bank(y, 0.009));
            for (let i = -2; i <= 2; i++) {
                for (const dy of [-0.017, 0.017]) {
                    block(g, front ? m.beam : m.red, point(s * (l.x + i * 0.048), l.y + dy, 0.054), [0.031, 0.024, 0.014]);
                }
            }
            face(front ? m.tube : m.red, 2.795, 2.945, 0.033, s * 0.713, 0.021);
        } else {
            if (front) {
                for (let i = -4; i <= 4; i++) {
                    block(g, m.beam, point(s * (head.x + 0.021 * i), head.y, 0.068), [0.007, 0.083, 0.006]);
                }
                disc(g, m.beam, point(s * head.x, head.y, 0.069), 0.021, 0.006);
            }
            lens(rear.x, rear.y, 0.047, front ? m.stripe : m.red);
            lens(0.636, rear.y, 0.044, m.amber);
            block(g, m.steel, point(s * head.x, head.y, 0.03), [0.247, 0.127, 0.042], 0.021);
            block(g, front ? m.beam : m.rubber, point(s * head.x, head.y, 0.056), [0.215, 0.099, 0.017], 0.015);
        }
        if (old || s > 0) {
            const start = old ? 0.343 * s + 0.019 : digital ? -0.097 : 0.173;
            const to = start + (digital ? -0.463 : old ? 0.375 : 0.427);
            const y = old ? 1.594 : digital ? 1.351 : 1.516;
            disc(g, m.iron, point(start, y, 0.062), 0.034, 0.074);
            trim(g, old ? m.steel : m.seal, 0.013, [point(start, y, 0.087), point(to, y + 0.68, 0.074)]);
            trim(g, m.seal, 0.016, [point(to - (old ? 0.181 : 0), y + 0.265, 0.058), point(to + (old ? 0.117 : 0), 2.493, 0.052)]);
        }
        if (!digital) {
            // A right-hand cab has a double door. Run the support over
            // the moving leaf and drop the mirror outside its glazing.
            const z = -c.cab + (old ? 0.078 : -0.137);
            const mount = sideWidth(c, -z);
            const x = s > 0 ? c.width / 2 + doorClearance(c, true) + (old ? 0.067 : 0.148)
                : c.width / 2 + (old ? 0.026 : 0.141);
            trim(g, m.iron, 0.019, [[s * (mount - 0.106), 3.028, z], [s * (x - 0.093), 3.02, z],
                [s * x, 2.978, z], [s * x, 2.694, z], [s * x, 2.398, z]]);
            const mirror = block(g, m.seal, [s * x, 2.368, z], [0.162, old ? 0.165 : 0.287, 0.072], 0.029);
            mirror.rotation.y = s * 0.302;
            block(g, m.bright, [s * x, 2.368, z + 0.035], [0.143, old ? 0.145 : 0.256, 0.021]).rotation.y = mirror.rotation.y;
        }
    }
    coupler(g, m, c);
    const depth = c.nose - c.cab;
    block(g, m.iron, [0, 0.846, -c.cab - depth / 2], [1.361, 0.143, depth - 0.332]);
    // Close the anticlimber behind the coupler and leave room for the
    // central socket and flexible brake hoses underneath the cab.
    block(g, m.seal, [0, 0.554, -c.cab - depth / 2 + 0.13], [1.392, 0.337, depth + 0.023]);
    block(g, m.iron, [0, 0.401, -c.cab + 0.18], [1.392, 0.263, 0.899]);
    const desk = c.nose - 0.412;
    block(g, m.seal, [0, 1.333, -desk], [1.405, 0.155, 0.641], 0.043);
    // The fascia and the gauges share a slope. Keeping the entire
    // backing behind this plane prevents it cutting across the dials.
    const slope = Math.PI / 4;
    const dash = block(g, m.rubber, [0, 1.526, -desk - 0.037], [1.051, 0.329, 0.089], 0.027);
    dash.rotation.x = -slope;
    const cluster = (v: number): XYZ[] => sides.map(s => [s * 0.473, 1.564 + v, -desk - v]);
    surface(g, m.desk, [cluster(0.091), cluster(-0.091)]);
    for (const s of sides) {
        for (let i = 0; i < 3; i++) {
            for (let j = 0; j < 2; j++) {
                const key = i === 1 && !j ? m.amber : i ? m.steel : m.rubber;
                const x = s * (0.574 + j * 0.073);
                block(g, key, [x, 1.433, -desk - 0.143 + i * 0.082], [0.056, 0.047, 0.054], 0.009);
            }
        }
    }
    block(g, m.rubber, [0.562, 1.422, -desk + 0.192], [0.194, 0.03, 0.207], 0.012);
    trim(g, m.steel, 0.016, [[0.558, 1.422, -desk + 0.188], [0.559, 1.591, -desk + 0.104]]);
    block(g, m.seal, [0.564, 1.599, -desk + 0.107], [0.173, 0.057, 0.065], 0.025);
    const driver = c.nose - 1.702;
    block(g, m.iron, [0, 0.898, -driver], [0.426, 0.099, 0.466], 0.033);
    block(g, m.steel, [0, 1.092, -driver], [0.221, 0.315, 0.223], 0.03);
    // A low partition separates the driver's seat from the street steps.
    for (const s of sides) {
        const z = -driver + 0.405;
        block(g, m.liner, [s * 0.433, 1.224, z - 0.398], [0.044, 0.726, 0.811]);
        block(g, m.glass, [s * 0.433, 1.993, z - 0.398], [0.018, 0.815, 0.811]);
        trim(g, m.steel, 0.021, [[s * 0.433, 0.852, z], [s * 0.433, 2.383, z],
            [s * 0.433, 2.405, z - 0.041], [s * 0.433, 2.405, z - 0.811]]);
    }
    block(g, m.iron, [0, 1.226, -driver + 0.389], [0.861, 0.732, 0.037]);
    block(g, m.seal, [0, 1.304, -driver], [0.54, 0.146, 0.523], 0.065);
    block(g, m.seal, [0, 1.642, -driver + 0.222], [0.542, 0.747, 0.109], 0.046);
}
