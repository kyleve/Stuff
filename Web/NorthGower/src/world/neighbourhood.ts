import { inParkingLot, parishSign, plazaLamp, stationFlag, stationLight } from './parking.ts';
import { climbers, fencing, flagpole, goals, hoops, playShed, schoolSign } from './schoolSite.ts';
import { aerial, pumpSign, rails } from './workshopSite.ts';
import { keepRight } from './refuges.ts';
import { proximity } from './proximity.ts';
import crowns from './data/crowns.json' with { type: 'json' };
import { clearOfBuildingsAndDrives, inside, nearbyBuildings } from './buildings.ts';
import inventory from './data/trees.json' with { type: 'json' };
import highwaySigns from './data/highwaySigns.json' with { type: 'json' };
import lights from './data/lights.json' with { type: 'json' };
import overhead from './data/overhead.json' with { type: 'json' };
import { onStreet } from './margins.ts';
import { bearing, distance, offset, roadBarrier, roads, type Point, type Pose } from './roads.ts';
import { masts } from './traffic.ts';
import { openWater } from './waterways.ts';
import { crossingAt } from './bridges.ts';
import { onWalkway } from './walkways.ts';

// The shared forecourt has a light on the projecting strip of grass
// between its two entrances. Keep the pavement in front of the bays clear.
export const lamps = [...lights, { ...stationLight, height: 8.5, arm: 2.5, wood: false }].filter(p =>
    !onStreet(p, 0.4) && !openWater(p) && !inParkingLot(p) && !onWalkway(p));

// The city inventory provides public trunks. Outside it, only surface
// peaks supported by canopy cover or mapped hedgerows become trees.
export const trees = [
    ...inventory,
    ...crowns.broadleaf.map(([x, z, height, radius]) => ({ x, z, height, radius, evergreen: false })),
    ...crowns.evergreen.map(([x, z, height, radius]) => ({ x, z, height, radius, evergreen: true })),
].filter(p => !onStreet(p, 1.3) && !openWater(p) && !crossingAt(p) && !masts.some(m => distance(p, m) < 6) && !onWalkway(p) && clearOfBuildingsAndDrives(p));


const nearbyTrees = proximity(trees, () => 2.4);

// The hydro lines are scenery. Carry the pole spacing over short survey
// segments so a bend does not grow an extra pole for every chord.
const highway = 'Prince of Wales Drive';
// The highway line continues across the mouths of side streets. Visit
// consecutive sections south to north so the wire spans those gaps.
const sections = roads.filter(road => road.width >= 8).sort((a, b) => b.points[0].z - a.points[0].z);
type Pole = Pose & { height: number };
type Span = Pole & {
    lowerWires: boolean;
    previous?: Pole;
    light?: typeof overhead[number]['posts'][number];
};

// The lights on these streets share a post with the wires. The measured
// rows run north to south, keeping each new span on the same side of the
// street across intersections. Each post is a single collision obstacle.
function measuredLine({ posts }: typeof overhead[number]): Span[] {
    const supports = posts.map((p, i) => ({
        x: p.x, z: p.z, height: p.top,
        heading: bearing(posts[Math.min(i + 1, posts.length - 1)], posts[Math.max(i - 1, 0)]),
    }));
    return supports.map((p, i) => ({ ...p, lowerWires: true, previous: supports[i - 1], light: posts[i] }));
}

let lastHighwayPole: Pole | undefined;
export const hydro = sections.flatMap(road => {
    const measured = overhead.find(line => line.street === road.name);
    const west = road.name === highway;
    const poles: Span[] = [];
    let previous = west ? lastHighwayPole : undefined;
    let next = 16;
    for (let i = 1; i < road.points.length; i++) {
        const a = road.points[i - 1], b = road.points[i];
        const length = distance(a, b);
        const heading = bearing(a, b);
        for (; next < length; next += 39) {
            const side = west && Math.cos(heading) > 0 ? -1 : 1;
            // Beside the farm, the wires run beyond the bottom of the ditch.
            const z = a.z - Math.cos(heading) * next;
            if (measured && z > measured.posts[0].z - 39 && z < measured.posts[measured.posts.length - 1].z + 39) continue;
            const setback = west && z > -411 && z < 56 ? 16 : road.width / 2 + (west ? 6.4 : 3.75);
            const p = offset(a, heading, side * setback, next);
            if (onStreet(p, 2.4) || openWater(p) || crossingAt(p) || onWalkway(p) || !clearOfBuildingsAndDrives(p)) continue;
            if (lamps.some(l => distance(l, p) < 4) || nearbyTrees(p).some(t => distance(t, p) < 2.4)) continue;
            const pole = { ...p, heading, height: 10.34 };
            poles.push({ ...pole, lowerWires: west, previous: previous && distance(p, previous) < 81 ? previous : undefined });
            previous = pole;
        }
        next -= length;
    }
    if (west) lastHighwayPole = previous;
    return poles;
});

// Two shorter poles carry a branch across the highway to the shed.
const crossing = { x: -268.94, z: -214 };
const feed = hydro.reduce((a, b) => distance(a, crossing) < distance(b, crossing) ? a : b);
const post = { ...crossing, heading: Math.PI / 2, height: 7.4, lowerWires: false, previous: feed };
hydro.push(post, { x: -241.7, z: -234.2, heading: 1, height: 8.92, lowerWires: false, previous: post });

hydro.push(...overhead.flatMap(measuredLine));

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

const nearbyPoles = proximity([...lamps, ...hydro, ...highwaySigns, ...masts, keepRight, flagpole, plazaLamp, stationFlag, ...hoops], () => 1);
// The slim tower east of the village is much taller than the treeline.
export const radioTower = { x: 652, z: -135, width: 3.4, depth: 3.4, height: 85.7, yaw: 0 };

const nearbyYard = proximity([
    radioTower, parishSign, aerial, pumpSign, ...rails, schoolSign, playShed, ...fencing, ...goals, ...climbers,
],
    h => Math.hypot(h.width, h.depth) / 2 + 1.2);
