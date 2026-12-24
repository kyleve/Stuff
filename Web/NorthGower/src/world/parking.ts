import { shopYard, sideDrives } from './workshopSite.ts';
import { ballLot, hallLot, rinkLot } from './recreationSite.ts';
import { schoolLot } from './schoolSite.ts';
import { landmarks } from './footprints.ts';
import { contains, distance, offset, type Point } from './roads.ts';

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
    gravel?: boolean;
    pose: Point;
    edge: Point[];
    islands?: Point[][];
    gaps: Point[][];
    stripes: Point[][];
}

// Small public forecourts have their own boundary and paint, but no
// private garage, mailbox or extra pin obscuring a nearby intersection.
function apron(site: Point & { yaw: number }, location: string, edge: number[][], stripes: number[][][]) {
    const path = (line: number[][]) => line.map(([x, z]) => offset(site, -site.yaw, x, -z));
    return { location, pose: site, edge: path(edge), stripes: stripes.map(path), gaps: [] };
}

// The two unmarked surfaces across Fourth Line from Andrew share
// an entrance along the sidewalk. The older asphalt ends at the seam.
const inn = landmarks.cornerInn;
const innLot = apron(inn, 'Fourth Line opposite Andrew Street', [
    [-2.09, 9.02], [2.99, 9.02], [2.99, 9.88], [7.42, 9.88], [7.42, -3.04],
    [6.59, -3.04], [6.59, -10.1], [10.73, -12.91], [12.84, -19.06], [28.97, -19.88],
    [29.04, 15.57], [2.81, 15.46], [-2.09, 12.23],
], []);
const overflow = apron(inn, innLot.location, [
    [28.97, -19.88], [31.47, -31.77], [44.56, -32.75], [43.31, -10.83],
    [45.32, -3.58], [44.87, 10.6], [42.73, 15.65], [29.04, 15.57],
], []);

const garage = apron(landmarks.oldGarage, 'Fourth Line opposite the library', [
    [-6.54, 12.4], [4.37, 12.4], [4.37, -12.78], [8.69, -14.28], [8.83, -24.71],
    [15.18, -24.09], [15.04, -4.67], [14.56, 3.99], [16.52, 11.78], [16.93, 19.77],
    [-6.37, 19.69],
], []);

const library = apron(landmarks.library, 'North Gower Library', [
    [-5.6, 6.1], [-2.04, 6.1], [-2.04, 10.24], [7.24, 10.24], [7.24, 16.1],
    [6.2, 20.4], [-5.64, 20.4],
], [
    ...[-2.07, 0.97, 4.01, 7.05].map(x => [[x, 11.02], [x, 15.84]]),
    ...Array.from({ length: 6 }, (_, i) => [[-5.54, 8.5 + i * 1.15], [-2.24, 9.78 + i * 1.15]]),
]);

const station = landmarks.fireHall;
export const stationFlag = offset(station, -station.yaw, 16.56, -7.66);
export const stationLight = offset(station, -station.yaw, 27.65, -19.5);
const forecourt = apron(station, 'Fire Station 83', [
    [-21.3, -5.74], [-18.44, -5.74], [-18.44, 6.31], [18.5, 6.31], [18.5, -0.6],
    [24.08, -0.6], [24.08, 6.89], [41.9, 6.89], [41.9, 15.1], [38.83, 15.3],
    [38.83, 22.98], [31.8, 22.98], [31.8, 17.1], [22.42, 17.1], [22.42, 22.98],
    [-18.98, 22.98], [-21.3, 21.15],
], [
    ...[-18.18, -12.1, -6.27, -0.12, 6.15, 11.71, 15.81, 18.55].map(x => [[x, 6.7], [x, 12.28]]),
    ...[25.3, 28.4, 31.5, 37.04, 40.14].map(x => [[x, 7.46], [x, 12.4]]),
]);

const galleryLane = apron(landmarks.doubleGallery, 'Roger Stevens Drive', [
    [-11.97, -13.24], [-5.91, -13.21], [-5.84, 5.14], [-4.89, 5.3],
    [-4.78, 10.08], [-7.69, 10.47], [-12.76, 10.05], [-12.35, 6.95],
], []);

const lumber = apron(landmarks.lumber, 'Perkins Lumber', [
    [-13.38, 18.9], [12.87, 18.9], [12.87, 5.02], [10.11, -16.62],
    [16.74, -18.13], [34.06, -17.63], [34.25, 0.45], [45.3, 0.78], [46.65, 20.96],
    [42.56, 24.64], [37.82, 25.55], [36.23, 30.16], [19.21, 29.15], [16.63, 26.21],
    [13.33, 25.22], [9.44, 24.04], [-5.26, 23.15], [-13.51, 21.4],
], []);

// The narrow lane alongside the terrace opens out behind the kitchen.
// Leave the grass and the common staircase at the corner intact.
const pizza = landmarks.pizzeria;
const pizzaLane = apron(pizza, 'Fourth Line pizza shop', [
    [-5.63, 6.8], [6.55, 6.8], [6.55, -1.63], [4.34, -1.63], [3.85, -24.5],
    [7.04, -25.71], [24.98, -25.98], [23.96, -11.42], [11.18, -10.71],
    [11.34, 3.57], [10.01, 7.35], [9.99, 13.53], [6.37, 13.53], [6.37, 9.14], [-5.63, 9.14],
], []);

const parish = landmarks.trinity;
export const parishSign = {
    ...offset(parish, -parish.yaw, -2.51, -46.06),
    yaw: parish.yaw + Math.PI / 2 - 0.13, width: 2.04, depth: 0.16, height: 2.14,
};

