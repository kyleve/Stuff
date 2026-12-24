import { onDriveway } from './buildings.ts';
import routes from './data/walkways.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import { inParkingLot } from './parking.ts';
import { median, refuge } from './refuges.ts';
import { proximity } from './proximity.ts';
import { distance, mix, type Point } from './roads.ts';

interface Edge extends Point { rise: number }

interface Route {
    stations: number[][];
    curb?: string;
    verges?: number[][];
}

// Each survey station records both edges. Consecutive slabs share one
// edge, including where a curb drops across a driveway or a corner ramp.
function panels(site: Route, kind: 'walk' | 'path' | 'island') {
    const concrete = kind !== 'path';
    const line = site.stations;
    const side = site.curb;
    if (side !== undefined && side !== 'left' && side !== 'right') throw new Error('Unknown curb side.');
    const stations = line.map(([x, z, u, v], i) => {
        const centre = { x: (x + u) / 2, z: (z + v) / 2 };
        const lowered = !i || i === line.length - 1 || inParkingLot(centre) || onDriveway(centre, 0.8);
        const rise = kind === 'island' ? 0.105 : lowered ? 0.028 : concrete ? 0.112 : 0.056;
        const curb = site.verges?.some(([a, b]) => i >= a && i <= b) ? undefined : side;
        return { left: { x, z, rise }, right: { x: u, z: v, rise }, curb };
    });
    // The survey can run either way. Keep the first edge to the
    // left of travel so shadow bias lifts the surface toward the sky.
    // A downward normal makes each slab cast stripes onto itself.
    const { left, right } = stations[0], next = stations[1].left;
    if ((right.x - left.x) * (next.z - left.z) > (right.z - left.z) * (next.x - left.x)) {
        stations.reverse();
    }
    // The wide triangular refuge curves over a small crown. Divide it
    // across the road as well, or one long chord cuts through the ground.
    const widest = Math.max(...stations.map(p => distance(p.left, p.right)));
    const strips = kind === 'island' ? Math.ceil(widest / 1.74) : 1;
    const across = (station: typeof stations[number], j: number) => ({
        ...mix(station.left, station.right, j / strips), rise: station.left.rise,
    });
    return stations.slice(1).flatMap((end, i) => {
        const start = stations[i];
        return Array.from({ length: strips }, (_, j) => {
            const corners = [across(start, j), across(start, j + 1), across(end, j + 1), across(end, j)];
            const centre = mix(mix(corners[0], corners[1], 0.5), mix(corners[2], corners[3], 0.5), 0.5);
            const radius = Math.max(...corners.map(p => distance(p, centre)));
            const curb = start.curb && end.curb;
            return {
                ...centre, curb, corners, radius, concrete, island: kind === 'island',
                left: j === 0, right: j + 1 === strips, first: i === 0, last: i + 2 === stations.length,
            };
        });
    });
}

export const walkways = [
    ...routes.concrete.flatMap(site => panels(site, 'walk')),
    ...routes.asphalt.flatMap(stations => panels({ stations }, 'path')),
];
export const slabs = [...walkways, ...[median, refuge].flatMap(stations => panels({ stations }, 'island'))];
const nearby = proximity(slabs, panel => panel.radius + 0.78);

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

function panelAt(p: Point, includeIslands: boolean) {
    for (const panel of nearby(p)) {
        if ((panel.x - p.x) ** 2 + (panel.z - p.z) ** 2 > panel.radius ** 2 + 1e-8) continue;
        if (panel.island && !includeIslands) continue;
        const [a, b, c, d] = panel.corners;
        const hit = triangle(p, a, b, c) ?? triangle(p, a, c, d);
        if (hit) return hit;
    }
}

export function onWalkway(p: Point) {
    return panelAt(p, false) !== undefined;
}

export function drivingHeight(ground: Elevation): Elevation {
    const top = (edge: Edge) => ground(edge) + edge.rise;
    return p => {
        const hit = panelAt(p, true);
        if (!hit) return ground(p);
        const { a, b, c, u, v } = hit;
        return Math.max(ground(p), (1 - u - v) * top(a) + u * top(b) + v * top(c));
    };
}
