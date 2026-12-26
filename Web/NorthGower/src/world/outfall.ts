import { Color, Vector3, type MeshLambertMaterial } from 'three';
import { onDriveway } from './buildings.ts';
import { pipeInset, type PipeMouth } from './drainage.ts';
import type { Elevation } from './elevation.ts';
import type { Faces } from './geometry.ts';
import { randomAt } from './random.ts';
import { offset } from './roads.ts';
import type { Textures } from './textures.ts';
import { onWalkway } from './walkways.ts';

// Corrugations fade into the bore, with a rolled edge around the opening.
// Only the exposed end needs this detail. The bank hides the straight tail.
export function pipe(p: PipeMouth, steel: Faces) {
    const { heading, y, radius } = p;
    const random = randomAt(p);
    const rust = new Color(0x783f21);
    const silver = new Color(0x909799).lerp(rust, 0.08 + random() ** 3 * 0.47);
    const dark = new Color(0x0e0b07);
    const v = (angle: number, r: number, inset: number) => {
        const q = offset(p, heading, Math.cos(angle) * r, inset);
        return new Vector3(q.x, y + Math.sin(angle) * r, q.z);
    };
    const bore = radius - 0.006;
    const ridge = radius + 0.009;
    const valley = 0.42;
    for (let i = 0; i < 32; i++) {
        const a = i * Math.PI / 16, b = (i + 1) * Math.PI / 16;
        const damp = Math.max(0, 0.54 - Math.sin((a + b) / 2));
        const tint = silver.clone().lerp(rust, Math.min(1, damp * 0.51 + random() ** 4 * 0.27));
        // Bring the scan back to unit brightness before shading the metal.
        tint.multiplyScalar((3.42 + random() * 0.53) * (1 - 0.59 * damp));
        const rim = tint.clone().lerp(rust, 0.1 + 0.31 * random());
        steel.quad(v(a, ridge, 0), v(b, ridge, 0), v(b, bore + 0.006, 0), v(a, bore + 0.006, 0), rim);
        const inner = (from: number, to: number, r: number, s: number, metal: Color) =>
            steel.quad(v(a, r, from), v(b, r, from), v(b, s, to), v(a, s, to), metal);
        const outer = (from: number, to: number, r: number, s: number, metal: Color, shade: number) =>
            steel.quad(v(a, s, to), v(b, s, to), v(b, r, from), v(a, r, from), metal, 1, 1, shade);
        for (let j = 0; j < 10; j++) {
            const d = j * 0.066;
            const zinc = tint.clone().multiplyScalar((1 - 0.058 * j) * (0.84 + 0.27 * random()));
            outer(d, d + 0.033, ridge, radius, zinc, valley);
            outer(d + 0.033, d + 0.066, radius, ridge, zinc.clone().multiplyScalar(valley), 1 / valley);
            if (j >= 5) continue;
            const inside = zinc.clone().multiplyScalar(0.46).lerp(dark, 1 - (1 - j / 5) ** 2);
            inner(d, d + 0.033, bore + 0.006, bore, inside);
            inner(d + 0.033, d + 0.066, bore, bore + 0.006, inside.multiplyScalar(0.66));
        }
        outer(0.66, pipeInset, ridge, radius, tint.multiplyScalar(0.43), 0.59);
        inner(0.33, 0.48, bore + 0.006, 0, dark);
    }
}

export function riprap(p: PipeMouth, stones: Faces, elevation: Elevation) {
    const random = randomAt(p);
    const size = 0.043 + random() ** 2 * 0.119;
    const count = 31 + Math.round(random() * 63);
    for (let i = 0; i < count; i++) {
        const toe = i % 5 === 0;
        const x = toe ? (random() - 0.5) * 2 * p.radius :
            (i % 2 ? -1 : 1) * (p.radius + 0.021 + 0.42 * random());
        const foot = offset(p, p.heading, x, toe ? -random() * 0.68 : random() * 1.04 - 0.39);
        if (onDriveway(foot, 0.1) || onWalkway(foot)) continue;
        const r = 0.013 + random() ** 2 * (toe ? 0.037 : size);
        const tint = new Color(0xa0aba8).lerp(new Color(0x9fbffe), random());
        tint.multiplyScalar((toe ? 0.44 : 0.74) * (0.56 + random() * 1.72));
        const depth = 0.62 + random() * 0.61;
        const rotation = Math.PI * random();
        const height = (0.24 + random() * 0.53) * r;
        const top = new Vector3(foot.x + r * 0.16, elevation(foot) + height, foot.z - r * 0.21);
        // Follow the bank at every corner. A horizontal collar leaves
        // the downhill face hanging in the air along a steep driveway.
        const edge = Array.from({ length: 6 }, (_, j) => {
            const yaw = (j + 0.42 * random()) * Math.PI / 3;
            const width = r * (0.77 + random() * 0.41);
            const q = offset(foot, rotation, width * Math.cos(yaw), width * depth * Math.sin(yaw));
            const level = elevation(q);
            const base = new Vector3(q.x, level - r * 0.29, q.z);
            const shoulder = base.clone().lerp(top, random() * 0.16);
            shoulder.y = level + (0.11 + random() * 0.38) * height;
            const bevel = shoulder.clone().lerp(top, 0.14 + random() * 0.51);
            bevel.y += height * (0.25 + random() * 0.26);
            return { base, shoulder, bevel };
        });
        for (let j = 0; j < edge.length; j++) {
            const a = edge[j], b = edge[(j + 1) % edge.length];
            stones.quad(a.base, b.base, b.shoulder, a.shoulder, tint.clone().multiplyScalar(0.49), 1, 1, 0.18);
            stones.quad(a.shoulder, b.shoulder, b.bevel, a.bevel, tint, 1, 1, 0.49);
            stones.quad(a.bevel, b.bevel, top, top, tint, 1, 1, 0.93);
        }
    }
}

// Project a continuous grain across the small faces of each rock,
// paver and metal corrugation, including the inside of the pipe.
export function grain(material: MeshLambertMaterial, textures: Pick<Textures, 'rock' | 'rockNormal'>) {
    if (!material.map) return;
    if (material.map === textures.rock) {
        material.normalMap = textures.rockNormal;
        material.normalScale.set(2.37, 2.37);
    }
    return projectGrain;
}

function projectGrain(mesh: ReturnType<Faces['mesh']>) {
    const position = mesh.geometry.getAttribute('position');
    const uv = mesh.geometry.getAttribute('uv');
    for (let i = 0; i < position.count; i++) {
        const y = position.getY(i);
        uv.setXY(i, 0.94 * position.getX(i) + y * 0.63, 0.94 * position.getZ(i) - y * 0.76);
    }
}
