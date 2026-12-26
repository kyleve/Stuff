import { inParkingLot, parishSign, plazaLamp, stationFlag, stationLight } from './parking.ts';
import { flagpole, playShed, schoolEquipment, schoolSign } from './schoolSite.ts';
import { ballLights, bleachers, boards, courtLights, courts, diamonds, fieldBenches, parkHuts, swings } from './parkGrounds.ts';
import { parkSign } from './recreationSite.ts';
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
import { bearing, distance, offset, roadBarrier, type Point, type Pose } from './roads.ts';
import { masts } from './traffic.ts';
import { openWater } from './waterways.ts';
import { storageSign, trailers } from './storageSite.ts';
import { gardens } from './frontGardens.ts';
import { guardrails } from './highways.ts';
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

// Each listed light hangs from a cable support. It has one footing
// and one collision shape, even where two rows flank the same road.
interface Support extends Point {
    top: number;
    height?: number;
    arm?: number;
    cans?: number;
    sign?: string;
}
type Pole = Pose & { height: number };
type Span = Pole & {
    style: string;
    previous?: Pole;
    cans?: number;
    light?: { height: number; arm: number; sign?: string };
};

function powerLine({ posts, style }: { posts: Support[]; style: string }): Span[] {
    const poles = posts.map((p, i) => ({
        x: p.x, z: p.z, height: p.top,
        heading: bearing(posts[Math.min(i + 1, posts.length - 1)], posts[Math.max(i - 1, 0)]),
    }));
    return posts.map(({ height, arm, cans, sign }, i) => ({
        ...poles[i], style, cans, previous: poles[i - 1],
        light: height && arm ? { height, arm, sign } : undefined,
    }));
}

export const hydro = overhead.flatMap(powerLine);

// A shallow parabolic span gives roughly four times the sag when
// the pole spacing doubles. Limit the estimate over the longest gaps.
export function cableSag(a: Point, b: Point) {
    return Math.min(1.82, 0.13 + distance(a, b) ** 2 / 3450);
}

// Two shorter poles carry a branch across the highway to the shed.
const crossing = { x: -268.94, z: -214 };
const feed = hydro.reduce((a, b) => distance(a, crossing) < distance(b, crossing) ? a : b);
const post = { ...crossing, heading: Math.PI / 2, height: 7.4, style: 'service', previous: feed };
hydro.push(post, { x: -241.7, z: -234.2, heading: 1, height: 8.92, style: 'service', previous: post });

// Test the short drawbar separately so the car can pass the front
// corners without hitting an invisible full-width bumper.
const hitches = trailers.map(t => ({
    ...offset(t, -t.yaw, 0, -t.depth / 2 - 0.39), yaw: t.yaw, width: 0.72, depth: 0.78, height: 0.9,
}));
export const smallStructures = [...trailers, ...hitches, storageSign, playShed, ...parkHuts];
const nearbyWalls = proximity(smallStructures,
    t => Math.hypot(t.depth, t.width) / 2 + 1);

// The orbit camera and the car need clearance around small structures
// and parked campers. They don't have surveyed building records.
export function nearWalls(p: Point, clearance: number) {
    return nearbyBuildings(p).some(h => inside(p, h, clearance)) ||
        nearbyWalls(p).some(t => inside(p, t, clearance));
}

// Test the car's three overlapping discs against nearby trunks and oriented house walls.
export function blocked(p: Point) {
    if (roadBarrier(p) || openWater(p)) return true;
    for (const obstacle of nearbyYard(p)) {
        if (inside(p, obstacle, 0.8)) return true;
    }
    if (nearWalls(p, 0.8)) return true;
    for (const pole of nearbyPoles(p)) {
        if ((p.x - pole.x) ** 2 + (p.z - pole.z) ** 2 < 0.8) return true;
    }
    for (const tree of nearbyTrees(p)) {
        if ((p.x - tree.x) ** 2 + (p.z - tree.z) ** 2 < (0.72 + tree.height * 0.016) ** 2) return true;
    }
    return false;
}

const grounds = [schoolEquipment, courts, diamonds];
export const poleSites = [
    ...lamps, ...hydro, ...highwaySigns, ...masts, keepRight, flagpole, plazaLamp, stationFlag,
    ...grounds.flatMap(site => site.hoops), ...courtLights, ...ballLights,
];
const nearbyPoles = proximity(poleSites, () => 1);
// The slim tower east of the village is much taller than the treeline.
export const radioTower = { x: 652, z: -135, width: 3.4, depth: 3.4, height: 85.7, yaw: 0 };

export const yardObstacles = [
    ...grounds.flatMap(site => [...site.fencing, ...site.goals, ...site.climbers]),
    ...swings, ...bleachers, ...fieldBenches, ...boards,
    ...gardens.flatMap(site => site.walls), radioTower, parkSign, parishSign, aerial, pumpSign, ...rails, schoolSign, ...guardrails,
];
const nearbyYard = proximity(yardObstacles, h => Math.hypot(h.width, h.depth) / 2 + 1.2);
