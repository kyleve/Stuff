import { schoolLot } from './schoolSite.ts';
import { landmarks } from './footprints.ts';
import { nearestRoad, offset, type Point } from './roads.ts';

// The surveyed rectangle faces Andrew Street. The shop entrance is on
// the long wall, looking across the north lot towards Fourth Line Road.
const outline = landmarks.grocery;
const facing = Math.PI / 2 - outline.yaw;
export function fromStore(right: number, out: number) {
    return offset(outline, facing, right, -out);
}

export const grocery = {
    ...outline, width: outline.depth, depth: outline.width, yaw: -facing, pad: fromStore(4, outline.width / 2),
};

export const storeLot = {
    name: 'Mulligan’s parking lot',
    location: 'Mulligan’s Grocery',
    letter: 'P',
    gaps: [[fromStore(-6, 52.42), fromStore(13, 52.42)]],
    stripes: Array.from({ length: 9 }, (_, i) => {
        const x = -7.4 + 3.05 * i;
        return [fromStore(x, 8), fromStore(x, 13.3)];
    }),
    pose: { ...fromStore(10, 32), heading: 0 },
    // Keep both shoulders connected to the forecourt. The grass at the
    // corner holds the street blades and the stop sign on Andrew Street.
    edge: [
        [-17, 5.7], [22, 5.7], [21.8, 42], [17.4, 47.6], [14.3, 48.2],
        [12.2, 52.3], [-5.1, 52.3], [-8.3, 47.8], [-9.4, 45.5], [-10, 17], [-17, 13.8],
    ].map(([x, z]) => fromStore(x, z)),
};

export const parkingLots = [storeLot, schoolLot];

function contains(p: Point, { pose, edge }: typeof storeLot) {
    if (Math.abs(p.x - pose.x) > 80 || Math.abs(p.z - pose.z) > 80) return false;
    let inside = false;
    for (let i = 0, j = edge.length - 1; i < edge.length; j = i++) {
        const a = edge[j], b = edge[i];
        if ((a.z > p.z) === (b.z > p.z)) continue;
        if (p.x < (p.z - a.z) * (b.x - a.x) / (b.z - a.z) + a.x) inside = !inside;
    }
    return inside;
}

export function inParkingLot(p: Point) {
    return parkingLots.some(lot => contains(p, lot));
}

export function locationName(p: Point) {
    return parkingLots.find(lot => contains(p, lot))?.location ?? nearestRoad(p).road.name;
}
