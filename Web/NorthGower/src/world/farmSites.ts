import { landmarks, type Footprint } from './footprints.ts';
import { offset, type Point } from './roads.ts';

// From left eave to right eave in the building's own axes. The two
// slopes on the long side of the red gable continue above the lean-to.
type Profile = [x: number, height: number][];
type Hall = Footprint & { kind: 'gambrel' | 'gable' | 'shed' | 'porch'; profile: Profile };
type Silo = Footprint & { kind: 'silo' | 'bin'; radius: number; eave: number };
export type FarmPart = Hall | Silo;

function vessel(centre: Point, radius: number, eave: number, height: number, kind: Silo['kind'] = 'silo'): Silo {
    return { ...centre, width: radius * 2, depth: radius * 2, yaw: 0, radius, eave, height, kind };
}

function shed(site: Footprint, eave: number): Hall {
    const x = site.width / 2;
    return { ...site, kind: 'shed', profile: [[-x, eave], [0, site.height], [x, eave]] };
}

// The long roof and the projecting bays are square to the farmyard.
// The enclosing survey rectangle takes its angle from the outside corners.
function wing(origin: Point, yaw: number) {
    return (kind: Hall['kind'], x: number, z: number, depth: number, profile: Profile, across = false): Hall => ({
        ...offset(origin, -yaw, x, -z), yaw: across ? yaw + Math.PI / 2 : yaw, kind, depth, profile,
        width: profile[profile.length - 1][0] - profile[0][0],
        height: Math.max(...profile.map(([, y]) => y)),
    });
}
const highway = wing(landmarks.highwayBarn, -1.681);
const hill = wing(landmarks.hillBarn, landmarks.hillBarn.yaw);

export const farmSites = {
    highwayBarn: [
        highway('gambrel', 9.3, 10, 44, [[-5.5, 2.8], [-3.3, 6.65], [0, 8.5], [3.4, 6.55], [5.5, 2.6]], true),
        highway('gable', -16.15, 10.55, 15.1, [[-9.35, 2.5], [0.15, 7.7], [4.15, 10.2], [9.35, 6.1]]),
        highway('shed', -20.8, -9.1, 24.2, [[-8.3, 3.71], [-0.2, 5.8], [8.3, 3.71]]),
        highway('porch', 13.65, 19.75, 8.9, [[-3.05, 2.6], [-0.65, 5], [3.05, 2.6]]),
    ],
    highwaySilo: [vessel(landmarks.highwaySilo, 3.15, 22.8, 25.6)],
    highwayShed: [shed(landmarks.highwayShed, 4.1)],
    hillBarn: [
        hill('gambrel', 1.75, 0.6, 46, [[-5.75, 2.9], [-3.35, 8.2], [0.35, 9.85], [4.15, 8.2], [5.75, 2.9]]),
        hill('shed', -6.05, -17.45, 4.5, [[-2.05, 3.08], [0, 4.23], [2.05, 3.08]]),
        // The city outline only records the west tower. The eastern dome
        // also appears in the point cloud and the provincial aerial.
        vessel({ x: -699.64, z: 1350.43 }, 2.53, 15, 17.55),
    ],
    hillSilo: [vessel(landmarks.hillSilo, 2.92, 16.4, 19.06)],
    hillBin: [vessel(landmarks.hillBin, 2.35, 4.98, 5.92, 'bin')],
    hillShed: [shed(landmarks.hillShed, 4.7)],
} satisfies Partial<Record<keyof typeof landmarks, FarmPart[]>>;

export function isFarm(name: keyof typeof landmarks): name is keyof typeof farmSites {
    return name in farmSites;
}
