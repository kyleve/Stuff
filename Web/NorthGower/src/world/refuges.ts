import { bearing, distance, mix, offset, roads, type Point } from './roads.ts';

// The through lanes bend around a narrow concrete median between the
// lumber yard and the lights. Follow the very same curve as the tyres.
const roger = roads.find(r => r.name === 'Roger Stevens Drive' &&
    r.points[0].x === -475 && r.points[0].z === 681.2)!;
const path = roger.points;
const entrance = roads.find(r => r.name === roger.name && distance(r.points.at(-1)!, path[0]) < 0.01)!.points;
export const keepRight = { ...path[0], heading: bearing(entrance.at(-2)!, path[0]) };

function medianStations() {
    const guide: Point[] = [];
    let remaining = 56.6;
    for (let i = 1; i < path.length; i++) {
        const a = path[i - 1], b = path[i], length = distance(a, b);
        const reach = Math.min(length, remaining);
        const steps = Math.ceil(reach / 1.92);
        for (let j = 0; j < steps; j++) guide.push(mix(a, b, reach * j / (steps * length)));
        remaining -= reach;
        if (remaining <= 0) {
            guide.push(mix(a, b, reach / length));
            break;
        }
    }
    const end = guide.length - 1;
    const stations = guide.map((p, i) => {
        const heading = bearing(guide[i - 1] ?? p, guide[i + 1] ?? p);
        return { ...p, heading };
    });
    return [
        { ...offset(keepRight, keepRight.heading, 0, -0.53), heading: keepRight.heading },
        ...stations,
        { ...offset(guide[end], stations[end].heading, 0, 0.53), heading: stations[end].heading },
    ];
}

const stations = medianStations();
// The east end carries one traffic signal. Anchor it on the last
// full-width slab so editing the refuge cannot put it in the lane.
export const medianPost = stations[stations.length - 2];

export const median = stations.map((p, i, all) => {
    const w = i === 0 || i === all.length - 1 ? 0.23 : 0.57;
    const a = offset(p, p.heading, -w), b = offset(p, p.heading, w);
    return [a.x, a.z, b.x, b.z];
});

export const medianLines = [-0.78, 0.75, 1].map(x => [
    offset(keepRight, keepRight.heading, x === 1 ? 0.122 : -0.122, -16.3),
    offset(keepRight, keepRight.heading, x, -2.5),
    ...stations.slice(1, 5).map(p => offset(p, p.heading, x)),
]);

// The two street widths leave a gap at the point where the right
// turn peels away. Asphalt continues up to the concrete on both sides.
export const turnApron = [
    [-445, 666.6], [-433.3, 661.3], [-428, 656.1], [-426.3, 646.6],
    [-415.9, 656.8], [-411.9, 664.5], [-429.4, 669.5], [-441, 669.8],
].map(([x, z]) => ({ x, z }));

export const turnLine = [
    [-446.28, 667.75], [-441.4, 666.93], [-437.92, 666.12], [-433.64, 664.26],
    [-430.12, 660.91], [-427.98, 658.15], [-426.72, 655.7], [-425.49, 652.28],
].map(([x, z]) => ({ x, z }));

// The turning lane passes on the north side of this separate refuge.
// Consecutive pairs trace its two kerbs, from the tip to Fourth Line.
export const refuge = [
    [-433.96, 664.41, -433.82, 664.68],
    [-431.88, 663.02, -431.29, 664.35],
    [-429.81, 660.96, -428.22, 663.92],
    [-427.97, 658.53, -425.12, 663.08],
    [-426.64, 655.97, -422.15, 661.94],
    [-425.27, 653.52, -419.55, 660.88],
    [-424.62, 652.22, -417.76, 659.81],
    [-424.19, 652.15, -417.69, 659.37],
];
