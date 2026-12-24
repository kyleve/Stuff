import { landmarks } from './footprints.ts';
import { offset } from './roads.ts';

// The school's long classroom wall runs down the drive. In this frame
// +x points along the parking aisle and +z along the other exit to Church.
const school = landmarks.school;
export function fromSchool(x: number, z: number) {
    return offset(school, -school.yaw, x, -z);
}

const path = (pairs: number[][]) => pairs.map(([x, z]) => fromSchool(x, z));

// Keep the inset at the front open. The road apron extends well inside
// the bounding rectangle of the school at the base of the hillside.
export const wings = [
    [-24.7, -12, -20.5, 5.1, 6.1],  // gym
    [-12, 6.9, -26.9, -15.4, 7.58],
    [6.9, 14.6, -20.7, -15.4, 7.58],
    [-12, 23.7, -15.4, 3.3, 7.58],
    [23.7, 24.4, -6.4, 2.4, 7.5],
    [-16.5, 1.45, 3.3, 15.2, 7.58],
    [1.45, 10, 3.3, 15.2, 7.58, 3.15],   // covered entry
    [-17.4, 1.45, 15.2, 28.2, 7.58],
    [-20.6, -17.4, 15.8, 18.8, 4.3],
].map(([left, right, back, front, height, base = -2]) => {
    const x = (left + right) / 2, z = (back + front) / 2;
    const width = right - left, depth = front - back;
    const footprint = { ...fromSchool(x, z), width, depth, height, yaw: school.yaw };
    return { x, z, width, depth, height, base, footprint };
});

const northBays = Array.from({ length: 13 }, (_, i) => {
    const x = 39.4 + i * 3;
    return path([[x, 1.4], [x + 2.36, 5.81]]);
});
const southBays = Array.from({ length: 17 }, (_, i) => {
    const x = 22.97 + i * 2.59;
    return path([[x, 14.8], [x, 20.1]]);
});

export const schoolLot = {
    name: 'North Gower/Marlborough Public School',
    location: 'North Gower P.S.',
    letter: 'S',
    pose: { ...fromSchool(52, 10), heading: -school.yaw - Math.PI / 2 },
    edge: path([
        [25.3, 1], [76, 1], [80.2, 3.9], [83.2, 5], [87, 5.5], [91, 5], [94, 4],
        [94, 8.3], [70, 23.6], [71.6, 19.5], [71, 17.4], [68.5, 15.5], [66, 14.5],
        [64.5, 14.6], [64.5, 20.4], [22.9, 20.4], [21.5, 20.9], [21.1, 22],
        [21.1, 41.6], [21.6, 44.2], [23, 46.2], [24.2, 46.7], [28, 45.2],
        [29.3, 49.5], [5, 64.6], [4.4, 59.8], [8.9, 56.4], [10.9, 54.4], [11.9, 51],
        [12.2, 14.6], [13, 12.2], [15.6, 9.8], [19.5, 7.8], [24.1, 6.5], [25.2, 5.4],
    ]),
    gaps: [path([[2, 60.2], [30.3, 43.1]]), path([[67.7, 20.5], [97, 2.8]])],
    stripes: [
        ...northBays, ...southBays,
        path([[11.9, 50.1], [12.2, 14.6], [13, 12.2], [15.6, 9.8], [19.5, 7.8], [24.1, 6.5], [25.2, 5.4], [25.3, 1.2]]),
        path([[21.3, 42], [21.3, 22], [22, 20.6], [23, 20.1], [64.4, 20.1]]),
        path([[39.2, 1.4], [75.4, 1.4], [79, 4.5], [84.5, 6]]),
    ],
};

export const schoolPaving = [
    path([[10, 3], [25.7, 3], [25.4, 5.5], [24.3, 6.9], [19.7, 8.2], [16, 10.2], [13.3, 12.5],
        [12.5, 14.8], [12.2, 46], [10.5, 46], [10.4, 16], [9, 15]]),
    path([[-26.6, -41], [13, -41], [24.4, -38], [30, -16.4], [37.8, -12], [39.4, 2.4],
        [24, 2.8], [23, -15], [14, -15], [14, -20], [6, -20], [6, -26], [-11, -26],
        [-11, -20], [-26.6, -20]]),
    path([[-25, -5], [-34, 1], [-29, 7], [-22, 10], [-17, 15], [-16, 4], [-22, 4]]),
];
export const playAreas = [
    path([[39, -14.1], [59.6, -15.8], [60, -0.4], [39, -0.2]]),
    path([[-76, -26], [-67, -33], [-49, -23], [-53, -15], [-68, -17]]),
];
export const schoolSign = { ...fromSchool(41, 31.3), yaw: school.yaw + 0.545, width: 3.1, depth: 0.48, height: 2.3 };
export const flagpole = fromSchool(26.3, 38.1);
