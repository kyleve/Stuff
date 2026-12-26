import { landmarks } from './footprints.ts';
import { offset } from './roads.ts';

// The long wall with the double doors faces the parking aisle at -x.
// +z points towards Community Way. The courts and parking aisles share this frame.
const hall = landmarks.taylorHall;
export const fromHall = (x: number, z: number) => offset(hall, -hall.yaw, x, -z);
const path = (pairs: number[][]) => pairs.map(([x, z]) => fromHall(x, z));

export const parkSign = { ...fromHall(-93.87, 29.75), yaw: hall.yaw - 0.05, width: 2.64, depth: 0.12, height: 1.47 };

export const hallLot = {
    name: 'Alfred Taylor Recreation Centre',
    location: 'Alfred Taylor Recreation Centre',
    letter: 'R',
    pose: { ...fromHall(-52, 11.7), heading: Math.PI / 2 - hall.yaw },
    edge: path([
        [-106.5, 5.8], [-104, 3.2], [-36, 3.2], [-34.39, 1.8], [-34.54, -32.8], [-28.02, -32.6],
        [-27.83, -15.23], [-13.6, -15.3], [-13.6, -12.1], [-27.8, -12.1], [-27.53, 2.6],
        [-14.1, 2.64], [-14.1, 11.18], [-25.23, 11.18], [-25.23, 20.85], [-12, 20.85], [-12, 22.4],
        [-25.3, 22.4], [-25.3, 28.1], [-24.5, 30.3], [-20.3, 34.1], [-19.2, 37.1], [-41.3, 37.1],
        [-40.4, 33.8], [-36.5, 30.3], [-35.5, 27.9], [-35.5, 23], [-37, 21.2], [-58.4, 21.2],
        [-60.7, 23.3], [-60.7, 30.2], [-56.8, 35.6], [-56.8, 37.9], [-74, 38], [-73.9, 34.2],
        [-69.6, 30.3], [-69.6, 23.7], [-71.6, 21.13], [-105.9, 21.13],
    ]),
    gaps: [],
    stripes: [path([[-42.3, 3.3], [-42.3, 9.03]]), path([[-42.3, 15.45], [-42.3, 21.05]])],
};

// Diagonal yellow hatching marks the clear space at the head of each row.
export const accessHatching = [3.34, 15.47].flatMap(start => Array.from({ length: 6 }, (_, i) => {
    const z = start + i * 0.88;
    return path([[-42.11, z], [-39.88, z + 1.08]]);
}));

export const rinkLot = {
    location: hallLot.location, pose: fromHall(-30, -70), gravel: true, stripes: [], gaps: [],
    edge: path([[-38.2, -31.4], [-38.7, -109.8], [-21.6, -109.7], [-21.4, -32.1], [-23.2, -31.4]]),
};

export const ballLot = {
    location: hallLot.location, pose: fromHall(120.1, 34.9), gravel: true, stripes: [], gaps: [],
    edge: path([
        [113.4, -40.1], [132.2, -40.2], [130.11, -29.34], [130.1, 18], [128.48, 23.37],
        [128.35, 27.8], [138.2, 28.61], [138.5, 45.7], [146.24, 45.9], [147.6, 53.38], [135.9, 54.92],
        [135.15, 65.7], [154, 68.8], [158, 70.4], [135.2, 70.3], [135.24, 80.5], [132.2, 82.5],
        [114.7, 82.38], [112.54, 78.18], [112.82, 55.1], [109, 51.12], [104.7, 49.44], [105, 43.9],
        [110, 43.8], [113.5, 40],
    ]),
};
