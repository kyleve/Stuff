import { landmarkNames, landmarks, outlines, type Footprint } from './footprints.ts';
import { farmSites, isFarm } from './farmSites.ts';
import entries from './data/entries.json' with { type: 'json' };
import profiles from './data/roofs.json' with { type: 'json' };
import frontages from './data/frontages.json' with { type: 'json' };
import { floorPlans, type Wing } from './floorPlans.ts';
import { grocery, inParkingLot, plaza } from './parking.ts';
import { proximity } from './proximity.ts';
import { fromHall } from './recreationSite.ts';
import { fromSchool, wings } from './schoolSite.ts';
import { clamp, contains, distance, mix, nearestRoad, offset, type Point } from './roads.ts';

export function yard(house: Footprint, x: number, z: number) {
    return offset(house, -house.yaw, x, -z);
}

interface Section extends Omit<Footprint, 'yaw'> {
    role: string;
    roof: string;
    ridgeOffset?: number;
    hip?: number;
    recess?: number;
    eave?: number;
    door?: number;
    turn?: number;
    porchGable?: number;
    endEntry?: boolean;
    entrance?: number;
}

interface Access {
    entry: Point;
    branch?: Point[];
    via?: Point[];
    garden?: {
        band?: { start: number; depth: number };
        walls?: number[][];
        beds?: number[][];
        shrubs?: number[][];
    };
    darkDoors?: boolean;
    light?: boolean;
    twin?: boolean;
}

interface Frontage extends Point, Access {
    roof: string;
    wall: string;
    width: number;
    parts: Section[];
    baseWall?: string;
    design?: string;
}

function driveway(house: Footprint, door: number, width: number, site: Access) {
    const front = yard(house, door, house.depth / 2);
    const road = nearestRoad(site.entry);
    // Where one apron serves separate garages, both approaches use
    // exactly the same stretch of paving between the road and the fork.
    const bends = site.via ?? [];
    const to = bends[0] ?? front;
    const kerb = mix(road, to, (road.road.width / 2 - 0.26) / distance(road, to));
    const paths = [[kerb, ...bends, front]];
    if (site.branch) paths.push([mix(front, kerb, 0.35), ...site.branch]);
    const apron: Point[] = [];
    return {
        door, front, kerb, width, apron, paths,
        light: site.light, twin: site.twin, dark: site.darkDoors, garden: site.garden,
    };
}

interface Structure extends Wing {
    radius?: number;
}

// Coordinates identify the footprint even when the entrance rotates
// its street face. Offsets and ridge directions use that final frame.
const measured = new Map(profiles.map(([x, z, eave, height, across, ridgeOffset, hip, tint]) => [
    x + ',' + z, { height, ridge: { eave, across: !!across, ridgeOffset, hip, tint } },
]));

export interface Building extends Footprint {
    pad: Point;
    ridge?: { eave: number; across: boolean; ridgeOffset: number; hip: number; tint: number };
    parts?: Structure[];
    landmark?: keyof typeof landmarks;
    drive?: ReturnType<typeof driveway>;
    style?: Pick<Section, 'role' | 'roof' | 'hip' | 'ridgeOffset' | 'recess' | 'eave' | 'porchGable' | 'endEntry' | 'entrance'> &
        Pick<Frontage, 'wall' | 'baseWall' | 'design'> & { shingles: string };
    walk?: Point[];
}

// The front walk and the door must use the same bay, including on plans
// with a projecting garage that leaves only the last bay accessible.
export function facade(house: Building) {
    const { width, style, drive } = house;
    const garageWidth = drive ? Math.min(6.65, drive.width + 1.17) : 0;
    const centre = drive ? -Math.sign(drive.door) * garageWidth / 2 : 0;
    const bays = clamp(Math.floor((width - garageWidth) / 3), 3, 9);
    const spacing = (width - garageWidth) / bays;
    const slot = style?.role === 'wing' ? -1 : style?.endEntry ? bays - 1 : Math.floor(bays / 2);
    const bay = (i: number) => centre + (i - (bays - 1) / 2) * spacing;
    return { garageWidth, bays, spacing, slot, bay, door: style?.entrance ?? bay(slot) };
}

function frontWalk(house: Building, drive: NonNullable<Building['drive']>) {
    const { door } = facade(house);
    const step = yard(house, door, house.depth / 2);
    const { front, paths } = drive;
    const approach = paths[0].at(-2)!;
    const join = mix(front, approach, Math.min(0.56, 3.6 / distance(front, approach)));
    const run = (join.x - step.x) * Math.sin(house.yaw) + (join.z - step.z) * Math.cos(house.yaw);
    const turn = house.depth / 2 + Math.max(3.3, run);
    const path = [step];
    // The wooden landing has a rail across the front. Walk out along
    // the side stairs before turning toward the garage.
    const landing = house.style?.design === 'landing';
    const exit = landing ? door + 3.16 : door;
    if (landing) path.push(yard(house, exit, house.depth / 2));
    path.push(yard(house, exit, turn));
    // On the horseshoe drive the entrance is on the side. Continue past
    // the end of the garage before turning back onto the paving.
    if (run < 0) {
        const across = (join.x - house.x) * Math.cos(house.yaw) - (join.z - house.z) * Math.sin(house.yaw);
        path.push(yard(house, across, turn));
    }
    return [...path, join];
}

