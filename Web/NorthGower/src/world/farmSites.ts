import { landmarks, type Footprint } from './footprints.ts';
import { offset, type Point } from './roads.ts';

type Hall = Footprint & { kind: 'gambrel' | 'gable' | 'shed' | 'porch'; eave: number };
type Silo = Footprint & { kind: 'silo' | 'bin'; radius: number };
export type FarmPart = Hall | Silo;

function vessel(centre: Point, radius: number, height: number, kind: Silo['kind'] = 'silo'): Silo {
    return { ...centre, width: radius * 2, depth: radius * 2, yaw: 0, radius, height, kind };
}

// The long roof and the projecting bays are square to the farmyard.
// The enclosing survey rectangle takes its angle from the outside corners.
function wing(origin: Point, yaw: number) {
    return (kind: Hall['kind'], x: number, z: number, width: number, depth: number,
        eave: number, height: number, across = false): Hall =>
        ({ ...offset(origin, -yaw, x, -z), yaw: across ? yaw + Math.PI / 2 : yaw, kind, width, depth, eave, height });
}
const highway = wing(landmarks.highwayBarn, -1.681);
const hill = wing(landmarks.hillBarn, landmarks.hillBarn.yaw);

export const farmSites = {
    highwayBarn: [
        highway('gambrel', 9.3, 9.7, 11.8, 44, 2.68, 8.45, true),
        highway('gable', -16.15, 10.55, 18.7, 15.1, 3.95, 10),
        highway('shed', -20.8, -9.1, 16.6, 24.2, 3.71, 5.8),
        highway('porch', 13.65, 19.65, 6.1, 8.7, 3.54, 6.1),
    ],
    highwaySilo: [vessel(landmarks.highwaySilo, 3.1, 25.35)],
    highwayShed: [{ ...landmarks.highwayShed, kind: 'shed', eave: 3.9 }],
    hillBarn: [
        hill('gable', 1.75, 0.6, 11.5, 46, 4.04, 9.8),
        hill('shed', -6.05, -17.45, 4.1, 4.5, 3.08, 4.23),
        // A second tower is visible in both the surface grid and aerial,
        // although the building extract only records the west tower.
        vessel({ x: -699.7, z: 1350.8 }, 2.55, 17.2),
    ],
    hillSilo: [vessel(landmarks.hillSilo, 2.9, 18.8)],
    hillBin: [vessel(landmarks.hillBin, 2.35, 5.2, 'bin')],
    hillShed: [{ ...landmarks.hillShed, kind: 'shed', eave: 4.15 }],
} satisfies Partial<Record<keyof typeof landmarks, FarmPart[]>>;

export function isFarm(name: keyof typeof landmarks): name is keyof typeof farmSites {
    return name in farmSites;
}
