import { Color, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { proximity } from './proximity.ts';
import { randomAt } from './random.ts';
import { clearOfBuildingsAndDrives, onDriveway } from './buildings.ts';
import { crossingAt } from './bridges.ts';
import { shore } from './waterways.ts';
import { trees } from './neighbourhood.ts';
import { ditches, pipeInset, type PipeMouth } from './drainage.ts';
import { onStreet } from './margins.ts';
import { bearing, distance, nearestRoad, offset, type Pose } from './roads.ts';
import type { Faces } from './geometry.ts';
import { canvas, canvasMap, type Textures } from './textures.ts';
import { crossing } from './traffic.ts';
import { tiles, type Batch } from './tiles.ts';
import { onWalkway } from './walkways.ts';

function leafTexture() {
    const ctx = canvas(96, 96);
    const shape = new Path2D('M47 94L45 75 23 79 26 70 2 51 9 49 6 33 22 38 26 32 34 46 28 12 39 17 48 2 57 17 68 12 62 46 70 32 74 38 90 33 87 49 94 51 70 70 73 79 51 75 49 94Z');
    ctx.fillStyle = '#63523a';
    ctx.translate(4, 1);
    ctx.fill(shape);
    ctx.translate(-4, -1);
    const veins = ctx.createLinearGradient(18, 28, 71, 80);
    veins.addColorStop(0, '#fff8dc');
    veins.addColorStop(1, '#bfa28a');
    ctx.fillStyle = veins;
    ctx.fill(shape);
    ctx.lineWidth = 1.8;
    ctx.strokeStyle = '#977c68';
    ctx.stroke(new Path2D('M48 78 L48 14 M48 71 L17 43 M48 71 L79 43'));
    return canvasMap(ctx);
}

const colors = [0x938036, 0x877433, 0xb4994b, 0x88462a, 0xb7945f, 0x9f803f, 0x675922].map(c => new Color(c));

// Galvanized corrugations catch direct light at the lip, then fade
// into the bore. The straight tail ends entirely inside the bank.
function pipeEnds(pipes: PipeMouth[], elevation: Elevation, textures: Textures) {
    const steel = new Color(0x898d8b), rolled = new Color(0xb9b7a8), inner = new Color(0x464746);
    const dark = new Color(0x0d0c09);
    return tiles(pipes, 112, (p, batch) => {
        const { heading, y, radius } = p;
        const solid = batch.surface();
        const random = randomAt(p);
        const patina = new Color(0x825438);
        const metal = steel.clone().lerp(patina, 0.11 + random() ** 3 * 0.55);
        const v = (angle: number, r: number, inset: number) => {
            const q = offset(p, heading, Math.cos(angle) * r, inset);
            return new Vector3(q.x, y + Math.sin(angle) * r, q.z);
        };
        for (let i = 0; i < 24; i++) {
            const a = i * Math.PI / 12, b = (i + 1) * Math.PI / 12;
            const ring = (from: number, to: number, r: number, s: number, tint: Color, shade = 1) =>
                solid.quad(v(a, r, from), v(b, r, from), v(b, s, to), v(a, s, to), tint, 1, 1, shade);
            const rim = rolled.clone().lerp(patina, Math.max(0, -Math.sin(a)) * 0.73 + random() * 0.17);
            const bore = radius - 0.009;
            ring(0, 0, radius + 0.007, bore, rim);
            for (let j = 0; j < 10; j++) {
                const d = j * 0.066;
                ring(d, d + 0.033, radius + 0.007, radius, metal, 1.32);
                ring(d + 0.033, d + 0.066, radius, radius + 0.007, metal, 0.59);
                if (j >= 5) continue;
                const tint = inner.clone().lerp(dark, 1 - (1 - j / 5) ** 2);
                ring(d, d + 0.033, bore, bore + 0.007, tint, 1.3);
                ring(d + 0.033, d + 0.066, bore + 0.007, bore, tint, 0.58);
            }
            ring(0.66, pipeInset, radius + 0.007, radius, metal);
            ring(0.33, 0.48, bore, 0, dark);
        }
        const stones = 18 + Math.round(random() * 33);
        const size = 0.056 + random() ** 2 * 0.084;
        for (let i = 0; i < stones; i++) {
            const angle = random() * Math.PI * 2;
            const toe = i % 4 === 0;
            const x = toe ? (random() - 0.5) * 2 * radius : (i % 2 ? -1 : 1) * (radius + 0.024 + 0.25 * random());
            const stone = offset(p, heading, x, toe ? -random() * 0.67 : random() * 1.08 - 0.31);
            if (onDriveway(stone, 0.1) || onWalkway(stone)) continue;
            const level = elevation(stone);
            const r = random() * (toe ? 0.032 : size) + 0.022;
            const tint = new Color(0x958978).multiplyScalar(0.24 + random() * 0.84);
            const top = new Vector3(stone.x + r * 0.14, level + r * 0.61, stone.z);
            const edge = Array.from({ length: 6 }, (_, j) => {
                const yaw = angle + j * Math.PI / 3;
                const q = offset(stone, heading, 1.14 * r * Math.cos(yaw), r * (0.53 + random()) * Math.sin(yaw));
                const base = new Vector3(q.x, level - r * 0.93, q.z);
                const bevel = base.clone().lerp(top, 0.16 + random() * 0.49);
                bevel.y = level + (0.14 + random() * 0.4) * r;
                return { base, bevel };
            });
            for (let j = 0; j < edge.length; j++) {
                const a = edge[j], b = edge[(j + 1) % edge.length];
                solid.quad(a.base, b.base, b.bevel, a.bevel, tint, 1, 1, 0.32);
                solid.quad(a.bevel, b.bevel, top, top, tint);
            }
        }
        for (const side of [-1, 1]) {
            for (let i = 0; i < 6; i++) {
                const tuft = offset(p, heading, side * (0.67 + random() * 0.24), random() * 1.59 - 0.66);
                if (!onDriveway(tuft, 0.26) && !onWalkway(tuft)) grass({ ...tuft, heading }, batch, elevation, textures, 'cut');
            }
        }
    }, mesh => {
        if (mesh.material.map === textures.clover) lightStems(mesh);
    });
}

// A spray represents many stems. Light both sides from above to avoid
// dark, edge-on strips when looking along the ditch.
function lightStems(mesh: ReturnType<Faces['mesh']>) {
    mesh.castShadow = false;
    mesh.material.alphaTest = 0.29;
    mesh.material.alphaToCoverage = true;
    mesh.material.onBeforeCompile = shader => {
        shader.fragmentShader = shader.fragmentShader.replace('#include <normal_fragment_begin>',
            '#include <normal_fragment_begin>\nnormal = normalize(viewMatrix[1].xyz + normal * 0.19);');
    };
}

// Root both ends of each spray on the bank. A single horizontal strip
// would bridge the ditch and float above the exposed end of a culvert.
function grass(p: Pose, batch: Batch, elevation: Elevation, textures: Textures, growth: 'cut' | 'lawn' | 'field') {
    const trimmed = growth === 'cut', wild = growth === 'field';
    const random = randomAt(p);
    const bed = batch.surface(wild ? textures.reeds : textures.clover, true);
    const length = wild ? 0.55 + 0.18 * Math.sin(p.z * 0.37 + p.x * 0.47) + random() * 0.27 :
        trimmed ? 0.134 : 0.164 + 0.191 * random() ** 3.1;
    const width = wild ? 1.74 : trimmed ? 0.33 : 0.67;
    for (let i = 0; i < (trimmed ? 2 : 7); i++) {
        const tuft = offset(p, p.heading, (random() - 0.5) * width * 1.52, (random() - 0.5) * width * 1.36);
        const tint = new Color(wild ? 0xaebb8d : 0xb1c2e0).multiplyScalar(0.78 + random() * 0.53);
        for (let j = 0; j < 3; j++) {
            const angle = p.heading + j * 2.18 + random() * 0.68;
            const span = width * ((wild ? 0.37 : 0.19) + random() * 0.24);
            const rise = length * (0.74 + random() * 0.55);
            const lean = new Vector3(Math.cos(angle) * rise * 0.32, rise, Math.sin(angle) * rise * 0.32);
            const root = (side: number) => {
                const at = offset(tuft, angle, 0.029, span * side);
                return new Vector3(at.x, elevation(at) - 0.23 * rise, at.z);
            };
            const a = root(-0.5), b = root(0.5);
            bed.quad(a, b, b.clone().add(lean), a.clone().add(lean), tint, 1, 1, 0.68);
        }
    }
}

export function verges(textures: Textures, elevation: Elevation, pipes: PipeMouth[]) {
    const maple = leafTexture();
    const nearMouth = proximity(pipes, () => 1);
    const patches: (Pose & ({ growth: 'lawn' | 'field' } | { bank: number }))[] = [];
    for (const line of ditches) {
        for (let i = 1; i < line.length; i++) {
            const a = line[i - 1], b = line[i];
            const heading = bearing(a, b), length = distance(a, b);
            const random = randomAt(a);
            const road = nearestRoad(offset(a, heading, 0, length / 2)).road;
            // The ditches beside the wider rural roads have a second,
            // taller layer of uncut grass along the field side.
            const rural = road.width >= 8;
            for (let d = random() * 0.83; d < length; d += 0.32 + random() ** 2 * 1.84) {
                patches.push({ ...offset(a, heading, (random() - 0.5) * 1.32, d), heading, growth: 'lawn' });
                if (rural) patches.push({ ...offset(a, heading, (random() - 0.5) * 3.42, d), heading, growth: 'field' });
            }
        }
    }
    // Walk the bank, varying the density along the waterline. Water is
    // left of each survey edge. Keep the roots out of deep water.
    for (const { a, b, heading, length } of shore) {
        const random = randomAt(a);
        for (let d = random() * 0.55; d < length; d += 0.24 + random() ** 3 * 1.26) {
            const p = offset(a, heading, -0.79 + random() ** 1.55 * 1.73, d);
            patches.push({ ...p, heading, bank: a.y + (b.y - a.y) * d / length });
        }
    }
    const shoulders = tiles(patches, 149, (p, batch) => {
        if ('bank' in p) {
            const rise = elevation(p) - p.bank;
            if (crossingAt(p) || rise < -0.23 || rise > 0.66) return;
        }
        if (distance(p, crossing) < 32 || onStreet(p, 0.43) || onWalkway(p) || !clearOfBuildingsAndDrives(p)) return;
        if ('growth' in p) {
            if (p.growth === 'field' && (onStreet(p, 3.1) || onDriveway(p, 2.1))) return;
            if (!nearMouth(p).some(m => distance(p, m) < 1.04)) grass(p, batch, elevation, textures, p.growth);
            return;
        }
        const random = randomAt(p);
        const bed = batch.surface(textures.reeds, true);
        const tint = new Color(0x899c61).multiplyScalar(0.81 + random() * 0.6);
        const scale = 0.84 + random() * 0.91;
        for (let i = 0; i < 4; i++) {
            const root = offset(p, p.heading, random() * 0.68 - 0.34, random() * 0.73 - 0.36);
            const half = 0.3 + random() * 0.39;
            const angle = p.heading + i * 0.83 + random() * 0.56;
            const a = offset(root, angle, 0, -half), b = offset(root, angle, 0, half);
            const height = half * (0.28 + random() * 0.69) * scale;
            const ay = elevation(a), by = elevation(b);
            const slope = (random() - 0.5) * height * 0.79;
            const lean = offset({ x: 0, z: 0 }, angle, (random() - 0.5) * height);
            bed.quad(new Vector3(a.x, ay - height * 0.36, a.z), new Vector3(b.x, by - height * 0.36, b.z),
                new Vector3(b.x + lean.x, by + height + slope, b.z + lean.z),
                new Vector3(a.x + lean.x, ay + height - slope, a.z + lean.z), tint, 1, 1, 0.47);
        }
        if (random() < 0.19) {
            const solid = batch.surface();
            const stalk = new Color(0x8b823b), head = new Color(0x4b2b1b);
            for (let i = 0; i < 7; i++) {
                const root = offset(p, random() * 6.28, random() * 0.49);
                const y = elevation(root) - 0.084;
                const a = new Vector3(root.x, y, root.z);
                const b = a.clone().add(new Vector3(random() * 0.25 - 0.13, 0.71 + random() * 0.47, random() * 0.28 - 0.14));
                solid.beam(a, b, 0.007, 0.004, stalk, 3);
                solid.beam(b, b.clone().lerp(a, -0.17), 0.019, 0.016, head, 5);
            }
        }
    }, mesh => {
        if (mesh.material.map === textures.clover || mesh.material.map === textures.reeds) lightStems(mesh);
    });
    const leaves = tiles(trees.filter(t => !t.evergreen), 106, (t, batch) => {
        const random = randomAt(t);
        const bed = batch.surface(maple, true);
        for (let i = 0; i < 4; i++) {
            const drift = offset(t, random() * 6.28, random() * t.radius * 1.38);
            const count = 2 + random() * 9;
            for (let j = 0; j < count; j++) {
                const centre = offset(drift, random() * 6.28, random() * 3.4);
                const angle = random() * 6.28;
                const r = 0.034 + random() * 0.055;
                const corner = (x: number, z: number) => {
                    const v = offset(centre, angle, x, z);
                    return new Vector3(v.x, elevation(v) + 0.006 + random() * 0.008, v.z);
                };
                bed.quad(corner(-r, -r), corner(r, -r), corner(r, r), corner(-r, r),
                    colors[Math.floor(random() * colors.length)]);
            }
        }
    });
    return [shoulders, leaves, pipeEnds(pipes, elevation, textures)];
}