const streetFacing: Partial<Record<keyof typeof landmarks, 1 | -1>> = {
    church: 1, gambrelCottage: 1, balconyHouse: -1, twinDoors: -1,
};

// End each short approach on the surveyed footpath. Turning a street face
// by a quarter turn exchanges both extents to preserve all four corners.
function placeLandmark(house: Footprint, landmark: keyof typeof landmarks): Building {
    if (isFarm(landmark)) return { ...house, pad: house, landmark, parts: farmSites[landmark] };
    if (landmark === 'school') {
        return { ...house, landmark, pad: fromSchool(11, 9), parts: wings.map(wing => wing.footprint) };
    }
    if (landmark === 'plaza') return { ...plaza, landmark };
    if (landmark === 'grocery') return { ...grocery, landmark };
    const turn = streetFacing[landmark] ?? 0;
    const front = turn ? { ...house, width: house.depth, depth: house.width, yaw: house.yaw + turn * Math.PI / 2 } : house;
    const pad = landmark === 'craigHouse' ? yard(house, -2.3, 7.3) : house;
    const walk = (x: number, start: number, end: number) => [yard(front, x, start), yard(front, x, end)];
    const site: Building = { ...front, pad, landmark };
    const plan = floorPlans[landmark];
    if (plan) {
        site.parts = Object.values(plan).map(wing => ({
            ...wing, ...yard(front, wing.x, wing.z), yaw: front.yaw + wing.yaw,
        }));
    }
    switch (landmark) {
        case 'ballPorch': return { ...site, pad: landmarks.ballStore };
        case 'taylorHall': return { ...site, pad: fromHall(-17.5, 6.5) };
        case 'kelly': return { ...site, walk: walk(-2.67, 9.04, 17.26) };
        case 'beggs': return { ...site, pad: yard(front, -1.5, 7.62), walk: walk(0.75, 7.91, 10.48) };
        case 'creekHouse': return { ...site, pad: yard(front, -2.29, 6.18) };
        case 'oldGarage': return { ...site, pad: yard(front, 0.47, 12.62) };
        case 'cornerInn': return { ...site, pad: yard(front, 4.66, 8.9) };
        case 'gambrelCottage': return { ...site, walk: walk(0.35, 6.4, 8.91) };
        case 'pairedHips': return { ...site, pad: yard(front, 3.15, 9), walk: walk(3.15, 9.16, 12.58) };
        case 'doubleGallery': return { ...site, pad: yard(front, -3.68, 8.03), walk: walk(-3.68, 8.03, 10.53) };
        case 'whiteGable': return { ...site, walk: walk(0.35, 9.72, 14.89) };
        case 'lumber': return { ...site, pad: yard(front, 8.41, 20.44), walk: walk(8.41, 20.44, 24.01) };
        case 'fireHall': return { ...site, pad: yard(front, 1.2, 6.45) };
        case 'westOffice': return { ...site, pad: yard(front, 2.2, 3.34) };
        case 'townHall': return { ...site, pad: yard(front, 0, 8.4), walk: walk(0, 8.4, 14.1) };
        case 'library': return { ...site, pad: yard(front, -2, 10) };
        case 'craigHouse': return { ...site, walk: walk(2.55, 6.32, 10.48) };
        case 'workshop': return { ...site, pad: yard(front, -1.6, 6.63) };
        case 'screened': return { ...site, walk: walk(-0.31, 9.32, 12.26) };
        case 'veranda': return { ...site, walk: walk(-0.26, 7.49, 10.91) };
        case 'bay': return { ...site, walk: walk(0.38, 7.56, 14.98) };
        case 'trinity': return { ...site, pad: yard(front, 1.13, 18.2) };
        case 'church': return { ...site, walk: walk(-0.65, 11.56, 23.81) };
        case 'twinDoors': return { ...site, pad: yard(front, 0.6, 6.75), walk: walk(0.6, 8.4, 10.93) };
        case 'pizzeria': return { ...site, pad: yard(front, 1.9, 8.91) };
        case 'balconyHouse': return { ...site, walk: walk(1.23, 7.64, 10.94) };
        case 'gabledCottage': return { ...site, walk: walk(1.97, 6.43, 9.71) };
        case 'stoneHall': return { ...site, walk: walk(-3.03, 9.14, 13.81) };
        case 'wrapPorch': return { ...site, walk: walk(0.54, 13.41, 17.52) };
        default: return site;
    }
}

