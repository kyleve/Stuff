// Muni Metro. All body work is in full-size metres, measured out from
// the articulation over the middle truck. Only the assembled car is scaled.
// Truck centres and wheelbases follow the US Standard LRV general
// arrangement and the Transbay DTX Design Criteria table 12-3. Window,
// fascia and roof profiles are fitted to the San Francisco cars in service.
export const muni = {
    boeing: {
        id: 'boeing', name: 'Boeing', number: '1221', line: 'J', route: 'Church', destination: '30th St',
        length: 22.2504, width: 2.699, height: 3.454, truck: 7.0104, wheelbase: 1.8542, nose: 10.803, cab: 9.975,
        sill: 1.606, lintel: 2.851, floor: 0.864, radius: 0.33, gap: 0.526,
        inner: 3.546, door: 1.372, rightDoor: 1.372, leftDoor: 0,
        band: { bottom: 0.811, top: 1.578 }, pantograph: 2.18,
        head: { x: 0.433, y: 0.954 }, tail: { x: 0.692, y: 0.954 },
    },
    breda: {
        id: 'breda', name: 'Breda', number: '1494', line: 'N', route: 'Judah', destination: 'Ocean Beach',
        length: 22.86, width: 2.743, height: 3.49, truck: 7.3152, wheelbase: 1.905, nose: 11.052, cab: 9.935,
        sill: 1.587, lintel: 2.938, floor: 0.864, radius: 0.33, gap: 0.665,
        inner: 3.382, door: 1.521, rightDoor: 1.364, leftDoor: 1.031,
        band: { bottom: 0.727, top: 0.982 }, pantograph: 2.357,
        head: { x: 0.542, y: 1.234 }, tail: { x: 0.496, y: 1.396 },
    },
    siemens: {
        id: 'siemens', name: 'Siemens', number: '2001', line: 'T', route: 'Third', destination: 'Chinatown',
        length: 22.86, width: 2.65, height: 3.505, truck: 7.3152, wheelbase: 1.905, nose: 10.955, cab: 9.59,
        sill: 1.445, lintel: 2.833, floor: 0.864, radius: 0.33, gap: 0.502,
        inner: 3.183, door: 1.469, rightDoor: 0.979, leftDoor: 0.979,
        band: { bottom: 0.866, top: 1.152 }, pantograph: 6.492,
        head: { x: 0.548, y: 1.105 }, tail: { x: 0.503, y: 1.105 },
    },
} as const;

export type Carbody = typeof muni[keyof typeof muni];

// A paint job, motor, garage card and mesh belong to the same car.
// Use its ID for every table so they can't silently get out of order.
export function mapMuni<T>(build: (car: Carbody) => T) {
    return Object.fromEntries(Object.values(muni).map(c => [c.id, build(c)])) as Record<Carbody['id'], T>;
}

export const scale = 0.8;
export const gauge = 1.435;
export const jointLimit = 25 * Math.PI / 180;

// On the Boeing the side starts turning in before the front doorway.
// Carry that break through the doorway, lower panels and roof together.
export function sideWidth(c: Carbody, d: number) {
    return c.width / 2 - (c.id === 'boeing' ? 0.111 * Math.max(0, d - (c.cab - c.rightDoor - 0.06)) : 0);
}

// The inner push bar passes the window mullions as a leaf opens.
// At the tapered Boeing cab the aft leaf also crosses the shoulder.
export function doorClearance(c: Carbody, atCab: boolean) {
    return c.id === 'boeing' && atCab ? 0.241 : 0.18;
}

// The Siemens has a raked windscreen and a flush, slightly crowned
// black mask. The two earlier windshields sit nearly upright.
export function faceDepth(c: Carbody, x: number, y: number) {
    switch (c.id) {
        case 'boeing': return c.nose - 0.077 * Math.max(0, y - 1.578) - 0.018 * x * x;
        case 'breda': return c.nose - 0.061 * Math.max(0, y - 1.49) - 0.011 * x * x;
        case 'siemens': return c.nose - 0.252 * Math.max(0, y - 1.227) - 0.109 * x * x - 0.28 * Math.max(0, 0.956 - y);
    }
}

export function lamps(c: Carbody, front: boolean) {
    const { x, y } = front ? c.head : c.tail;
    return { x, y, depth: faceDepth(c, x, y) + (c.id === 'siemens' ? 0.061 : 0.058) };
}
