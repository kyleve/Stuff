import { onDriveway } from './buildings.ts';
import routes from './data/walkways.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import { inParkingLot } from './parking.ts';
import { proximity } from './proximity.ts';
import { distance, mix, type Point } from './roads.ts';

interface Edge extends Point { rise: number }

// Each survey station records both edges. Consecutive slabs share one
// edge, including where a curb drops across a driveway or a corner ramp.
function panels(lines: number[][][], concrete: boolean) {
    return lines.flatMap(line => {
        const stations = line.map(([x, z, u, v], i) => {
            const centre = { x: (x + u) / 2, z: (z + v) / 2 };
            const lowered = !i || i === line.length - 1 || inParkingLot(centre) || onDriveway(centre, 0.8);
            const rise = lowered ? 0.028 : concrete ? 0.112 : 0.056;
            return { left: { x, z, rise }, right: { x: u, z: v, rise }, centre };
        });
        return stations.slice(1).map((end, i) => {
            const start = stations[i];
            const centre = mix(start.centre, end.centre, 0.5);
            const corners = [start.left, start.right, end.right, end.left];
            const radius = Math.max(...corners.map(p => distance(p, centre)));
            return { ...centre, corners, radius, concrete, first: i === 0, last: i + 2 === stations.length };
        });
    });
}

export const walkways = [...panels(routes.concrete, true), ...panels(routes.asphalt, false)];
const nearby = proximity(walkways, panel => panel.radius + 0.78);

// Leave room for hedges to spread beyond their planting points.
export function spaceForGarden(p: Point) {
    return !nearby(p).some(panel => distance(p, panel) <= panel.radius + 0.78);
}

// The same two triangles carry the concrete surface and the tyres. The
// signed weights also work when a route is digitized in reverse.
function triangle(p: Point, a: Edge, b: Edge, c: Edge) {
    const dx = p.x - a.x, dz = p.z - a.z;
    const bx = b.x - a.x, bz = b.z - a.z;
    const cx = c.x - a.x, cz = c.z - a.z;
    const area = bx * cz - bz * cx;
    if (area === 0) return;
    const u = (dx * cz - dz * cx) / area;
    const v = (dz * bx - dx * bz) / area;
    if (u < -1e-8 || v < -1e-8 || u + v > 1 + 1e-8) return;
    return { a, b, c, u, v };
}

function panelAt(p: Point) {
    for (const panel of nearby(p)) {
        if ((panel.x - p.x) ** 2 + (panel.z - p.z) ** 2 > panel.radius ** 2 + 1e-8) continue;
        const [a, b, c, d] = panel.corners;
        const hit = triangle(p, a, b, c) ?? triangle(p, a, c, d);
        if (hit) return hit;
    }
}

export function onWalkway(p: Point) {
    return panelAt(p) !== undefined;
}

export function drivingHeight(ground: Elevation): Elevation {
    const top = (edge: Edge) => ground(edge) + edge.rise;
    return p => {
        const hit = panelAt(p);
        if (!hit) return ground(p);
        const { a, b, c, u, v } = hit;
        return Math.max(ground(p), (1 - u - v) * top(a) + u * top(b) + v * top(c));
    };
}
