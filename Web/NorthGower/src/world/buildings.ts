import { landmarks, outlines, type Footprint } from './footprints.ts';
import frontages from './data/frontages.json' with { type: 'json' };
import { grocery, inParkingLot } from './parking.ts';
import { proximity } from './proximity.ts';
import { randomAt } from './random.ts';
import { clamp, distance, mix, nearestRoad, offset, roadBarrier, type Point } from './roads.ts';

export function yard(house: Footprint, x: number, z: number) {
    return offset(house, -house.yaw, x, -z);
}

interface Section extends Omit<Footprint, 'yaw'> {
    role: string;
    roof: string;
    door?: number;
    turn?: number;
    porchGable?: number;
    endEntry?: boolean;
}

interface Frontage extends Point {
    roof: string;
    wall: string;
    entry: Point;
    width: number;
    parts: Section[];
    branch?: Point[];
    light?: boolean;
    twin?: boolean;
}

function driveway(house: Footprint, door: number, width: number, site?: Frontage) {
    const front = yard(house, door, house.depth / 2);
    const road = nearestRoad(site?.entry ?? front);
    if (!site && road.distance <= road.road.width / 2 + 3) return;
    const reach = distance(road, front);
    const kerb = mix(road, front, (road.road.width / 2 - 0.26) / reach);
    const paths = [[kerb, front]];
    if (site?.branch) paths.push([mix(front, kerb, 0.35), ...site.branch]);
    return { door, front, kerb, width, paths, light: site?.light, twin: site?.twin };
}

export interface Building extends Footprint {
    pad: Point;
    landmark?: keyof typeof landmarks;
    drive?: ReturnType<typeof driveway>;
    style?: Pick<Section, 'role' | 'roof' | 'porchGable' | 'endEntry'> & { wall: string; shingles: string };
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
    return { garageWidth, bays, spacing, slot, bay };
}

function frontWalk(house: Building, drive: NonNullable<Building['drive']>) {
    const { slot, bay } = facade(house);
    const step = yard(house, bay(slot), house.depth / 2);
    const { front, kerb } = drive;
    const join = mix(front, kerb, Math.min(0.56, 3.6 / distance(front, kerb)));
    const run = (join.x - step.x) * Math.sin(house.yaw) + (join.z - step.z) * Math.cos(house.yaw);
    return [step, yard(house, bay(slot), house.depth / 2 + Math.max(3.3, run)), join];
}

// On the court, the main house and its lower wings share a level foundation.
// A side-facing garage has its own orientation. Use its actual opening for the
// driveway and mailbox, including when the house faces a different street.
function place(house: Footprint): Building[] {
    if (house === landmarks.grocery) return [{ ...grocery, landmark: 'grocery' }];
    if (house === landmarks.craigHouse) {
        const pad = yard(house, -2.3, 7.3);
        const walk = [yard(house, 2.55, 6.32), yard(house, 2.55, 10.48)];
        return [{ ...house, pad, walk, landmark: 'craigHouse' }];
    }
    if (house === landmarks.church) {
        // The tower faces Church Street. A quarter turn with exchanged extents
        // preserves the original walls on the map and in the collision model.
        const front = { ...house, width: house.depth, depth: house.width, yaw: house.yaw + Math.PI / 2 };
        const walk = [yard(front, 0, 10), yard(front, 0, 22.85)];
        return [{ ...front, pad: house, walk, landmark: 'church' }];
    }
    const site: Frontage | undefined = frontages.find(s => s.x === house.x && s.z === house.z);
    if (site) {
        const parts: Building[] = site.parts.map(section => {
            const { width, depth, height, role, roof, porchGable, endEntry, door } = section;
            const centre = yard(house, section.x, section.z);
            const yaw = house.yaw + (section.turn ?? 0) * Math.PI / 2;
            const part = { ...centre, width, depth, height, yaw };
            const style = { role, roof, porchGable, endEntry, wall: site.wall, shingles: site.roof };
            const drive = door === undefined ? undefined : driveway(part, door, site.width, site);
            return { ...part, style, drive, pad: house };
        });
        const drive = parts.find(part => part.drive)?.drive;
        if (drive) {
            for (const part of parts) {
                part.pad = drive.front;
                if (part.style?.role === 'home') part.walk = frontWalk(part, drive);
            }
        }
        return parts;
    }
    return [{ ...house, pad: house }];
}

// Lay out walls first. A straight shot from a plausible garage door to the
// road can pass through a neighbour or land behind a bridge rail. Try the
// other end of the façade before omitting that inferred garage and drive.
function layout() {
    const sites = outlines.flatMap(place);
    const walls = proximity(sites, h => Math.hypot(h.width, h.depth) / 2 + 3);
    function clear(house: Building, { kerb, front, width }: NonNullable<Building['drive']>) {
        const length = distance(kerb, front);
        for (let d = 0; d < length; d += 0.4) {
            const p = mix(kerb, front, d / length);
            if (roadBarrier(p)) return false;
            for (const wall of walls(p)) {
                if (wall === house) {
                    // The final metre of paving is meant to meet the garage.
                    if (length - d > 1.1 && inside(p, house, 0.85)) return false;
                } else if (inside(p, wall, width / 2)) return false;
            }
        }
        return true;
    }
    for (const house of sites) {
        if (house.style || house.landmark || house.width <= 11 || house.depth <= 6 || nearestRoad(house).distance >= 62) continue;
        const side = randomAt(house)() > 0.5 ? 1 : -1;
        const door = side * (house.width / 2 - 3.6);
        for (const bay of [door, -door]) {
            const drive = driveway(house, bay, house.width > 16 ? 5.5 : 3.6);
            if (!drive || !clear(house, drive)) continue;
            house.drive = drive;
            house.pad = drive.front;
            break;
        }
    }
    return sites;
}

export const buildings = layout();

export const nearbyBuildings = proximity(buildings, h => {
    let extent = Math.hypot(h.width, h.depth) / 2;
    if (h.drive) for (const path of h.drive.paths) {
        for (const p of path) extent = Math.max(extent, distance(h, p) + h.drive.width / 2);
    }
    if (h.walk) for (const p of h.walk) extent = Math.max(extent, distance(h, p));
    return extent + 2;
});

export function inside(p: Point, h: Footprint, clearance: number) {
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
        for (const path of h.drive.paths) {
            if (nearPath(p, path, h.drive.width / 2 + clearance)) return true;
        }
    }
    return false;
}

export function clearOfBuildingsAndDrives(p: Point) {
    if (inParkingLot(p) || onDriveway(p, 0.65)) return false;
    return !nearbyBuildings(p).some(h => inside(p, h, 1.2) || (h.walk && nearPath(p, h.walk, 1.15)));
}
