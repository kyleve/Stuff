import type { Footprint, landmarks } from './footprints.ts';

export interface Wing extends Footprint {
    roofline?: { type: 'spire' | 'gable'; eave: number } | { type: 'flat' };
}

function spire(plan: Footprint, eave: number) {
    return { ...plan, roofline: { type: 'spire' as const, eave } };
}

function gable(plan: Footprint, eave: number) {
    return { ...plan, roofline: { type: 'gable' as const, eave } };
}

function flat(plan: Footprint): Wing {
    return { ...plan, roofline: { type: 'flat' } };
}

// Each footprint is in the street-facing frame of its building. Share
// the same inset walls across collision, façade geometry and the map.
function wing(left: number, right: number, back: number, front: number, height: number, yaw = 0): Footprint {
    return { x: (left + right) / 2, z: (back + front) / 2, width: right - left, depth: front - back, height, yaw };
}

export const hillHousePlan = {
    front: wing(-7.2, 5.33, 0.2, 8.34, 7.64),
    door: wing(-2.63, 0.75, 8.34, 10.36, 4.76),
    rear: wing(-9.09, 8.27, -9.38, 0.2, 4.64),
};

export const libraryPlan = {
    main: flat(wing(-2.13, 7.29, -9.95, 10.4, 5.07)),
    entrance: flat(wing(-5.34, -2.13, -0.89, 6.21, 4.58)),
};

export const fireHallPlan = {
    east: flat(wing(-18.68, -0.09, -6.91, 6.44, 4.35)),
    west: flat(wing(-0.09, 11.95, -9.66, 6.44, 5.05)),
    office: flat(wing(11.95, 18.68, -9.66, 6.5, 3.8)),
    entrance: flat(wing(11.89, 15.37, 6.5, 8.27, 6.9)),
    tower: flat(wing(-3.53, -0.49, -8.26, -5.84, 11.07)),
};

export const officePlan = {
    wall: flat(wing(-8.85, 8.85, -5.18, 3.27, 3.38)),
    porch: flat(wing(0.4, 3.88, 3.27, 5.1, 3.64)),
};

// The storage barn meets the back of the shop at a small angle.
export const lumberPlan = {
    shop: wing(-12.89, 7.36, 6.61, 19.42, 3.25),
    entry: wing(7.36, 13.17, 6.81, 20.44, 5.38),
    barn: wing(2.37, 11.71, -16.94, 7.1, 7.22, 0.124),
    leanTo: wing(1.05, 9.64, -20.81, -16.48, 3.13, 0.124),
};

export const unitedPlan = {
    nave: gable(wing(-6.91, 5.81, -9.8, 9.04, 12.1), 7.91),
    tower: spire(wing(-3.13, 1.83, 7.04, 11.56, 26.95), 18.88),
};

export const floorPlans: Partial<Record<keyof typeof landmarks, Record<string, Wing>>> = {
    church: unitedPlan,
    lumber: lumberPlan,
    hillHouse: hillHousePlan,
    library: libraryPlan,
    fireHall: fireHallPlan,
    westOffice: officePlan,
};
