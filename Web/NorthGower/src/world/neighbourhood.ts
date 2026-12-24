import bridges from './data/bridges.json' with { type: 'json' };
import channels from './data/ditches.json' with { type: 'json' };
import { inParkingLot } from './parking.ts';
import { proximity } from './proximity.ts';
import crowns from './data/crowns.json' with { type: 'json' };
import { clearOfBuildingsAndDrives, inside, nearbyBuildings } from './buildings.ts';
import inventory from './data/trees.json' with { type: 'json' };
import lights from './data/lights.json' with { type: 'json' };
import { barriers, bearing, distance, nearPavement, offset, roads, type Point, type Pose } from './roads.ts';
import { masts } from './traffic.ts';
import { onWalkway } from './walkways.ts';

export const ditches = channels.map(line => line.map(([x, z]) => ({ x, z })));
export const lamps = lights.filter(p => !nearPavement(p, 0.4) && !inParkingLot(p) && !onWalkway(p));

// Prefer the city's surveyed trunks. Elsewhere use peaks from the surface
// model and individual trees along dense hedgerows with a single canopy.
export const trees = [
    ...inventory,
    ...crowns.broadleaf.map(([x, z, height]) => ({ x, z, height, evergreen: false })),
    ...crowns.evergreen.map(([x, z, height]) => ({ x, z, height, evergreen: true })),
].filter(p => !nearPavement(p, 1.3) && !masts.some(m => distance(p, m) < 6) && !onWalkway(p) && clearOfBuildingsAndDrives(p));

const nearbyTrees = proximity(trees, () => 2.4);

// The hydro lines are scenery. Carry the pole spacing over short survey
// segments so a bend does not grow an extra pole for every chord.
export const hydro = roads.filter(road => road.width >= 8).flatMap(road => {
    const poles: (Pose & { previous?: Pose })[] = [];
    let next = 16;
    for (let i = 1; i < road.points.length; i++) {
        const a = road.points[i - 1], b = road.points[i];
        const length = distance(a, b);
        const heading = bearing(a, b);
        for (; next < length; next += 39) {
            const p = offset(a, heading, road.width / 2 + 3.75, next);
            if (nearPavement(p, 2.4) || onWalkway(p) || !clearOfBuildingsAndDrives(p)) continue;
            if (lamps.some(l => distance(l, p) < 4) || nearbyTrees(p).some(t => distance(t, p) < 2.4)) continue;
            const previous = poles.at(-1);
            poles.push({ ...p, heading, previous: previous && distance(p, previous) < 81 ? previous : undefined });
        }
        next -= length;
    }
    return poles;
});

// Test the car's three overlapping discs against nearby trunks and oriented house walls.
// The map margin keeps the car within the modelled neighbourhood even across open fields.
export function blocked(p: Point) {
    if (p.x < -1512 || p.x > 1522 || p.z < -1612 || p.z > 1662) return true;
    for (const bridge of bridges) {
        const x = p.x - bridge.x, z = p.z - bridge.z;
        if (Math.abs(x) + Math.abs(z) > bridge.length) continue;
        const across = x * Math.cos(bridge.heading) + z * Math.sin(bridge.heading);
        const along = x * Math.sin(bridge.heading) - z * Math.cos(bridge.heading);
        if (Math.abs(along) < bridge.length / 2 + 0.7 &&
            Math.abs(Math.abs(across) - (bridge.width / 2 + 0.48)) < 0.79) return true;
    }
    for (const wall of barriers) {
        const angle = wall.approaches[0].outward;
        const x = p.x - wall.x, z = p.z - wall.z;
        if (Math.abs(x * Math.cos(angle) + z * Math.sin(angle)) < 6 &&
            Math.abs(z * Math.cos(angle) - x * Math.sin(angle)) < 1.1) return true;
    }
    for (const h of nearbyBuildings(p)) {
        if (inside(p, h, 0.8)) return true;
    }
    for (const pole of nearbyPoles(p)) {
        if ((p.x - pole.x) ** 2 + (p.z - pole.z) ** 2 < 0.8) return true;
    }
    for (const tree of nearbyTrees(p)) {
        if ((p.x - tree.x) ** 2 + (p.z - tree.z) ** 2 < (0.72 + tree.height * 0.016) ** 2) return true;
    }
    return false;
}

const nearbyPoles = proximity([...lamps, ...hydro, ...masts], () => 1);
