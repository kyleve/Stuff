import controls from './data/controls.json' with { type: 'json' };
import { medianPost } from './refuges.ts';
import { stopPost } from './turns.ts';
import { onStreet } from './margins.ts';
import { distance, junctions, offset, type Point } from './roads.ts';
import { onWalkway } from './walkways.ts';

type Junction = typeof junctions[number];

export const crossing = junctions.find(j => distance(j, controls.signal) < 0.1)!;

// The laser returns at the tips of the arms do not line up with the
// simplified street centrelines. The two streets meet at an angle and
// three of the corner masts carry a head for each approach.
const west = { x: -422.28, z: 658.4 };
const north = { x: -402.51, z: 653.84 };
const east = { x: -386.43, z: 668.29 };
const south = { x: -409.95, z: 674.19 };
export const masts = [west, north, east, south, medianPost];

function head(mast: Point, x: number, z: number, height: number) {
    return { mast, x, z, height };
}

const fourthLine = {
    north: [head(south, -404.34, 670.21, 5.84), head(east, -389, 670, 5.71)],
    south: [head(north, -406.02, 657.09, 5.41), head(west, -418.12, 656, 5.61)],
};
const rogerStevens = {
    west: [head(east, -391, 662, 5.48), head(north, -400.53, 656.03, 5.31)],
    east: [head(west, -420.49, 662.12, 5.49), head(medianPost, -417.61, 667.72, 5.61),
        head(south, south.x, south.z, 5.08)],
};

export const approaches = crossing.approaches.map(({ road, outward }) => {
    const fourth = road.name === 'Fourth Line Road';
    const positive = Math.sin(outward) > 0;
    const heads = fourth
        ? (positive ? fourthLine.south : fourthLine.north)
        : (positive ? rogerStevens.east : rogerStevens.west);
    const stop = fourth ? (positive ? 14.6 : 13.4) : (positive ? 12.2 : 12.8);
    return { fourth, outward, heads, stop, width: road.width };
});

const fromGrocery = approaches.find(a => a.fourth && Math.sin(a.outward) < 0)!;
export const signalStart = {
    name: 'Roger Stevens & Fourth Line',
    pose: { ...offset(crossing, fromGrocery.outward, -fromGrocery.width / 4, 25), heading: fromGrocery.outward + Math.PI },
};

// A short fixed game cycle. Both streets see red while the intersection
// clears. No phase can give conflicting movements a green light.
export const signalCycle = [
    { until: 16, fourth: 'green', roger: 'red' },
    { until: 19, fourth: 'amber', roger: 'red' },
    { until: 21, fourth: 'red', roger: 'red' },
    { until: 37, fourth: 'red', roger: 'green' },
    { until: 40, fourth: 'red', roger: 'amber' },
    { until: 42, fourth: 'red', roger: 'red' },
] as const;

export function signalPhase(seconds: number) {
    const time = seconds % signalCycle[signalCycle.length - 1].until;
    const phase = signalCycle.find(phase => time < phase.until)!;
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
    const main = node.approaches.reduce((a, b) => a.road.width >= b.road.width ? a : b).road;
    const widest = main.width;
    return node.approaches.flatMap(({ road, outward }) => {
        const through = node.approaches.filter(a => a.road.name === road.name).length > 1;
        if (kind !== 'allWay' && through && road.width >= widest) return [];
        const post = stopPost(road.name, main.name) ?? [[1.26, 3.4], [1.26, 1.8], [3.2, 3.4], [0.57, 4.2], [1.3, 6.6]]
            .map(([side, along]) => offset(node, outward, -road.width / 2 - side, widest / 2 + along))
            .find(p => !onWalkway(p) && !onStreet(p, 0.35));
        return post ? [{ kind, post, outward }] : [];
    });
}
