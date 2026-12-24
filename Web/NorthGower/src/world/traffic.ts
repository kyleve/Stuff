import controls from './data/controls.json' with { type: 'json' };
import { distance, junctions, nearPavement, offset, type Point } from './roads.ts';
import { onWalkway } from './walkways.ts';

type Junction = typeof junctions[number];

export const crossing = junctions.find(j => distance(j, controls.signal) < 0.1)!;

// The turn lane has a separate island. The four supports sit clear of
// both the estimated lane widths and the walked edges of the corners.
export const island = [
    [-38, 3.2], [-26.9, -2.6], [-23.9, -5.4], [-21.1, -10.4], [-19.6, -16.7], [-6.9, -2.2],
].map(([x, z]) => ({ x: crossing.x + x, z: crossing.z + z }));
const west = { x: -419.8, z: 660.4 };
const north = { x: -401.8, z: 656.75 };
const east = { x: -389.7, z: 667.3 };
const south = { x: -408.6, z: 675.6 };
export const masts = [west, north, east, south];

export const approaches = crossing.approaches.map(({ road, outward }) => {
    const fourth = road.name === 'Fourth Line Road';
    const positive = Math.sin(outward) > 0;
    const [pole, secondary] = fourth
        ? (positive ? [north, west] : [south, east])
        : (positive ? [west, south] : [east, north]);
    const stop = fourth ? (positive ? 14.6 : 13.4) : (positive ? 12.2 : 12.8);
    return { fourth, outward, pole, secondary, stop, width: road.width };
});

const fromGrocery = approaches.find(a => a.fourth && Math.sin(a.outward) < 0)!;
export const signalStart = {
    name: 'Roger Stevens & Fourth Line',
    pose: { ...offset(crossing, fromGrocery.outward, -fromGrocery.width / 4, 25), heading: fromGrocery.outward + Math.PI },
};

// A short fixed game cycle. Both streets see red while the intersection
// clears. No phase can give conflicting movements a green light.
const cycle = [
    { until: 16, fourth: 'green', roger: 'red' },
    { until: 19, fourth: 'amber', roger: 'red' },
    { until: 21, fourth: 'red', roger: 'red' },
    { until: 37, fourth: 'red', roger: 'green' },
    { until: 40, fourth: 'red', roger: 'amber' },
    { until: 42, fourth: 'red', roger: 'red' },
] as const;

export function signalPhase(seconds: number) {
    const time = seconds % cycle[cycle.length - 1].until;
    const phase = cycle.find(phase => time < phase.until)!;
    return { fourth: phase.fourth, roger: phase.roger, remaining: phase.until - time };
}

function control(node: Junction) {
    const here = (p: Point) => distance(p, node) < 0.1;
    if (node === crossing) return 'signal';
    if (controls.allWay.some(here)) return 'allWay';
    if (controls.yield.some(here)) return 'yield';
    if (node.approaches.some(a => a.road.name === 'Turn Lane')) return;
    return 'stop';
}

export function signsAt(node: Junction) {
    const kind = control(node);
    if (node.approaches.length < 3 || !kind || kind === 'signal') return [];
    const widest = Math.max(...node.approaches.map(a => a.road.width));
    return node.approaches.flatMap(({ road, outward }) => {
        const through = node.approaches.filter(a => a.road.name === road.name).length > 1;
        if (kind !== 'allWay' && through && road.width >= widest) return [];
        const post = [[1.26, 3.4], [1.26, 1.8], [3.2, 3.4], [0.57, 4.2], [1.3, 6.6]]
            .map(([side, along]) => offset(node, outward, -road.width / 2 - side, widest / 2 + along))
            .find(p => !onWalkway(p) && !nearPavement(p, 0.35));
        return post ? [{ kind, post, outward }] : [];
    });
}
