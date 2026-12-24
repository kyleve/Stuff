import { Color, Vector3, type MeshLambertMaterial } from 'three';
import type { Elevation } from './elevation.ts';
import { gardenStone } from './gardenStone.ts';
import { shadowLayer, viewLayer } from './layers.ts';
import { proximity } from './proximity.ts';
import { randomAt } from './random.ts';
import { clearOfBuildingsAndDrives, onDriveway } from './buildings.ts';
import { crossingAt } from './bridges.ts';
import { shore } from './waterways.ts';
import { trees } from './neighbourhood.ts';
import { grain, pipe, riprap } from './outfall.ts';
import { ditches, type PipeMouth } from './drainage.ts';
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

function pipeEnds(pipes: PipeMouth[], elevation: Elevation, textures: Textures) {
    return tiles(pipes, 68, (p, batch) => {
        const { heading } = p;
        pipe(p, batch.surface(textures.patches));
        riprap(p, batch.surface(textures.rock), elevation);
        const random = randomAt(p);
        for (const side of [-1, 1]) {
            for (let i = 0; i < 6; i++) {
                const tuft = offset(p, heading, side * (0.67 + random() * 0.24), random() * 1.59 - 0.66);
                if (!onDriveway(tuft, 0.26) && !onWalkway(tuft)) grass({ ...tuft, heading }, batch, elevation, textures, 'cut');
            }
        }
    }, material => {
        const stems = material.map === textures.clover;
        const prepare = stems ? lightStems(material) : grain(material, textures);
        // The verge hides these small parts from most of the car's
        // reflections. Keep them in the view and in the sun's depth pass.
        return mesh => {
            mesh.layers.set(viewLayer);
            if (!stems) mesh.layers.enable(shadowLayer);
            prepare?.(mesh);
        };
    });
}

// A spray represents many stems. Light both sides from above to avoid
// dark, edge-on strips when looking along the ditch.
function lightStems(material: MeshLambertMaterial) {
    material.alphaTest = 0.29;
    material.alphaToCoverage = true;
    material.onBeforeCompile = shader => {
        shader.fragmentShader = shader.fragmentShader.replace('#include <normal_fragment_begin>',
            '#include <normal_fragment_begin>\nnormal = normalize(viewMatrix[1].xyz + normal * 0.19);');
    };
    return (mesh: ReturnType<Faces['mesh']>) => { mesh.castShadow = false; };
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
    function plantable(p: typeof patches[number]) {
        if ('bank' in p) {
            const rise = elevation(p) - p.bank;
            if (crossingAt(p) || rise < -0.23 || rise > 0.66) return false;
        }
        const field = 'growth' in p && p.growth === 'field';
        if (distance(p, crossing) < 32 || onStreet(p, field ? 3.1 : 0.43) || onWalkway(p)) return false;
        if (!clearOfBuildingsAndDrives(p, field ? 2.1 : undefined)) return false;
        return !('growth' in p) || !nearMouth(p).some(m => distance(p, m) < 1.04);
    }
    const shoulders = tiles(patches, 149, (p, batch) => {
        if (!plantable(p)) return;
        if ('growth' in p) {
            grass(p, batch, elevation, textures, p.growth);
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
    }, material => {
        if (material.map === textures.clover || material.map === textures.reeds) return lightStems(material);
    });
    const maples = trees.filter(t => !t.evergreen);
    const fallen = (range: number, drifts: number, palette: Color[]) => tiles(maples, range, (t, batch) => {
        const random = randomAt({ x: t.x + drifts, z: t.z });
        const bed = batch.surface(maple, true);
        for (let i = 0; i < drifts; i++) {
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
                    palette[Math.floor(random() * palette.length)]);
            }
        }
    });
    const leaves = fallen(106, 4, colors);
    const autumn = fallen(61, 29, [0xb8410b, 0xe3a12a, 0xe06a11, 0xb42b0f, 0x88462a].map(c => new Color(c)));
    const layers = { shoulders, leaves, autumn, pipes: pipeEnds(pipes, elevation, textures), gardens: gardenStone(textures, elevation) };
    return { layers, maple, plantings: () => patches.filter(plantable) };
}
