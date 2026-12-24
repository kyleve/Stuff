import { schoolLot } from './schoolSite.ts';
import { landmarks } from './footprints.ts';
import { offset, type Point } from './roads.ts';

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

// The short survey end faces Church Street. Enter the shops from
// the courtyard around the corner, past the two planted islands.
const strip = landmarks.plaza;
export function fromPlaza(x: number, z: number) {
    return offset(strip, -strip.yaw - Math.PI / 2, x, -z);
}

export const plaza = {
    ...strip, yaw: strip.yaw + Math.PI / 2, width: strip.depth, depth: strip.width,
    pad: fromPlaza(0, 6.25), height: 6.1,
};

function plazaPath(points: number[][]) {
    return points.map(([x, z]) => fromPlaza(x, z));
}

function island(x: number, z: number, width: number, depth: number) {
    const a = width / 2, b = depth / 2, r = 0.46;
    return plazaPath([
        [x - a + r, z - b], [x + a - r, z - b], [x + a, z - b + r], [x + a, z + b - r],
        [x + a - r, z + b], [x - a + r, z + b], [x - a, z + b - r], [x - a, z - b + r],
    ]);
}

export const plazaLamp = fromPlaza(-3.71, 24.78);
export const plazaLot = {
    name: 'Church Street plaza',
    location: 'Church Street plaza',
    pose: { ...fromPlaza(-12, 31.6), heading: -plaza.yaw + 0.33 },
    edge: plazaPath([
        [-32.3, 6], [-32.3, 19.4], [-16, 35], [-18.8, 37.9], [-10.9, 46.8], [-8.2, 43.7],
        [-5.1, 41.4], [-0.4, 45.5], [14.5, 30.8], [26.2, 30], [26.2, 6],
    ]),
    islands: [island(-3.75, 23.85, 3.85, 7.15), island(15.9, 25.9, 3.6, 7.3)],
    gaps: [plazaPath([[-19.6, 36.9], [-10.3, 46.2]])],
    stripes: [
        ...Array.from({ length: 17 }, (_, i) => {
            const x = -24.4 + 3.01 * i;
            return plazaPath([[x, 9.4], [x, 14.6]]);
        }),
        ...Array.from({ length: 7 }, (_, i) => {
            const x = 12.4 - 2.06 * i;
            return plazaPath([[x, 32.1 + 2.06 * i], [x - 3.47, 28.63 + 2.06 * i]]);
        }),
    ],
};

interface ParkingArea {
    location: string;
    pose: Point;
    edge: Point[];
    islands?: Point[][];
    gaps: Point[][];
    stripes: Point[][];
}

export const parkingLots: ParkingArea[] = [storeLot, schoolLot, plazaLot];

function contains(p: Point, edge: Point[]) {
    let inside = false;
    for (let i = 0, j = edge.length - 1; i < edge.length; j = i++) {
        const a = edge[j], b = edge[i];
        if ((a.z > p.z) === (b.z > p.z)) continue;
        if (p.x < (p.z - a.z) * (b.x - a.x) / (b.z - a.z) + a.x) inside = !inside;
    }
    return inside;
}

export function lotAt(p: Point) {
    return parkingLots.find(lot => Math.abs(p.x - lot.pose.x) <= 80 && Math.abs(p.z - lot.pose.z) <= 80 &&
        contains(p, lot.edge) && !lot.islands?.some(island => contains(p, island)));
}

export function inParkingLot(p: Point) {
    return lotAt(p) !== undefined;
}
