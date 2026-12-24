import { Color, Vector3 } from 'three';
import type { Faces } from './geometry.ts';
import type { Elevation } from './elevation.ts';
import type { Seasons } from './seasons.ts';
import { randomAt } from './random.ts';
import type { Textures } from './textures.ts';
import { tiles } from './tiles.ts';
import { drain, stormDrains } from './storm.ts';
import { slabs } from './walkways.ts';

// Measure the section from each surveyed outside edge. Deriving both
// normals across the slab keeps the lip continuous through curved corners.
function curb(material: Faces, ground: Elevation, a: Vector3, b: Vector3, c: Vector3, d: Vector3) {
    const lip = new Color(0.98, 1.06, 1.19);
    const gutter = new Color(0.64, 0.69, 0.78);
    const section = (outer: Vector3, inner: Vector3) => {
        const point = (out: number) => outer.clone().lerp(inner, -out / outer.distanceTo(inner));
        const road = (out: number, raise: number) => {
            const p = point(out);
            p.y = ground(p) + raise;
            return p;
        };
        return [road(0.42, 0.012), road(0.079, 0.009),
            point(0.025), point(0), point(-0.17)];
    };
    const start = section(a, b), end = section(d, c);
    for (const row of [start, end]) {
        row[2].y -= 0.014;
        row[3].y += 0.006;
        row[4].y += 0.006;
    }
    for (let i = 0; i < 4; i++) {
        material.quad(end[i], start[i], start[i + 1], end[i + 1],
            i ? lip : gutter, a.distanceTo(d) / 2.5, start[i].distanceTo(start[i + 1]) / 2.5, i === 1 ? 0.53 : 0.93);
    }
}

export function sidewalks(textures: Textures, ground: Elevation, year: Seasons) {
    const drop = new Vector3(0, -0.35, 0);
    const lift = new Vector3(0, 0.003, 0);
    const joint = new Color(0x706c61);
    return tiles([...slabs, ...stormDrains], 208, (panel, batch) => {
        if ('grate' in panel) return drain(panel, ground, batch.surface(), batch.surface(textures.concrete));
        const { concrete, corners, first, last } = panel;
        const [a, b, c, d] = corners.map(p => new Vector3(p.x, ground(p) + p.rise, p.z));
        const material = batch.surface(concrete ? textures.concrete : textures.asphalt);
        const tint = concrete ? new Color(0.99, 1.13, 1.33).multiplyScalar(0.86 + randomAt(panel)() * 0.22)
            : new Color(1.64, 1.65, 1.62);
        const repeat = concrete ? 4.15 : 2.08;
        material.quad(a, b, c, d, tint, a.distanceTo(b) / repeat, a.distanceTo(d) / repeat);
        if (panel.curb) {
            if (panel.curb === 'left') curb(material, ground, a, b, c, d);
            else curb(material, ground, c, d, a, b);
        }
        if (panel.island) {
            const edge = (p: Vector3, q: Vector3, r: Vector3, s: Vector3) => {
                const inside = (from: Vector3, to: Vector3) =>
                    from.clone().lerp(to, Math.min(0.46, 0.145 / from.distanceTo(to))).add(lift);
                material.quad(p.clone().add(lift), q.clone().add(lift), inside(q, s), inside(p, r),
                    tint.clone().multiplyScalar(1.31), 0.41, 0.076);
            };
            if (panel.left) edge(d, a, c, b);
            if (panel.right) edge(b, c, a, d);
        }

        // Extend into the banks so irregular ground can't leave a gap under a raised edge.
        const skirt = (p: Vector3, q: Vector3) => material.quad(
            q.clone().add(drop), p.clone().add(drop), p, q, tint, 0.63, 0.14, 0.34,
        );
        if (panel.left) skirt(a, d);
        if (panel.right) skirt(c, b);
        if (first) skirt(b, a);
        if (last) skirt(d, c);
        if (concrete && !first) {
            batch.surface().quad(a.clone().add(lift), b.clone().add(lift),
                b.clone().lerp(c, 0.01).add(lift), a.clone().lerp(d, 0.01).add(lift), joint);
        }
    }, mesh => year.decorate(mesh.material, 'walk'));
}
