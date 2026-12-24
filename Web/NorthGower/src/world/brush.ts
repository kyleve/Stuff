import { Color, Vector3 } from 'three';
import { clearOfBuildingsAndDrives } from './buildings.ts';
import { crossingAt } from './bridges.ts';
import measured from './data/brush.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import type { Seasons } from './seasons.ts';
import { gardens } from './frontGardens.ts';
import { randomAt } from './random.ts';
import { onStreet } from './margins.ts';
import { distance, type Point } from './roads.ts';
import { tiles } from './tiles.ts';
import type { Textures } from './textures.ts';
import { masts } from './traffic.ts';
import { spaceForGarden } from './walkways.ts';
import { openWater } from './waterways.ts';

type Shrub = Point & { height: number; radius?: number };

export const thickets: Shrub[] = measured.map(([x, z, height, radius]) => ({ x, z, height, radius })).filter(p =>
    !onStreet(p, 1.75) && !crossingAt(p) && !openWater(p) && spaceForGarden(p) &&
    !masts.some(m => distance(p, m) < 9) && clearOfBuildingsAndDrives(p, 1.23));

// The surface model also picks up shrubs below the main tree canopy.
// Sprays radiate from the low centre so a hedge can follow a sloping bank.
export function brush(textures: Textures, ground: Elevation, year: Seasons) {
    const plants: Shrub[] = [...thickets, ...gardens.flatMap(site => site.shrubs)];
    return tiles(plants, 190, (p, batch) => {
        const random = randomAt(p);
        const leaves = batch.surface(textures.maple, true);
        // The point cloud resolves the width where leaves overlap in a hedge.
        // Isolated bushes and garden plants only have a height estimate.
        const size = p.radius ?? Math.min(1.34, p.height * 0.58);
        const height = p.height * ((p.radius ? 0.79 : 0.67) + random() * 0.24);
        const yellow = random();
        const tint = new Color(0.21 + yellow * 0.18, 0.36 + yellow * 0.23, 1.18);
        if (p.radius) tint.multiplyScalar(0.56 + random() * 0.53);
        for (let i = 0; i < 19; i++) {
            const t = i / 19, angle = 2.4 * i;
            const dx = Math.cos(angle), dz = Math.sin(angle);
            const radius = t * size, half = size * (0.31 + random() * 0.38);
            const x = p.x + dx * radius * 0.62, z = p.z + dz * radius * 0.62;
            const top = height * (1 - (p.radius ? 0.34 : 0.55) * t * t) * (0.78 + random() * 0.37);
            const foot = (side: number) => {
                const q = { x: x + side * dz * half, z: z - side * dx * half };
                return new Vector3(q.x, ground(q) - 0.11, q.z);
            };
            const a = foot(-1), b = foot(1);
            const lean = new Vector3(dx * radius * 0.44, top, dz * radius * 0.44);
            leaves.quad(a, b, b.clone().add(lean), a.clone().add(lean), tint, 1, 1, 0.18);
        }
    }, material => {
        material.onBeforeCompile = shader => {
            shader.fragmentShader = shader.fragmentShader.replace('#include <normal_fragment_begin>',
                '#include <normal_fragment_begin>\nnormal *= faceDirection;');
        };
        year.decorate(material, 'shrub');
        return mesh => {
            const normals = mesh.geometry.getAttribute('normal');
            for (let i = 0; i < normals.count; i++) {
                normals.setXYZ(i, normals.getX(i) * 0.62, 0.83, normals.getZ(i) * 0.62);
            }
        };
    });
}
