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

export const roads: Road[] = survey.map(({ name, width, points }) => ({ name, width, points: curve(points) }));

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

function projection(p: Point, part: Segment) {
    const along = (p.x - part.a.x) * part.dx + (p.z - part.a.z) * part.dz;
    return clamp(along / (part.length * part.length), 0, 1);
}

export function separationSquared(p: Point, part: Segment) {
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
export const bulbs = ends.filter(node => node.approaches[0].road.width < 8);
export const bulbRadius = 8.5;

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
        bulbs.some(end => distance(end, p) <= bulbRadius + clearance);
}

// Bridge rails, closures and the edge of the world constrain both
// driveway placement and the car, including when it leaves the road.
export function roadBarrier(p: Point) {
    if (p.x < -1512 || p.x > 1522 || p.z < -1612 || p.z > 1662) return true;
    if (crossingAt(p)?.barrier) return true;
    for (const wall of barriers) {
        const angle = wall.approaches[0].outward;
        const x = p.x - wall.x, z = p.z - wall.z;
        if (Math.abs(x * Math.cos(angle) + z * Math.sin(angle)) < 6 &&
            Math.abs(z * Math.cos(angle) - x * Math.sin(angle)) < 1.1) return true;
    }
    return false;
}

// A junction can belong to several streets. Keep the original projection so a
// click on one approach can't snap to a perpendicular lane on a second pass.
export function laneStart(centre: Pose & { road: Road }): Pose {
    // A click beyond the map projects to the road closure itself. Start inside
    // the barrier facing back towards town so the car can leave immediately.
    const end = barriers.find(wall => wall.approaches[0].road === centre.road && distance(wall, centre) < 10);
    if (end) {
        const { road, outward } = end.approaches[0];
        return { ...offset(end, outward, road.width / 4, 7), heading: outward };
    }
    const { heading, road } = centre;
    // Leave the car on the chosen approach, clear of the cross street's centreline.
    const fromStart = distance(centre, road.points[0]);
    const toEnd = distance(centre, road.points.at(-1)!);
    const forward = Math.max(0, 6 - fromStart) - Math.max(0, 6 - toEnd);
    return { ...offset(centre, heading, road.width / 4, forward), heading };
}

// Start a few metres before the double garage so the approach, house
// and next bend are all in view before the camera swings behind the car.
export const home = laneStart(nearestRoad({ x: -2.2, z: 13.5 }));

// Starting halfway along a street's longest straight leaves room to set off
// before a bend or junction. The same straight has space for its map label.
const straights = new Map<string, Segment>();
for (const segment of segments) {
    const name = segment.road.name;
    if (name !== 'Turn Lane' && segment.length > (straights.get(name)?.length ?? 0)) {
        straights.set(name, segment);
    }
}
export const destinations = Array.from(straights.values(), ({ a, b, road, length, heading }) => ({
    name: road.name,
    pose: road.name === 'Michelangelo Court' ? home : laneStart({ ...mix(a, b, 0.5), heading, road }),
    label: length > 330 ? { centre: mix(a, b, 0.5), angle: Math.atan((b.z - a.z) / (b.x - a.x)) } : undefined,
})).sort((a, b) => a.name.localeCompare(b.name));
