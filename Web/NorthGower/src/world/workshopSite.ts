import { landmarks } from './footprints.ts';
import { offset } from './roads.ts';

// Use the long front of the workshop as the baseline for both
// entrances, the sign, the rails and the aerial beside the porch.
const shop = landmarks.workshop;
export function fromWorkshop(x: number, z: number) {
    return offset(shop, -shop.yaw, x, -z);
}

export const shopYard = {
    location: 'H. O. Wright & Sons', pose: shop, gaps: [], stripes: [],
    edge: [
        [-22.06, -6.89], [-13.28, -6.89], [-9.14, -3.26], [-8.61, -3.26], [-8.61, 6.38], [9.72, 6.38], [10.88, 17.2],
        [9.65, 22.98], [8.67, 26.35], [9.34, 31.27], [1.47, 31.02], [1.94, 26.04],
        [0.68, 24.73], [-1.04, 24.26], [-4.13, 24.48], [-5.93, 25.52], [-6.75, 26.73],
        [-6.35, 30.9], [-12.89, 30.9], [-12.26, 26.58], [-12.5, 14.5], [-14.37, 9.99],
        [-14.3, 6.66], [-19.36, 4.75], [-21.81, 3.15], [-22.45, -2.6],
    ].map(([x, z]) => fromWorkshop(x, z)),
};

// The short parking pad beside the screened porch ends before the
// aerial. The other drive turns around the red house to its rear garage.
export const sideDrives = [
    [[-24.43, 30.8], [-24.05, 24.15], [-23.06, 19.11], [-21.15, 17.56], [-20.95, 23.63], [-20.5, 30.8]],
    [[-37.31, 30.47], [-36.5, 24.17], [-36.86, 11.6], [-38.6, 9.11], [-41.32, 8.82], [-41.61, 3.67],
        [-33.92, 3.67], [-32.99, 8.16], [-33.47, 20.48], [-34.79, 24.74], [-35.86, 26.68], [-34.9, 30.47]],
].map(edge => ({
    location: 'Church Street', pose: shop, gaps: [], stripes: [],
    edge: edge.map(([x, z]) => fromWorkshop(x, z)),
}));

export const pumpSign = { ...fromWorkshop(-0.43, 25.31), yaw: shop.yaw + Math.PI / 2, width: 0.16, depth: 0.16, height: 4.78 };
export const aerial = { ...fromWorkshop(-21.76, 5.59), yaw: shop.yaw, width: 0.72, depth: 0.72, height: 21.54 };
export const rails = [
    [-34.3, -24.16], [-20.49, -19.02], [-16.73, -12.93], [-6.03, 1.31], [9.18, 15.72],
].map(([a, b]) => ({
    ...fromWorkshop((a + b) / 2, 26.59), yaw: shop.yaw, width: b - a, depth: 0.14, height: 1.56,
}));