const parishYard = apron(parish, 'Holy Trinity Anglican Church', [
    [12.5, 51.82], [14.3, 47.74], [14.39, 38.01], [12.2, 32.7], [9.24, 29.45],
    [4.07, 28.16], [-3.04, 28.31], [-4.22, 26.71], [-4.02, 23.97], [-1.47, 21.34],
    [0.08, 20.21], [2.38, 20.21], [4.72, 21.65], [9.08, 20.96],
    [10.05, 18.3], [9.96, 0.67], [8.29, -3.66], [8.14, -6.43], [7.53, -9.72], [5.94, -10.79],
    [1.55, -11.43], [-0.37, -13.81], [0.95, -20.54], [3.68, -22.87], [8.83, -23.42],
    [15.23, -20.14], [16.7, -14.56], [16.21, -2.1], [15.06, 16.14],
    [15.23, 20.51], [18.44, 26.87], [18.64, 31.73], [18.03, 38.52], [18.14, 47.21], [20.08, 51.53],
], []);

// Both gravel entrances connect in front of the high barn. The
// grass between them holds two mature trees and falls towards the road.
const strattonYard = apron(landmarks.strattonBarn, 'Prince of Wales Drive', [
    [29.21, 46.37], [30.84, 42.41], [31.77, 38.63], [32.07, 33.04], [31.1, 28.27], [28.61, 25.17],
    [24.3, 23.49], [17.61, 22.42], [10.28, 22.76], [5.8, 24.05], [0.6, 27.7], [-2.09, 32.05],
    [-2.24, 40.06], [-1.01, 46.08], [1.17, 51.2], [5.03, 54.38], [-9.9, 59.43], [-6.56, 52.4],
    [-7.69, 43.79], [-9.58, 33.17], [-11.21, 25.33], [-14.1, 23.36], [-20.94, 24.81], [-21.17, 20.1],
    [-18.82, 16], [-19.18, 10.35], [-25.55, 1.38], [-30.9, -11.85], [-33.82, -29.06], [-30.2, -29.12],
    [-26.78, -10], [-21.5, -0.75], [-14.55, 2.57], [-12.13, 9.19], [-9.24, 13.2], [-4.2, 17.89],
    [3.25, 20.23], [8.93, 18.78], [12.41, 15.75], [14.17, 9.52], [14.77, 3.54], [16.96, -4.64],
    [17.72, -13.9], [20.04, -13.51], [19.68, -3.58], [26.07, -6.17], [35.47, -10.82], [38.81, -17.7],
    [38.51, -24.41], [41.59, -25.13], [41.86, -15.23], [38.73, -9.32], [35.36, -6.12], [23.16, 1.16],
    [18.46, 3.77], [18.17, 9.77], [15.97, 17.44], [27.27, 19.85], [33.83, 23.86], [36.11, 29.48],
    [37.08, 36.46], [39.38, 42.58],
], []);

// The entrance opposite Stratton splits into an upper gravel yard,
// a lane to the field and a branch downhill to the long arch.
const storage = apron({ x: -165, z: -1300, yaw: 0 }, 'Echo Farm Storage', [
    [100.6, 49], [96.3, 51.8], [91.6, 52.9], [79.2, 51], [71.5, 49.6], [72.3, 35], [77, 30], [82, 3], [83.5, -9],
    [87.5, -27], [88.8, -55], [90.5, -78], [64, -82.7], [45.4, -95.9], [36.1, -105.1], [7, -90.1], [-23.8, -70],
    [-26.5, -58.4], [-39.7, -53.5], [-36.8, -21.8], [-41.3, 4.5], [-43.7, 11.4], [-42.2, 19.9], [-34.2, 30.8],
    [-40.8, 32.6], [-51.6, 28.3], [-55.9, 22.7], [-53.8, -25.6], [-78, -34.2], [-115.1, -19], [-120.4, -0.1],
    [-99.2, 27.5], [-87.6, 36.7], [-72.4, 34.5], [-65.6, 35], [-55.8, 42], [-54, 48.8], [-55.6, 54.7], [-55.1, 65.9],
    [-54.3, 64.3], [-52, 74.4], [-35, 82.2], [-23.8, 74.9], [-32.2, 66.5], [-33.8, 60.3], [-41.9, 53.6],
    [-46.6, 48.2], [-41.2, 45.9], [-24.7, 49.6], [-8.7, 51.4], [1.4, 53.3], [3.8, 61.7], [5.8, 81], [14.4, 82.3],
    [16, 79.9], [37, 72.9], [56.3, 75.8], [69.8, 69.9], [69.8, 67], [74.4, 61.8], [82.7, 61], [89.5, 61.9],
    [93.6, 64.8], [96, 69.4], [96.5, 70.1],
], []);

const areas: ParkingArea[] = [
    storeLot, schoolLot, hallLot, rinkLot, ballLot, plazaLot, library, garage, forecourt, lumber, pizzaLane, shopYard, ...sideDrives,
    { ...strattonYard, gravel: true }, { ...storage, gravel: true },
    galleryLane, innLot, { ...overflow, gravel: true }, { ...parishYard, gravel: true },
];

// The west loop of the storage yard is over 100 m from the centre.
// Use the same extent for drawing the gravel and testing traction.
export const parkingLots = areas.map(lot => ({
    ...lot, radius: Math.max(...lot.edge.map(p => distance(p, lot.pose))),
}));

export function lotAt(p: Point) {
    return parkingLots.find(lot => Math.abs(p.x - lot.pose.x) <= lot.radius && Math.abs(p.z - lot.pose.z) <= lot.radius &&
        contains(p, lot.edge) && !lot.islands?.some(island => contains(p, island)));
}

export function inParkingLot(p: Point) {
    return lotAt(p) !== undefined;
}
