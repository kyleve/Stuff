import { keepRight, medianPost } from '../world/refuges.ts';
import { bearing, clamp, distance, junctions, mix, offset, roads, type Point, type Pose } from '../world/roads.ts';

// Each section is stored once. A direction names the end entered, which
// distinguishes the two ends of Craighurst even at their shared junction.
export interface Direction {
    line: number;
    reverse: boolean;
}

export interface Exit extends Direction {
    turn: number;
    street: string;
}

export interface Station extends Pose {
    metres: number;
}

export interface RailLine {
    street: string | null;
    points: Station[];
    start: Exit[];
    end: Exit[];
}

export function wrapped(angle: number) {
    return Math.atan2(Math.sin(angle), Math.cos(angle));
}

function measure(points: Point[]) {
    let metres = 0;
    return points.map((p, i) => {
        const a = points[i - 1], b = points[i + 1];
        if (a) metres += distance(a, p);
        const heading = a && b ? bearing(a, p) + wrapped(bearing(p, b) - bearing(a, p)) / 2
            : a ? bearing(a, p) : bearing(p, b);
        return { x: p.x, z: p.z, metres, heading };
    });
}

export function at(points: Station[], metres: number): Pose {
    let low = 0, high = points.length - 1;
    while (high - low > 1) {
        const mid = (low + high) >> 1;
        if (points[mid].metres < metres) low = mid;
        else high = mid;
    }
    const a = points[low], b = points[high];
    const t = (metres - a.metres) / (b.metres - a.metres);
    return { ...mix(a, b, t), heading: a.heading + t * wrapped(b.heading - a.heading) };
}

function streetTrack(center: Station[], start: number, end: number, street: string) {
    const count = Math.ceil((end - start) / 2);
    const samples: Point[] = [];
    for (let i = 0; i <= count; i++) {
        // Ease the short chords in the survey over a truck length. The
        // symmetric window leaves the surveyed straights exactly in place.
        const s = start + (end - start) * i / count;
        const p = at(center, s);
        const q = { x: 0, z: 0 };
        for (let k = -7; k <= 7; k++) {
            const station = at(center, s + k * 2);
            q.x += station.x / 15;
            q.z += station.z / 15;
        }
        // Swing wide of the pole on the inside of Danbury's tight
        // elbow. The belly of the long rigid R68 cuts inside its trucks.
        if (street === 'Danbury Way') {
            const gap = distance(q, { x: -610, z: -250 });
            const t = clamp((56 - gap) / 32, 0, 1);
            q.z += 2.6 * t * t * (3 - 2 * t);
        }
        if (street === 'Roger Stevens Drive') {
            // The eastbound lane passes south of the keep-right sign and
            // traffic mast. Move over before the concrete refuge starts.
            const gap = Math.max(keepRight.x - q.x, q.x - medianPost.x, 0);
            const t = clamp(1 - gap / 36, 0, 1);
            samples.push(offset(q, p.heading, 2.45 * t * t * (3 - 2 * t)));
        } else {
            samples.push(q);
        }
    }
    return measure(samples);
}

interface Approach extends Direction {
    outward: Pose;
    trim: number;
}

