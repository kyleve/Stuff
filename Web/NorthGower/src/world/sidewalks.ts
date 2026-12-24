import { Color, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { randomAt } from './random.ts';
import type { Textures } from './textures.ts';
import { tiles } from './tiles.ts';
import { walkways } from './walkways.ts';

export function sidewalks(textures: Textures, ground: Elevation) {
    const drop = new Vector3(0, -0.35, 0);
    const lift = new Vector3(0, 0.003, 0);
    const joint = new Color(0x706c61);
    return tiles(walkways, 208, (panel, batch) => {
        const { concrete, corners, first, last } = panel;
        const [a, b, c, d] = corners.map(p => new Vector3(p.x, ground(p) + p.rise, p.z));
        const material = batch.surface(concrete ? textures.concrete : textures.asphalt);
        const tint = concrete ? new Color(0.99, 1.13, 1.33).multiplyScalar(0.86 + randomAt(panel)() * 0.22)
            : new Color(1.64, 1.65, 1.62);
        material.quad(a, b, c, d, tint, 0.37, 0.43);

        // Extend into the banks so irregular ground can't leave a gap under a raised edge.
        const skirt = (p: Vector3, q: Vector3) => material.quad(
            p.clone().add(drop), q.clone().add(drop), q, p, tint, 0.63, 0.14, 0.34,
        );
        skirt(a, d);
        skirt(c, b);
        if (first) skirt(b, a);
        if (last) skirt(d, c);
        if (concrete && !first) {
            batch.surface().quad(a.clone().add(lift), b.clone().add(lift),
                b.clone().lerp(c, 0.01).add(lift), a.clone().lerp(d, 0.01).add(lift), joint);
        }
    });
}
