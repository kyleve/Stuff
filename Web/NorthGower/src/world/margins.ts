import { deckAt } from './bridges.ts';
import { onDriveway } from './buildings.ts';
import { inParkingLot } from './parking.ts';
import { proximity } from './proximity.ts';
import { turnApron } from './refuges.ts';
import { contains, distance, mix, nearPavement, nearestRoad, type Point } from './roads.ts';
import { onApron } from './turns.ts';
import { walkways } from './walkways.ts';

// The survey describes a typical width per street, but at shops and on
// long curves the pavement can reach several metres past that width.
// Tie each curb to the street it faces. Adjacent slabs share their ends.
function street(p: Point) {
    const centre = nearestRoad(p);
    const inset = centre.road.width / 2 - 0.76;
    return mix(centre, p, Math.min(1, inset / centre.distance));
}

export const margins = walkways.flatMap(({ curb, corners }) => {
    if (!curb) return [];
    // Direct every edge with the asphalt on the left.
    const [a, b] = curb === 'left' ? [corners[0], corners[3]] : [corners[2], corners[1]];
    const edge = [a, b, street(b), street(a)];
    const mid = mix(a, b, 0.5);
    return [{ ...mid, edge, radius: Math.max(...edge.map(p => distance(p, mid))) }];
});

const nearby = proximity(margins, p => p.radius);

export function alongCurb(p: Point) {
    return nearby(p).some(strip => contains(p, strip.edge));
}

export function onStreet(p: Point, clearance: number) {
    return nearPavement(p, clearance) || alongCurb(p) || onApron(p, clearance);
}

export const drivingClearance = 0.35;

export function onHardSurface(p: Point) {
    return onStreet(p, drivingClearance) || deckAt(p) !== undefined || contains(p, turnApron) || inParkingLot(p) || onDriveway(p);
}