// Trim the legs independently. Two junctions on Fourth Line are only
// 15.6 m apart. A fixed trim on both ends would reverse that section.
function connector(a: Approach, b: Approach) {
    const start = a.outward, end = b.outward;
    const turn = wrapped(end.heading - start.heading - Math.PI);
    const handle = (2 / 3) * (1 - Math.tan(turn / 4) ** 2);
    // Meet both tangent rays at their common corner. Shorten the arc
    // on the longer approach instead of twisting its far end to fit.
    const gap = distance(start, end), axis = bearing(start, end);
    const incoming = gap * Math.sin(end.heading - axis) / Math.sin(turn);
    const outgoing = gap * Math.sin(axis - start.heading - Math.PI) / Math.sin(turn);
    const tangent = Math.min(incoming, outgoing, 14.3 * Math.tan(Math.abs(turn) / 2));
    const arc = Math.abs(turn) > 0.55 && tangent > 7;
    const p = arc ? offset(start, start.heading, 0, tangent - incoming) : start;
    const q = arc ? offset(end, end.heading, 0, tangent - outgoing) : end;
    const c = offset(p, start.heading, 0, -(arc ? tangent : a.trim) * handle);
    const d = offset(q, end.heading, 0, -(arc ? tangent : b.trim) * handle);
    const count = Math.ceil(a.trim + b.trim);
    const curve = Array.from({ length: count + 1 }, (_, i) => {
        const t = i / count;
        const mid = mix(c, d, t);
        return mix(mix(mix(p, c, t), mid, t), mix(mid, mix(d, q, t), t), t);
    });
    if (distance(p, start) > 0.01) curve.unshift(start);
    else curve[0] = start;
    if (distance(q, end) > 0.01) curve.push(end);
    else curve[curve.length - 1] = end;
    const path = measure(curve);
    path[0].heading = start.heading + Math.PI;
    path[path.length - 1].heading = end.heading;
    return { turn, path };
}

function network() {
    const lines: RailLine[] = [];
    const nodes = new Map<Point, Approach[]>();
    const runs = roads.filter(road => road.name !== 'Turn Lane');
    // The two staggered crossings on Fourth Line are closer than a tram
    // length. Give them one interlocked set of points.
    const hasJunction = (p: Point) => junctions.some(j => distance(j, p) === 0 &&
        j.approaches.filter(a => a.road.name !== 'Turn Lane').length > 1);
    const short = runs.filter(r => measure(r.points).at(-1)!.metres < 25 &&
        hasJunction(r.points[0]) && hasJunction(r.points.at(-1)!));
    const streets = runs.filter(r => !short.includes(r));
    for (const [line, road] of streets.entries()) {
        const center = measure(road.points);
        const length = center.at(-1)!.metres;
        const ends = [center[0], center.at(-1)!].map(p => {
            const join = short.find(r => distance(r.points.at(-1)!, p) === 0);
            return junctions.find(j => distance(join?.points[0] ?? p, j) === 0)!;
        });
        const trims = ends.map(key => {
            const terminal = key.approaches.filter(a => a.road.name !== 'Turn Lane').length === 1;
            return terminal ? 4 : Math.min(18, length * 0.46);
        });
        const points = streetTrack(center, trims[0], length - trims[1], road.name);
        lines.push({ street: road.name, points, start: [], end: [] });
        for (const [i, key] of ends.entries()) {
            const reverse = i === 1;
            const p = reverse ? points.at(-1)! : points[0];
            const outward = { ...p, heading: p.heading + (reverse ? Math.PI : 0) };
            if (!nodes.has(key)) nodes.set(key, []);
            nodes.get(key)!.push({ line, reverse, outward, trim: trims[i] });
        }
    }

    function connect(from: Approach, to: Approach, reverse: boolean, turn: number): Exit {
        const source = lines[from.line];
        const exits = from.reverse ? source.end : source.start;
        exits.push({ line: lines.length, reverse, turn, street: lines[to.line].street! });
        return { line: from.line, reverse: from.reverse, street: source.street!, turn: 0 };
    }
    for (const legs of nodes.values()) {
        for (const [i, a] of legs.entries()) {
            for (const b of legs.slice(i + 1)) {
                const { turn, path } = connector(a, b);
                // No hairpin across the pointed end of a fork.
                if (Math.abs(turn) > 1.86) continue;
                const start = [connect(a, b, false, turn)];
                const end = [connect(b, a, true, -turn)];
                lines.push({ street: null, points: path, start, end });
            }
        }
    }
    for (const line of lines) {
        for (const exits of [line.start, line.end]) exits.sort((a, b) => a.turn - b.turn);
    }
    return lines;
}

export const rails = network();
