import { landmarks } from './footprints.ts';
import { fenceLine, soccerGoal, type Equipment } from './playingFields.ts';
import { fromHall } from './recreationSite.ts';
import { bearing } from './roads.ts';

const { yaw } = landmarks.taylorHall;
const path = (points: number[][]) => points.map(([x, z]) => fromHall(x, z));
const panels = (height: number, line: number[][]) => fenceLine(path(line), height);
const goal = (x: number, z: number, turn: number, width: number, height: number) =>
    soccerGoal(fromHall(x, z), yaw + turn, width, height, 1.54);

export const tennis = [-10.5, 4.12, 18.75, 33.39];
export const tennisEdge = path([
    [8.8, -114.6], [42.5, -114.1], [42.3, -77.7], [10.4, -78.3], [-20, -78.3], [-19.5, -114.9], [8.8, -114.6],
]);
export const rinkEdge = path([
    [-10.5, -38.3], [-14.9, -38.3], [-17, -40.4], [-16.8, -58.7], [-15.5, -60], [29.8, -59.9],
    [31.7, -58.3], [31.7, -40.1], [30.3, -38.4], [29.2, -38.1], [-9.1, -38.3],
]);
export const boards = fenceLine(rinkEdge, 1.22);

export const courts: Equipment = {
    fencing: [
        ...fenceLine(tennisEdge, 3.73),
        ...tennis.flatMap(x => panels(0.96, [[x - 6.35, -96.7], [x + 6.35, -96.7]])),
    ],
    goals: [
        goal(-78.92, -108.2, 0, 7.34, 2.44), goal(-78.58, -12.2, Math.PI, 7.34, 2.44),
        goal(32.2, 6.4, Math.PI / 2, 5.1, 2.22), goal(87.2, 6.9, -Math.PI / 2, 5.1, 2.22),
    ],
    hoops: [
        { ...fromHall(-5.63, -60.54), yaw }, { ...fromHall(-5.58, -37.81), yaw: yaw + Math.PI },
    ],
    climbers: [],
};

// Only the outfield is an arc. A lower chain link run leads into the
// tall backstop. Leave the surveyed breaks open for side entrances.
export const diamonds: Equipment = {
    fencing: [
        ...panels(1.31, [[141, -78.9], [141.1, -117.6]]),
        ...panels(1.91, [
            [141.1, -117.6], [148.7, -118.2], [161.6, -117.2], [170.3, -115.7], [182.5, -112.5],
            [193.5, -107], [198.4, -103.9], [202.7, -100.5], [205.6, -97.1], [208.8, -92.5],
            [211.2, -86.7], [214, -77.6], [216.3, -63.5], [217.6, -51.5], [217.3, -43.5],
        ]),
        ...panels(1.3, [[217.3, -43.5], [176.9, -43.4], [176.7, -45.6], [175.2, -45.8], [154.8, -45.8]]),
        ...panels(2.41, [[143.5, -78.8], [143.62, -61.4]]),
        ...panels(4.21, [[143.62, -61.4], [143.7, -50.2], [148.2, -46.7], [154, -46.9], [154.8, -45.8]]),
        ...panels(1.31, [[143.9, 6.4], [141.1, 6.3], [141.2, -27.6]]),
        ...panels(1.9, [
            [141.1, -33.9], [147.8, -33.9], [164.4, -31.7], [166.6, -31.4], [176.3, -29.8],
            [181.3, -28.4], [189.3, -24.9], [200, -17.4], [203.1, -13.4], [208.9, -3.8],
            [213.3, 7.7], [216.2, 20.7], [218, 34.7], [218.4, 42.5],
        ]),
        ...panels(1.32, [[218.4, 42.5], [177.8, 42.7], [177.5, 40.4], [155, 39.9]]),
        ...panels(2.26, [[143.9, 6.4], [143.8, 29.5]]),
        ...panels(4.18, [[145.1, 29.9], [144.9, 35.6], [148.5, 39.2], [154.2, 39.1]]),
    ],
    goals: [], hoops: [],
    climbers: [{ ...fromHall(94.61, -38.14), width: 6.5, depth: 5.4, height: 3.3, yaw: yaw + 0.94, cap: 0xdb4821 }],
};

export const swings = [
    [78.22, -25.12, 16.58, 2.64, -0.02, 4], [69.67, -41.53, 9.32, 2.42, 1.39, 2], [76.96, -36.04, 4.98, 2.27, 1.81, 1],
].map(([x, z, width, height, turn, bays]) => ({ ...fromHall(x, z), width, height, depth: 2.12, yaw: yaw + turn, bays }));

function floodlights(x: number, z: number, tops: number[][]) {
    const aim = fromHall(x, z);
    return tops.map(([u, v, height, count]) => {
        const post = fromHall(u, v);
        return { ...post, height, count, yaw: Math.PI - bearing(post, aim) };
    });
}

export const courtLights = [
    ...floodlights(11.5, -96.68, [[-20.9, -106.5, 13.4, 3], [-21, -88.2, 13.5, 3], [43.8, -106.2, 13.5, 3], [43.7, -87.8, 13.5, 3]]),
    ...floodlights(7.4, -49.12, [[-5.7, -62, 8.8, 2], [19.9, -62, 8.9, 2], [-5.5, -37.5, 9, 2], [19.8, -37.7, 8.9, 2]]),
];

export const ballLights = [
    ...floodlights(169, -74, [
        [140.2, -91.8, 13.5, 5], [140.2, -60.7, 13.6, 4], [179.8, -115.6, 13.6, 5],
        [215.8, -83.2, 13.4, 5], [158.6, -43.3, 13.4, 4], [186.9, -42.7, 13.6, 5],
    ]),
    ...floodlights(168, 8, [
        [166, -32.6, 13.6, 4], [189.6, -26.2, 13.6, 4], [208.9, -6.2, 13.8, 4], [216.9, 18, 13.7, 4],
        [140.9, 1.3, 11.7, 4], [138.4, 29, 12.2, 4], [183, 42.5, 11.6, 4], [153.8, 44.2, 11.5, 4],
    ]),
];

export const bleachers = [
    [140.01, -54.6, 1.57, 4], [150.78, -44.09, 3.13, 4],
    [139.62, 21.55, 1.58, 5], [139.69, 36.77, 1.26, 5],
    [146.24, 46.18, 2.54, 5], [157.7, 45.23, 2.95, 5],
].map(([u, v, turn, rows]) => ({
    ...fromHall(u, v), yaw: yaw + turn, width: 4.66, height: 0.14 + rows * 0.31, depth: rows * 0.6, rows,
}));

export const fieldBenches = [
    [141, -61.5, 1.57], [158.1, -44.3, 3.13], [142, 24.5, 1.56], [159.1, 41.6, 3.13],
].map(([u, v, turn]) => ({ ...fromHall(u, v), yaw: yaw + turn, width: 4.53, height: 0.62, depth: 0.44 }));

function hut(x: number, z: number, width: number, depth: number, height: number) {
    return { ...fromHall(x, z), width, height, depth, yaw };
}
export const courtHuts = [hut(-18.4, -30.9, 3.0, 3.12, 2.45), hut(-12.6, 26.1, 4.58, 3.5, 3.46)];
export const ballHuts = [hut(134.45, 21.37, 3.62, 4.1, 2.58)];
export const parkHuts = [...courtHuts, ...ballHuts];
