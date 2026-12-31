import { powell } from '../cable/dimensions.ts';
import { type Carbody, gauge, jointLimit, lamps, mapMuni, scale } from '../muni/dimensions.ts';
import { cabDepth, rail } from '../r68/dimensions.ts';
import { nose, tram } from '../tram/dimensions.ts';
import { front, rear, wheelbase } from './dimensions.ts';

const lampDepth = (cabDepth(rail.markerX) + 0.064) * rail.scale;
const truck = {
    track: rail.gauge * rail.scale, radius: rail.radius * rail.scale, halfWidth: 0.068 * rail.scale,
};

const cableTruck = { track: powell.gauge, radius: powell.radius, halfWidth: 0.053 };
const tramTruck = {
    track: tram.gauge * tram.scale, radius: tram.radius * tram.scale, halfWidth: 0.066 * tram.scale,
};
const tramLamp = {
    x: tram.lamp.x * tram.scale, y: tram.lamp.y * tram.scale,
    z: (nose(tram.lamp.x, tram.lamp.y) + 0.035) * tram.scale,
};

// The map expands walls, trees and poles by about 0.8 m per probe.
// Two overlapping rows keep the sides and both ends of a rail car
// covered as the trucks turn. Bake these same local coordinates for Metal.
function trainFootprint({ length, width, scale }: { length: number; width: number; scale: number }) {
    const end = length * scale / 2 - 0.68;
    const side = width * scale / 2 - 0.65;
    const steps = Math.ceil(end);
    return Array.from({ length: steps * 2 + 1 }, (_, i) => {
        const forward = end * (i - steps) / steps;
        return [{ right: side, forward }, { right: -side, forward }];
    }).flat();
}

const traction = {
    boeing: { thrust: 3.04, brake: 6.41 },
    breda: { thrust: 3.31, brake: 6.78 },
    siemens: { thrust: 3.65, brake: 7.24 },
};

function streetcar(c: Carbody) {
    const axle = { track: gauge * scale, radius: c.radius * scale, halfWidth: 0.066 * scale };
    const lamp = (front: boolean) => {
        const { x, y, depth } = lamps(c, front);
        return { x: x * scale, y: y * scale, z: (front ? -1 : 1) * depth * scale };
    };
    return {
        // The powered trucks swivel under each cab. The single joint over
        // the unpowered truck can take 25 degrees of total bend.
        hinges: { link: null, limit: jointLimit },
        probes: trainFootprint({ ...c, scale }),
        handling: {
            ...traction[c.id], reverse: 2.67, emergency: 8.97, lift: 0.37, maxSpeed: 80 / 3.6, maxReverse: 6,
            lock: 0.53, steeringFalloff: 0.0042, steeringAxles: 2, lateral: 7.4,
        },
        front: { ...axle, z: -c.truck * scale }, rear: { ...axle, z: c.truck * scale },
        wheelbase: 2 * c.truck * scale,
        length: c.length * scale, width: c.width * scale, height: c.height * scale,
        eye: { x: 0, y: 2.176 * scale, z: -(c.nose - 1.539) * scale },
        head: lamp(true), tail: lamp(false),
    };
}