// On the court, the main house and its lower wings share a level foundation.
// A side-facing garage has its own orientation. Use its actual opening for the
// driveway and mailbox, including when the house faces a different street.
function place(house: Footprint): Building[] {
    const landmark = landmarkNames.get(house);
    if (landmark) return [placeLandmark(house, landmark)];
    const site: Frontage | undefined = frontages.find(s => s.x === house.x && s.z === house.z);
    if (site) {
        const parts: Building[] = site.parts.map(section => {
            const { width, depth, height, role, roof, eave, hip, ridgeOffset, recess, porchGable, endEntry, entrance, door } = section;
            const centre = yard(house, section.x, section.z);
            const yaw = house.yaw + (section.turn ?? 0) * Math.PI / 2;
            const part = { ...centre, width, depth, height, yaw };
            const style = {
                role, roof, hip, ridgeOffset, eave, recess, porchGable, endEntry, entrance,
                wall: site.wall, baseWall: site.baseWall, shingles: site.roof, design: site.design,
            };
            const drive = door === undefined ? undefined : driveway(part, door, site.width, site);
            return { ...part, style, drive, pad: house };
        });
        const drives = parts.flatMap(part => part.drive ?? []);
        const [drive, other] = drives;
        if (other) drive.apron = [drive.front, drive.paths[0].at(-2)!, other.front];
        if (drive) {
            for (const part of parts) {
                part.pad = drive.front;
                if (part.style?.role === 'home') part.walk = frontWalk(part, drive);
            }
        }
        return parts;
    }
    const key = house.x + ',' + house.z;
    const siteAccess = accesses.get(key);
    const building = { ...house, ...measured.get(key) };
    if (!siteAccess) return [{ ...building, pad: house }];
    const { turn, door, width } = siteAccess;
    const front = turn ? {
        ...building,
        yaw: house.yaw + turn * Math.PI / 2,
        width: turn % 2 ? house.depth : house.width,
        depth: turn % 2 ? house.width : house.depth,
    } : building;
    const drive = driveway(front, door, width, siteAccess);
    return [{ ...front, drive, pad: drive.front }];
}

// These are keyed by the original footprint, including garages on the
// side of a house and corner properties facing the next street over.
const accesses = new Map(entries.map(([x, z, turn, door, u, v, width, light]) => [
    x + ',' + z, { turn, door, entry: { x: u, z: v }, width, light: !!light },
]));

export const buildings = outlines.flatMap(place);
// Lots facing one another can have the same survey point on the road
// centreline. Count the curb cuts on each side, once per shared entrance.
function curbCuts() {
    const entrances = new Map<string, Point & { drive: ReturnType<typeof driveway> }>();
    for (const { x, z, drive } of buildings) {
        if (drive) entrances.set(drive.kerb.x + ',' + drive.kerb.z, { x, z, drive });
    }
    return [...entrances.values()];
}

export const driveEntrances = curbCuts();
export const structures = buildings.flatMap<Structure>(h => h.parts ?? [h]);

export const nearbyBuildings = proximity(buildings, h => {
    let extent = Math.hypot(h.width, h.depth) / 2;
    if (h.parts) for (const part of h.parts) {
        extent = Math.max(extent, distance(h, part) + Math.hypot(part.width, part.depth) / 2);
    }
    if (h.drive) for (const path of h.drive.paths) {
        for (const p of path) extent = Math.max(extent, distance(h, p) + h.drive.width / 2);
    }
    if (h.walk) for (const p of h.walk) extent = Math.max(extent, distance(h, p));
    return extent + 2;
});

export function inside(p: Point, h: Structure & { parts?: Structure[] }, clearance: number): boolean {
    if (h.parts) return h.parts.some(part => inside(p, part, clearance));
    if (h.radius !== undefined) return distance(p, h) < h.radius + clearance;
    const x = p.x - h.x, z = p.z - h.z;
    return Math.abs(x * Math.cos(h.yaw) - z * Math.sin(h.yaw)) < h.width / 2 + clearance &&
        Math.abs(x * Math.sin(h.yaw) + z * Math.cos(h.yaw)) < h.depth / 2 + clearance;
}

function nearPath(p: Point, path: Point[], radius: number) {
    for (let i = 1; i < path.length; i++) {
        const a = path[i - 1], b = path[i];
        const dx = b.x - a.x, dz = b.z - a.z;
        const t = clamp(((p.x - a.x) * dx + (p.z - a.z) * dz) / (dx * dx + dz * dz), 0, 1);
        if ((p.x - a.x - dx * t) ** 2 + (p.z - a.z - dz * t) ** 2 < radius * radius) return true;
    }
    return false;
}

export function onDriveway(p: Point, clearance = 0) {
    for (const h of nearbyBuildings(p)) {
        if (!h.drive) continue;
        if (h.drive.apron.length && contains(p, h.drive.apron)) return true;
        for (const path of h.drive.paths) {
            if (nearPath(p, path, h.drive.width / 2 + clearance)) return true;
        }
    }
    return false;
}

export function clearOfBuildingsAndDrives(p: Point, driveClearance = 0.65) {
    if (inParkingLot(p) || onDriveway(p, driveClearance)) return false;
    return !nearbyBuildings(p).some(h => inside(p, h, 1.2) || (h.walk && nearPath(p, h.walk, 1.15)));
}
