import { crossingAt } from './bridges.ts';
import { proximity } from './proximity.ts';
import survey from './data/roads.json' with { type: 'json' };

// Local metres, with east along x and south along z. Heading turns clockwise from north.
export interface Point { x: number; z: number }
export interface Pose extends Point { heading: number }
export interface Road {
    name: string;
    width: number;
    points: Point[];
    circle?: Point & { radius: number };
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

function curve(points: number[][]) {
    return roundBends(points.map(([x, z]) => ({ x, z })));
}

export const roads: Road[] = survey.map(({ name, width, points, circle }) => ({ name, width, points: curve(points), circle }));

// The lane from Fourth Line continues beside the through lanes over
// Taylor Creek. Its taper adds pavement without creating a dead end.
export const merges = survey.flatMap(({ name, merge }) =>
    merge ? [{ name, width: merge.width, points: curve(merge.points) }] : []);
export const paving = [...roads, ...merges];

function parts(road: Road) {
    return road.points.slice(1).map((b, i) => {
        const a = road.points[i];
        const dx = b.x - a.x;
        const dz = b.z - a.z;
        return { ...mix(a, b, 0.5), road, a, b, dx, dz, length: distance(a, b), heading: bearing(a, b) };
    });
}

export const segments = roads.flatMap(parts);
type Segment = typeof segments[number];

// Include the whole chord and a margin around both endpoints. Retain
// survey order in each cell so a tie at a junction still picks the same
// street. A taper adds pavement but is never a separate reset point.
const margin = 18;
const reach = (part: Segment) => part.length / 2 + margin;
const localRoads = proximity(segments, reach);
const tapers = merges.flatMap(parts);
const localTapers = proximity(tapers, reach);
const halfWidth = Math.max(...paving.map(road => road.width)) / 2;

type Chord = Pick<Segment, 'a' | 'dx' | 'dz' | 'length'>;

export function projection(p: Point, part: Chord) {
    const along = (p.x - part.a.x) * part.dx + (p.z - part.a.z) * part.dz;
    return clamp(along / (part.length * part.length), 0, 1);
}

export function separationSquared(p: Point, part: Chord) {
    const t = projection(p, part);
    return (p.x - part.a.x - part.dx * t) ** 2 + (p.z - part.a.z - part.dz * t) ** 2;
}

function closest(p: Point, candidates: readonly Segment[]) {
    let best = Infinity;
    let segment = segments[0];
    for (const part of candidates) {
        const d2 = separationSquared(p, part);
        if (d2 < best) {
            best = d2;
            segment = part;
        }
    }
    return { segment, best };
}

export function nearestRoad(p: Point) {
    const local = closest(p, localRoads(p));
    // A tap in a field may be farther away than the indexed margin.
    const { segment, best } = local.best <= margin ** 2 ? local : closest(p, segments);
    const { road, heading, a, b } = segment;
    return { ...mix(a, b, projection(p, segment)), heading, road, distance: Math.sqrt(best) };
}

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
// A channelized right turn can join a through lane partway along
// a divided road. Its merge point needs no cul-de-sac or closure.
const ends = junctions.filter(node => node.approaches.length === 1 && node.approaches[0].road.name !== 'Turn Lane');
export const barriers = ends.filter(node => node.approaches[0].road.width >= 8);
// The road survey often ends off-centre inside a turnaround. Community
// Way runs into a parking lot without a turning circle.
export const turningCircles = roads.flatMap(({ circle, name }) => circle ? [{ ...circle, name }] : []);

export function contains(p: Point, edge: Point[]) {
    let inside = false;
    for (let i = 0, j = edge.length - 1; i < edge.length; j = i++) {
        const a = edge[j], b = edge[i];
        if ((a.z > p.z) === (b.z > p.z)) continue;
        if (p.x < (p.z - a.z) * (b.x - a.x) / (b.z - a.z) + a.x) inside = !inside;
    }
    return inside;
}

export function nearPavement(p: Point, clearance = 0) {
    // A wide main road may reach beyond the edge of a nearer side street.
    const indexed = halfWidth + Math.abs(clearance) <= margin;
    const meets = (s: Segment) => separationSquared(p, s) <= (s.road.width / 2 + clearance) ** 2;
    return (indexed ? localRoads(p) : segments).some(meets) || (indexed ? localTapers(p) : tapers).some(meets) ||
        turningCircles.some(c => distance(c, p) <= c.radius + clearance);
}

export const drivingBounds = { west: -1512, east: 1522, north: -1612, south: 1662 };

// Bridge rails, closures and the edge of the world constrain both
// driveway placement and the car, including when it leaves the road.
export function roadBarrier(p: Point) {
    const { west, east, north, south } = drivingBounds;
    if (p.x < west || p.x > east || p.z < north || p.z > south) return true;
    if (crossingAt(p)?.barrier) return true;
    for (const wall of barriers) {
        const angle = wall.approaches[0].outward;
        const x = p.x - wall.x, z = p.z - wall.z;
        if (Math.abs(x * Math.cos(angle) + z * Math.sin(angle)) < 6 &&
            Math.abs(z * Math.cos(angle) - x * Math.sin(angle)) < 1.1) return true;
    }
    return false;
}
