import { landmarks, type Footprint } from './footprints.ts';
import type { Wing } from './floorPlans.ts';
import { offset, type Point } from './roads.ts';

// From left eave to right eave in the building's own axes. The two
// slopes on the long side of the red gable continue above the lean-to.
type Profile = [x: number, height: number][];
type Hall = Wing & {
    kind: 'gambrel' | 'gable' | 'shed' | 'arch' | 'porch' | 'bank';
    roofline: { type: 'profile'; points: Profile };
};
type Silo = Footprint & { kind: 'silo' | 'bin'; radius: number; eave: number };
export type FarmPart = Hall | Silo;

function vessel(centre: Point, radius: number, eave: number, height: number, kind: Silo['kind'] = 'silo'): Silo {
    return { ...centre, width: radius * 2, depth: radius * 2, yaw: 0, radius, eave, height, kind };
}

function shed(site: Footprint, eave: number, peak = site.height, across = false): Hall {
    const x = (across ? site.depth : site.width) / 2;
    return wing(site, site.yaw)('shed', 0, 0, across ? site.width : site.depth,
        [[-x, eave], [0, peak], [x, eave]], across);
}

// The sections of three steel roofs fit circular arcs. Use the measured
// radius and crown height so the ends meet the vertical knee walls.
function arch(site: Footprint, radius: number, height: number): Hall {
    const across = site.width > site.depth;
    const halfWidth = (across ? site.depth : site.width) / 2;
    const angle = Math.asin(halfWidth / radius);
    const profile: Profile = Array.from({ length: 17 }, (_, i) => {
        const a = angle * (i / 8 - 1);
        return [radius * Math.sin(a), height - radius * (1 - Math.cos(a))];
    });
    return wing(site, site.yaw)('arch', 0, 0, across ? site.width : site.depth, profile, across);
}

function bankBarn(site: Footprint, eave: number, peak: number): Hall {
    const half = site.depth / 2;
    return wing(site, site.yaw)('bank', 0, 0, site.width, [[-half, eave], [0, peak], [half, eave]], true);
}

// The long roof and the projecting bays are square to the farmyard.
// The enclosing survey rectangle takes its angle from the outside corners.
function wing(origin: Point, yaw: number) {
    return (kind: Hall['kind'], x: number, z: number, depth: number, profile: Profile, across = false): Hall => ({
        ...offset(origin, -yaw, x, -z), yaw: across ? yaw + Math.PI / 2 : yaw, kind, depth,
        width: profile[profile.length - 1][0] - profile[0][0],
        height: Math.max(...profile.map(([, y]) => y)),
        roofline: { type: 'profile', points: profile },
    });
}
const shop = wing(landmarks.strattonShop, landmarks.strattonShop.yaw);
const highway = wing(landmarks.highwayBarn, -1.681);
const hill = wing(landmarks.hillBarn, landmarks.hillBarn.yaw);

export const farmSites = {
    echoSpan: [arch(landmarks.echoSpan, 8.41, 7.41)],
    echoWest: [arch(landmarks.echoWest, 7.91, 6.29)],
    echoSouth: [shed(landmarks.echoSouth, 2.14, 5.88)],
    echoLocker: [shed(landmarks.echoLocker, 2.43, 2.49, true)],
    echoStore: [shed(landmarks.echoStore, 2.58, 4.04)],
    echoEast: [arch(landmarks.echoEast, 6.19, 4.29)],
    echoNorth: [shed(landmarks.echoNorth, 4.92, 7.18, true)],
    echoShop: [shed(landmarks.echoShop, 3.75, 5.39, true)],
    echoSouthBin: [vessel({ x: -89.44, z: -1252.5 }, 3.06, 3.25, 4.85, 'bin')],
    echoNorthBin: [vessel({ x: -88.39, z: -1260.3 }, 3.19, 3.22, 4.82, 'bin')],
    strattonBarn: [bankBarn(landmarks.strattonBarn, 4.36, 8.81)],
    strattonByre: [bankBarn(landmarks.strattonByre, 4.59, 8.86)],
    strattonShed: [shed(landmarks.strattonShed, 2.72, 5.93)],
    strattonRear: [shed(landmarks.strattonRear, 3.44, 6.14)],
    strattonShop: [
        shop('shed', 0, 2.46, 7.35, [[-5.51, 1.97], [-0.94, 3.1], [2.31, 5.29], [5.51, 3.35]]),
        shop('shed', 2.4, -3.63, 6.29, [[-2.47, 3.1], [2.47, 1.94]], true),
    ],
    strattonStore: [shed(landmarks.strattonStore, 2.04, 4.08, true)],
    strattonLocker: [shed(landmarks.strattonLocker, 2.96, 3.12)],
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
