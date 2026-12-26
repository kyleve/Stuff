import { bearing, clamp, distance, mix, offset, projection, segments, separationSquared, type Point } from './roads.ts';

export const prince = 'Prince of Wales Drive';
export const fourth = 'Fourth Line Road';
export const roger = 'Roger Stevens Drive';

// The survey splits the same street at each intersection. Keep one
// distance along the full route for paint, overhead lines and signs.
// The marked roads all run from their western end towards the east.
function chain(name: string) {
    const path = segments.filter(s => s.road.name === name)
        .sort((a, b) => a.road.points[0].x - b.road.points[0].x);
    let length = 0;
    const steps = path.map((part, i) => {
        if (i && distance(path[i - 1].b, part.a) > 0.01) throw new Error('Disconnected centreline on ' + name);
        const start = length;
        length += part.length;
        return { part, start, end: length };
    });
    function at(metres: number, right = 0) {
        const s = clamp(metres, 0, length);
        const { start, part } = steps.find(step => step.end >= s)!;
        return { ...offset(part.a, part.heading, right, s - start), heading: part.heading };
    }
    function metres(point: Point) {
        let best = Infinity, s = 0;
        for (const { part, start } of steps) {
            const d = separationSquared(point, part);
            if (d >= best) continue;
            best = d;
            s = start + projection(point, part) * part.length;
        }
        return s;
    }
    return { name, steps, length, at, metres };
}

export const highways = {
    prince: chain(prince),
    fourth: chain(fourth),
    roger: chain(roger),
    church: chain('Church Street'),
    third: chain('Third Line Road S.'),
};

export type Highway = ReturnType<typeof chain>;

// A bay spans the space between two posts. Sample each post on the
// centreline so the rails and their collision boxes follow the bend.
function steelRail(first: number, last: number, right: number) {
    const bays = Math.round((last - first) / 1.905);
    const posts = Array.from({ length: bays + 1 }, (_, i) =>
        highways.prince.at(first + (last - first) * i / bays, right));
    return posts.slice(1).map((b, i) => {
        const a = posts[i];
        return {
            ...mix(a, b, 0.5), width: 0.31, height: 0.8, depth: distance(a, b), yaw: -bearing(a, b),
            a, b, side: Math.sign(right), first: !i, last: i === bays - 1,
        };
    });
}

export const guardrails = [
    ...steelRail(1506, 1726.98, -6.32),
    ...steelRail(2035.14, 2235.17, 7.6),
    ...steelRail(2085.2, 2235.17, -6.12),
];
