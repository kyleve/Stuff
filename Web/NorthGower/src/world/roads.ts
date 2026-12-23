import survey from './data/roads.json' with { type: 'json' };

// Local metres, with east along x and south along z. Heading turns clockwise from north.
export interface Point { x: number; z: number }
export interface Pose extends Point { heading: number }
export interface Road {
    name: string;
    width: number;
    points: Point[];
}

export function clamp(value: number, min: number, max: number) {
    return Math.max(min, Math.min(value, max));
}

export function distance(a: Point, b: Point) {
    return Math.hypot(b.x - a.x, b.z - a.z);
}

export function mix(a: Point, b: Point, fraction: number) {
    return { x: a.x + (b.x - a.x) * fraction, z: a.z + (b.z - a.z) * fraction };
}

export function bearing(a: Point, b: Point) {
    return Math.atan2(b.x - a.x, a.z - b.z);
}

export function offset(p: Point, heading: number, right: number, forward = 0) {
    return {
        x: p.x + Math.cos(heading) * right + Math.sin(heading) * forward,
        z: p.z + Math.sin(heading) * right - Math.cos(heading) * forward,
    };
}

// Round surveyed chords locally. A long straight must stay straight right up to the bend,
// and adjoining roads must still meet at their original endpoints.
function roundBends(points: Point[]) {
    const result = [points[0]];
    for (let i = 1; i < points.length - 1; i++) {
        const [before, bend, after] = [points[i - 1], points[i], points[i + 1]];
        const entry = distance(before, bend);
        const exit = distance(bend, after);
        const radius = Math.min(12, entry * 0.45, exit * 0.45);
        if (!radius) continue;
        const a = mix(bend, before, radius / entry);
        const b = mix(bend, after, radius / exit);
        for (let step = 0; step <= 4; step++) {
            const t = step / 4;
            result.push(mix(mix(a, bend, t), mix(bend, b, t), t));
        }
    }
    result.push(points[points.length - 1]);
    return result;
}

export const roads: Road[] = survey.map(({ name, width, points }) => ({
    name, width, points: roundBends(points.map(([x, z]) => ({ x, z }))),
}));

export const segments = roads.flatMap(road => road.points.slice(1).map((b, i) => {
    const a = road.points[i];
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    return { road, a, b, dx, dz, length: distance(a, b), heading: bearing(a, b) };
}));

export function nearestRoad(p: Point) {
    let best = Infinity;
    let segment = segments[0];
    let fraction = 0;
    for (const part of segments) {
        const x = p.x - part.a.x;
        const z = p.z - part.a.z;
        const t = clamp((x * part.dx + z * part.dz) / (part.length * part.length), 0, 1);
        const d2 = (x - part.dx * t) ** 2 + (z - part.dz * t) ** 2;
        if (d2 < best) {
            best = d2;
            segment = part;
            fraction = t;
        }
    }
    const { road, heading, a, b } = segment;
    return { ...mix(a, b, fraction), heading, road, distance: Math.sqrt(best) };
}

export function onRoad(p: Point): Pose {
    const centre = nearestRoad(p);
    const heading = centre.heading;
    return { ...offset(centre, heading, centre.road.width / 4), heading };
}

export const home = onRoad({ x: 3.6, z: -9.25 });

interface Approach {
    road: Road;
    outward: number;
}

const nodes = new Map<string, Point & { approaches: Approach[] }>();
for (const road of roads) {
    const p = road.points;
    for (const [end, next] of [[p[0], p[1]], [p[p.length - 1], p[p.length - 2]]]) {
        const key = end.x + ',' + end.z;
        const node = nodes.get(key) ?? { ...end, approaches: [] };
        node.approaches.push({ road, outward: bearing(end, next) });
        nodes.set(key, node);
    }
}
export const junctions = Array.from(nodes.values());
