import danbury from './data/danbury.json' with { type: 'json' };
import mouths from './data/roadMouths.json' with { type: 'json' };
import { highways, prince } from './highways.ts';
import { contains, distance, offset, separationSquared, type Point } from './roads.ts';

const point = ([x, z]: number[]) => ({ x, z });

export const sideStreets = Object.entries(mouths).map(([name, mouth]) => ({
    name,
    post: point(mouth.post),
    stop: mouth.stop.map(point),
    yellow: mouth.yellow.map(point),
    white: 'white' in mouth ? mouth.white.map(line => line.map(point)) : [],
    dash: 'dash' in mouth ? mouth.dash.map(point) : [],
    paving: mouth.paving.map(point),
}));

export function stopPost(road: string, crossing: string) {
    return crossing === prince ? sideStreets.find(m => m.name === road)?.post : undefined;
}

function shoulder(rim: number[][]) {
    return [
        ...rim.map(([metres, right]) => highways.prince.at(metres, right)),
        ...rim.map(([metres]) => highways.prince.at(metres)).reverse(),
    ];
}

// The added pavement stops at the edge of the travelled lanes. The
// renderer extends gravel beyond it while the car and trees share this edge.
export const aprons = [
    shoulder(danbury.eastRim), shoulder(danbury.westRim), ...sideStreets.map(m => m.paving),
].map(edge => {
    const mid = edge[Math.floor(edge.length / 2)];
    const boundary = edge.map((b, i) => {
        const a = edge[i ? i - 1 : edge.length - 1];
        return { a, b, length: distance(a, b), dx: b.x - a.x, dz: b.z - a.z };
    });
    return { ...mid, radius: Math.max(...edge.map(p => distance(p, mid))), edge, boundary };
});

export function onApron(p: Point, clearance: number) {
    for (const apron of aprons) {
        if (Math.abs(p.z - apron.z) > apron.radius + clearance || Math.abs(p.x - apron.x) > apron.radius + clearance) continue;
        if (contains(p, apron.edge) || apron.boundary.some(b => separationSquared(p, b) < clearance ** 2)) return true;
    }
    return false;
}

// The arrow points left across the lane. Its two positions are
// estimates from the 2017 views.
export const turnArrows = [1104, 1158.5].map(metres => {
    const start = highways.prince.at(metres, 0.26);
    const outline = [[0.19, 0], [0.19, 2.86], [-0.33, 3.62], [-0.33, 4.61],
        [-1.32, 3.24], [-0.33, 1.96], [-0.33, 2.9], [-0.16, 2.5], [-0.16, 0]];
    return outline.map(([right, along]) => offset(start, start.heading, right, along));
});
