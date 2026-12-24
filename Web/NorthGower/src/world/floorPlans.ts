import type { Footprint, landmarks } from './footprints.ts';

export interface Wing extends Footprint {
    roofline?: { type: 'spire' | 'gable'; eave: number } | { type: 'flat' } |
        { type: 'profile'; points: [x: number, height: number][] };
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

function column(x: number, z: number) {
    return wing(x - 0.14, x + 0.14, z - 0.14, z + 0.14, 2.68);
}

export const shelterPlan = {
    nw: column(-4.34, -2.91), ne: column(4.34, -2.91),
    sw: column(-4.34, 2.91), se: column(4.34, 2.91),
    north: column(0, -3.54), south: column(0, 3.54),
    left: wing(-3.58, -1.12, -0.86, 0.86, 0.82),
    right: wing(1.12, 3.58, -0.86, 0.86, 0.82),
};
export const porchPlan = {
    first: column(-1.23, -6.39), middle: column(-1.23, 0), last: column(-1.23, 6.39),
};

export const taylorPlan = {
    main: { ...wing(-14.03, 15.22, -19.41, 18.11, 9.23), eave: 3.23 },
    entry: wing(-15.55, -14.03, -0.1, 18.11, 2.61),
    lobby: wing(-15.55, -8.81, 18.11, 19.75, 2.58),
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

export const doubleGalleryPlan = {
    main: wing(-5.87, 4.26, -1.26, 5.23, 8.52),
    back: gable(wing(-0.09, 5.86, -6.43, 1.89, 7.08), 5.61),
    leanTo: wing(-5.87, -0.09, -6.51, -1.26, 5.67),
    porch: wing(-4.65, 3.11, 5.23, 8.03, 5.84),
};

export const whiteGablePlan = {
    front: gable(wing(-4.91, 1.81, -5.91, 7.64, 8.22), 4.98),
    porch: wing(-4.91, 1.81, 7.64, 9.72, 3.61),
    back: gable(wing(-1.48, 5.03, -9.73, -3.26, 5.31), 3.32),
};

export const unitedPlan = {
    nave: gable(wing(-6.91, 5.81, -9.8, 9.04, 12.1), 7.91),
    tower: spire(wing(-3.13, 1.83, 7.04, 11.56, 26.95), 18.88),
};

export const trinityPlan = {
    nave: gable(wing(-4.46, 6.8, -8.72, 15.98, 10.08), 4.07),
    tower: spire(wing(-0.95, 3.21, 15.96, 20.44, 25.82), 15.41),
    annex: gable(wing(-7.54, 0.03, -16.93, -6.25, 5.19), 2.82),
    passage: gable(wing(-6.14, -4.38, -6.26, 1.08, 3.96), 2.92),
    porch: gable(wing(6.8, 8.31, -6.27, -3.79, 3.85), 3.03),
};

export const workshopPlan = {
    shop: flat(wing(-8.72, 7.85, -3.22, 6.63, 3.36)),
    rear: flat(wing(2.67, 5.49, -5.67, -3.22, 3.07)),
};

export const screenedPlan = {
    main: gable(wing(-3.43, 2.53, -1.1, 6.99, 8.32), 5.22),
    porch: wing(-3.43, 2.07, 6.99, 9.32, 3.49),
    rear: gable(wing(-3.43, 1.34, -8.46, -1.1, 4.45), 3.02),
};

export const verandaPlan = {
    main: wing(-5.21, 5.21, -2.1, 5.15, 8.3),
    porch: wing(-5.21, 4.64, 5.15, 7.49, 3.86),
    rear: wing(-3.73, 3.66, -6.47, -2.1, 4.8),
};

export const bayPlan = {
    main: wing(-5.21, 4.21, -1.08, 5.86, 8.94),
    bay: gable(wing(-5.21, -0.62, 5.86, 7.67, 8.37), 6.28),
    windows: wing(-4.58, -1.37, 7.67, 8.35, 6.11),
    porch: wing(-0.62, 4.21, 5.86, 7.56, 3.25),
    rear: gable(wing(-5.21, 2.32, -7.48, -1.08, 4.74), 3.16),
};

export const twinPlan = {
    front: wing(-4.94, 6.12, -1.38, 6.75, 7.1),
    rear: gable(wing(-4.94, 1.14, -6.17, -1.38, 6.46), 4.47),
};

export const pizzaPlan = {
    front: flat(wing(-5.4, 6.6, -1.58, 6.87, 7.1)),
    rear: flat(wing(-4.77, 4.59, -6.46, -1.58, 3.2)),
    terrace: flat(wing(-5.4, 6.6, 6.87, 8.42, 0.52)),
};

export const kitchenPlan = { main: flat(wing(-4.7, 4.7, -8.05, 8.05, 3.2)) };

export const kellyPlan = {
    house: wing(-3.61, 3.71, -3.17, 7.01, 10.42),
    side: wing(-5.59, -3.61, -3.17, 2.13, 7.34),
    balcony: wing(-5.59, -3.61, 2.13, 9.04, 7.34),
    porch: wing(-3.61, -0.26, 7.01, 9.04, 7.34),
    bay: wing(-0.26, 3.71, 7.01, 9.04, 9.68),
    back: wing(-6.12, 5.11, -9.49, -3.17, 5.24),
};

export const beggsPlan = {
    gable: gable(wing(-5.19, -0.12, 0.07, 8.01, 7.06), 4.37),
    bay: wing(-3.98, -1.32, 8.01, 9, 3.55),
    house: wing(-0.12, 3.29, -0.59, 5.83, 7.05),
    veranda: wing(-0.12, 5.02, 5.83, 7.91, 3.64),
    side: wing(3.29, 5.02, -0.18, 5.83, 3.71),
    back: gable(wing(-1.61, 3.77, -7.11, -0.17, 5.4), 3.32),
};

export const creekHousePlan = {
    house: wing(-3.59, 4.64, -5.4, 1.08, 7.73),
    gable: gable(wing(-1.34, 4.65, 1.08, 6.98, 7.68), 4.42),
    veranda: wing(-3.32, -1.34, 1.08, 6.23, 3.74),
    back: wing(0.67, 4.59, -7.69, -5.4, 4.16),
};

export const garagePlan = {
    shop: gable(wing(-5.59, 4.48, -3.54, 12.63, 4.59), 2.94),
    bay: gable(wing(-5.59, 4.48, -13.13, -3.54, 5.23), 3.62),
    sign: flat(wing(6.99, 7.25, 13.48, 13.74, 5.27)),
};

export const innPlan = {
    main: wing(-8.72, 4.67, -3.93, 9.12, 12.02),
    back: gable(wing(0.02, 6.65, -10.5, -3.93, 8.16), 4.67),
    shop: flat(wing(4.67, 7.52, -3.08, 9.98, 3.11)),
    door: flat(wing(2.92, 4.67, 9.12, 9.98, 3.11)),
};

export const gambrelPlan = {
    main: wing(-4.68, 5.1, -2.59, 4.83, 6.84),
    porch: wing(-1.71, 2.4, 4.83, 6.4, 3.71),
    westRail: flat(wing(-4.84, -0.51, 7.35, 7.48, 0.87)),
    eastRail: flat(wing(1.21, 5.31, 7.35, 7.48, 0.87)),
    leanTo: wing(-0.72, 5.09, -5.76, -2.59, 3.23),
};

export const pairedPlan = {
    left: wing(-7.64, 0.82, 0.73, 9.1, 9.69),
    right: wing(0.82, 8.19, -1.22, 7.12, 9.58),
    veranda: wing(0.82, 8.19, 7.12, 9.16, 3.79),
    back: flat(wing(-1.78, 6.49, -8.57, -1.22, 7.18)),
    link: flat(wing(-7.26, 0.82, -4.63, 0.73, 6.98)),
};

export const floorPlans: Partial<Record<keyof typeof landmarks, Record<string, Wing>>> = {
    kelly: kellyPlan,
    beggs: beggsPlan,
    creekHouse: creekHousePlan,
    oldGarage: garagePlan,
    cornerInn: innPlan,
    gambrelCottage: gambrelPlan,
    pairedHips: pairedPlan,
    twinDoors: twinPlan,
    pizzeria: pizzaPlan,
    kitchen: kitchenPlan,
    workshop: workshopPlan,
    screened: screenedPlan,
    veranda: verandaPlan,
    bay: bayPlan,
    church: unitedPlan,
    taylorHall: taylorPlan,
    picnicShelter: shelterPlan,
    ballPorch: porchPlan,
    trinity: trinityPlan,
    doubleGallery: doubleGalleryPlan,
    whiteGable: whiteGablePlan,
    lumber: lumberPlan,
    hillHouse: hillHousePlan,
    library: libraryPlan,
    fireHall: fireHallPlan,
    westOffice: officePlan,
};
