import type { Footprint, landmarks } from './footprints.ts';

type Wing = Omit<Footprint, 'yaw'>;

// Each footprint is in the street-facing frame of its building. Share
// the same inset walls across collision, façade geometry and the map.
function wing(left: number, right: number, back: number, front: number, height: number): Wing {
    return { x: (left + right) / 2, z: (back + front) / 2, width: right - left, depth: front - back, height };
}

export const hillHousePlan = {
    front: wing(-7.2, 5.33, 0.2, 8.34, 7.64),
    door: wing(-2.63, 0.75, 8.34, 10.36, 4.76),
    rear: wing(-9.09, 8.27, -9.38, 0.2, 4.64),
};

export const libraryPlan = {
    main: wing(-2.13, 7.29, -9.95, 10.4, 5.07),
    entrance: wing(-5.34, -2.13, -0.89, 6.21, 4.58),
};

export const floorPlans: Partial<Record<keyof typeof landmarks, Record<string, Wing>>> = {
    hillHouse: hillHousePlan,
    library: libraryPlan,
};
