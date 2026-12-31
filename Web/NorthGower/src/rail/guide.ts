import { Color, Group, Mesh, MeshBasicMaterial, Vector3 } from 'three';
import type { Elevation } from '../world/elevation.ts';
import { Faces } from '../world/geometry.ts';
import { viewLayer } from '../world/layers.ts';
import { offset } from '../world/roads.ts';
import { activeTurn, type Journey } from './journey.ts';
import { at, rails } from './network.ts';

// Flush amber studs trace the selected curve in either direction. Keep
// them separate from the fixed tiles: cab and map can switch at rest.
export function switchLights(elevation: Elevation) {
    const dark = new Color(0x35281e), amber = new Color(0xff8a14), hot = new Color(0xffcf60);
    const material = new MeshBasicMaterial({ vertexColors: true });
    const lights = new Map<number, Mesh>();
    for (const [line, section] of rails.entries()) {
        if (section.street || [section.start[0], section.end[0]].every(arm =>
            (arm.reverse ? rails[arm.line].end : rails[arm.line].start).length === 1)) continue;
        const faces = new Faces();
        const length = section.points.at(-1)!.metres;
        const count = Math.ceil(length / 2.25);
        for (let i = 0; i < count; i++) {
            const point = at(section.points, length * (i + 0.5) / count);
            function marker(width: number, depth: number, y: number, color: Color) {
                function v(x: number, z: number) {
                    const p = offset(point, point.heading, x, z);
                    return new Vector3(p.x, elevation(p) + y, p.z);
                }
                faces.quad(v(-width, -depth), v(width, -depth), v(width, depth), v(-width, depth), color);
            }
            marker(0.136, 0.225, 0.036, dark);
            marker(0.112, 0.189, 0.041, amber);
            marker(0.062, 0.157, 0.046, hot);
        }
        const mesh = new Mesh(faces.geometry(), material);
        mesh.layers.set(viewLayer);
        lights.set(line, mesh);
    }
    const group = new Group();
    let current: number | undefined;
    return {
        lights, group,
        follow(run: Journey | undefined) {
            const next = run && activeTurn(run);
            if (next === current) return;
            current = next;
            group.clear();
            const mesh = next === undefined ? undefined : lights.get(next);
            if (mesh) group.add(mesh);
        },
    };
}
