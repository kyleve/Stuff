import channels from './data/ditches.json' with { type: 'json' };
import { inParkingLot } from './parking.ts';
import { climbers, fencing, flagpole, goals, hoops, playShed, schoolSign } from './schoolSite.ts';
import { proximity } from './proximity.ts';
import crowns from './data/crowns.json' with { type: 'json' };
import { clearOfBuildingsAndDrives, inside, nearbyBuildings } from './buildings.ts';
import inventory from './data/trees.json' with { type: 'json' };
import lights from './data/lights.json' with { type: 'json' };
import { bearing, distance, nearPavement, offset, roadBarrier, roads, type Point, type Pose } from './roads.ts';
import { masts } from './traffic.ts';
import { openWater } from './waterways.ts';
import { crossingAt } from './bridges.ts';
import { onWalkway } from './walkways.ts';

export const ditches = channels.map(line => line.map(([x, z]) => ({ x, z })));
export const lamps = lights.filter(p => !nearPavement(p, 0.4) && !openWater(p) && !inParkingLot(p) && !onWalkway(p));

// The city inventory provides public trunks. Outside it, only surface
// peaks supported by canopy cover or mapped hedgerows become trees.
export const trees = [
    ...inventory,
    ...crowns.broadleaf.map(([x, z, height, radius]) => ({ x, z, height, radius, evergreen: false })),
    ...crowns.evergreen.map(([x, z, height, radius]) => ({ x, z, height, radius, evergreen: true })),
].filter(p => !nearPavement(p, 1.3) && !openWater(p) && !crossingAt(p) && !masts.some(m => distance(p, m) < 6) && !onWalkway(p) && clearOfBuildingsAndDrives(p));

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
            if (nearPavement(p, 2.4) || openWater(p) || crossingAt(p) || onWalkway(p) || !clearOfBuildingsAndDrives(p)) continue;
            if (lamps.some(l => distance(l, p) < 4) || nearbyTrees(p).some(t => distance(t, p) < 2.4)) continue;
            const previous = poles.at(-1);
            poles.push({ ...p, heading, previous: previous && distance(p, previous) < 81 ? previous : undefined });
        }
        next -= length;
    }
    return poles;
});

// Test the car's three overlapping discs against nearby trunks and oriented house walls.
export function blocked(p: Point) {
    if (roadBarrier(p) || openWater(p)) return true;
    for (const obstacle of nearbyYard(p)) {
        if (inside(p, obstacle, 0.8)) return true;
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

const nearbyPoles = proximity([...lamps, ...hydro, ...masts, flagpole, ...hoops], () => 1);
const nearbyYard = proximity([schoolSign, playShed, ...fencing, ...goals, ...climbers],
    h => Math.hypot(h.width, h.depth) / 2 + 1.2);
