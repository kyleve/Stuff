import { Color, Vector3, type Texture } from 'three';
import { crossingAt } from './bridges.ts';
import { onDriveway } from './buildings.ts';
import type { Elevation } from './elevation.ts';
import { onStreet } from './margins.ts';
import { inParkingLot } from './parking.ts';
import { randomAt } from './random.ts';
import { bearing, distance, mix, offset, roads, turningCircles, type Point, type Pose } from './roads.ts';
import { tiles } from './tiles.ts';
import { onWalkway } from './walkways.ts';
import { openWater } from './waterways.ts';

// Offset the shared street curve at its vertices so adjoining strips
// share a cross-section even at bends and across scenery tile boundaries.
function edges() {
    const runs: (Point & { a: Pose; b: Pose; side: number })[] = [];
    function strip(path: Pose[], side: number) {
        for (let i = 1; i < path.length; i++) {
            const start = path[i - 1], end = path[i];
            const pieces = Math.ceil(distance(start, end) / 18);
            const cut = (j: number) => {
                if (j === 0) return start;
                if (j === pieces) return end;
                return { ...mix(start, end, j / pieces), heading: bearing(start, end) };
            };
            for (let j = 0; j < pieces; j++) {
                const a = cut(j), b = cut(j + 1);
                runs.push({ ...mix(a, b, 0.5), a, b, side });
            }
        }
    }
    for (const { points, width, name } of roads) {
        if (name === 'Turn Lane') continue;
        for (const side of [-1, 1]) {
            strip(points.map((p, i) => {
                const direction = bearing(points[i - 1] ?? p, points[i + 1] ?? p);
                return { ...offset(p, direction, side * (width / 2 + 0.64)), heading: direction };
            }), side);
        }
    }
    for (const c of turningCircles) {
        const steps = Math.ceil(c.radius * 3);
        strip(Array.from({ length: steps + 1 }, (_, i) => {
            const heading = -i * Math.PI * 2 / steps;
            return { ...offset(c, heading, c.radius + 0.64), heading };
        }), 1);
    }
    return runs;
}

export function snowbanks(ground: Elevation, normal: Texture) {
    const occupied = (p: Point) => onStreet(p, 0) || onWalkway(p) || onDriveway(p) || inParkingLot(p)
        || crossingAt(p) || openWater(p);
    const packed = [0xaaa59e, 0xb9bab9, 0xd2d5db, 0xe1e8ee, 0xdce5ed, 0xcbd5df].map(tint => new Color(tint));
    return tiles(edges(), 162, ({ a, b, side }, batch) => {
        const heading = bearing(a, b);
        const count = Math.ceil(distance(a, b) / 0.43);
        const snow = batch.surface();
        function section(i: number) {
            const p = i === 0 ? a : i === count ? b : { ...mix(a, b, i / count), heading };
            if (onDriveway(p, 0.76) || occupied(p)) return;
            const random = randomAt(p);
            const height = 0.25 + 0.087 * Math.sin(p.x * 0.41 + p.z * 0.55) + random() * 0.15;
            const width = 0.76 + random() * 0.26;
            const shift = 0.16 * (random() - 0.5);
            const v = (r: number, h: number) => {
                const q = offset(p, p.heading, side * (shift + r * width));
                return new Vector3(q.x, ground(q) + (h + 0.22 * random()) * height - 0.042, q.z);
            };
            const ridge = [v(-0.78, -0.39), v(-0.53, 0.17), v(-0.38, 0.58), v(-0.17, 0.91),
                v(0.11, 0.98), v(0.43, 0.61), v(0.88, -0.39)];
            if (ridge.slice(1, -1).some(occupied)) return;
            return ridge;
        }
        function taper(ridge: Vector3[], along: number) {
            return ridge.map(v => {
                const p = offset(v, heading, 0, along);
                return new Vector3(p.x, ground(p) - 0.07, p.z);
            });
        }
        let start = section(0);
        for (let i = 1; i <= count; i++) {
            const end = section(i);
            if (start || end) {
                const left = start ?? taper(end!, -0.34);
                const right = end ?? taper(start!, 0.34);
                for (let j = 0; j < packed.length; j++) {
                    snow.quad(left[j], left[j + 1], right[j + 1], right[j], packed[j], 0.41, 0.79, 0.94,
                        side < 0 ? 'reverse' : 'front');
                }
            }
            start = end;
        }
    }, mesh => {
        mesh.material.normalMap = normal;
        mesh.material.normalScale.setScalar(0.27);
    });
}