export const vehicles = {
    opel: {
        hinges: null,
        probes: [0, -1.25, 1.25].map(forward => ({ right: 0, forward })),
        handling: {
            thrust: 7.3, reverse: 4.5, brake: 12.9, emergency: 14.8, lift: 1.12, maxSpeed: 54, maxReverse: 9,
            lock: 0.61, steeringFalloff: 0.0115, steeringAxles: 1, lateral: 15,
        },
        front, rear, wheelbase, length: 4.12, width: 1.66, height: 1.24,
        eye: { x: -0.25, y: 1.072, z: -0.37 },
        head: { x: 0.474, y: 0.634, z: -1.798 }, tail: { x: 0.546, y: 0.572, z: 1.929 },
    },
    r68: {
        hinges: null, probes: trainFootprint(rail),
        // A single car on road-going, counter-steering trucks. Enough
        // low-speed lock to round the corner onto Russvern Drive.
        handling: {
            thrust: 3.1, reverse: 2.6, brake: 6.4, emergency: 8.3, lift: 0.32, maxSpeed: 24, maxReverse: 6,
            lock: 0.697, steeringFalloff: 0.004, steeringAxles: 2, lateral: 7.5,
        },
        front: { ...truck, z: -rail.truck * rail.scale }, rear: { ...truck, z: rail.truck * rail.scale },
        wheelbase: 2 * rail.truck * rail.scale,
        length: rail.length * rail.scale, width: rail.width * rail.scale, height: rail.height * rail.scale,
        // Keep the lower sill and wiper in view without letting the gauge
        // pods obstruct the street on a phone in landscape.
        eye: { x: 0.87 * rail.scale, y: 2.36 * rail.scale, z: -10.51 * rail.scale },
        head: { x: rail.markerX * rail.scale, y: rail.lampY * rail.scale, z: -lampDepth },
        tail: { x: rail.markerX * rail.scale, y: rail.markerY * rail.scale, z: lampDepth },
    },
    gvb15g: {
        hinges: { link: { inner: tram.inner * tram.scale, outer: tram.outer * tram.scale }, limit: 0.335 },
        probes: trainFootprint(tram),
        // Keep the production 70 km/h limit. As for the R68, shorten
        // the stopping distance and allow small residential turns.
        handling: {
            thrust: 3.62, reverse: 2.85, brake: 7.15, emergency: 9.2, lift: 0.41, maxSpeed: 70 / 3.6, maxReverse: 6,
            lock: 0.653, steeringFalloff: 0.0043, steeringAxles: 2, lateral: 7.3,
        },
        front: { ...tramTruck, z: -tram.truck * tram.scale }, rear: { ...tramTruck, z: tram.truck * tram.scale },
        wheelbase: 2 * tram.truck * tram.scale,
        length: tram.length * tram.scale, width: tram.width * tram.scale, height: tram.height * tram.scale,
        eye: { x: 0, y: 2.067 * tram.scale, z: -13.157 * tram.scale },
        head: { ...tramLamp, z: -tramLamp.z }, tail: tramLamp,
    },
    ...mapMuni(streetcar),
    powell: {
        hinges: null, probes: trainFootprint(powell),
        // Keep the Powell cable's real top speed. Like our other rail
        // vehicles, this one can back up and steer on the local roads.
        handling: {
            thrust: 2.87, reverse: 2.23, brake: 5.4, emergency: 7.25, lift: 0.51, maxSpeed: powell.cableSpeed, maxReverse: 2.9,
            lock: 0.46, steeringFalloff: 0.007, steeringAxles: 2, lateral: 6.9,
        },
        front: { ...cableTruck, z: -powell.truck }, rear: { ...cableTruck, z: powell.truck },
        wheelbase: 2 * powell.truck,
        length: powell.length, width: powell.width, height: powell.height,
        // The rear view is from the conductor's platform beyond the saloon.
        eye: { x: 0, y: 2.205, z: -1.685, rearZ: 3.224 },
        head: powell.head, tail: powell.tail,
    },
};
export type Vehicle = keyof typeof vehicles;

export const canFollowTracks = {
    opel: false, r68: true, gvb15g: true, ...mapMuni(() => true), powell: true,
} satisfies Record<Vehicle, boolean>;

export const onboard = {
    opel: null, r68: 'doors', gvb15g: 'doors', ...mapMuni(() => 'doors' as const), powell: 'bell',
} satisfies Record<Vehicle, 'doors' | 'bell' | null>;

const muniMarkers = { plate: false, constant: true, spill: { down: 0.07, back: 0.16, power: 0.135 } };

// The red end markers on the trains stay on in daylight.
export const rearLighting = {
    ...mapMuni(() => muniMarkers),
    powell: { plate: false, constant: true, spill: { down: 0, back: 0.118, power: 0.052 } },
    opel: { plate: true, constant: false, spill: { down: 0.19, back: 0.51, power: 1 } },
    // Keep the small marker's reflection inside its surround. The GT's
    // wider pool of light would put a second red spot on the cab door.
    gvb15g: { plate: false, constant: true, spill: { down: 0.074, back: 0.16, power: 0.19 } },
    r68: { plate: false, constant: true, spill: { down: 0, back: 0.115, power: 0.039 } },
} satisfies Record<Vehicle, { plate: boolean; constant: boolean; spill: { down: number; back: number; power: number } }>;
