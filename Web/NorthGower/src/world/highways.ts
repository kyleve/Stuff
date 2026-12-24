import { clamp, distance, offset, segments } from './roads.ts';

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
    return { name, steps, length, at };
}

export const highways = {
    prince: chain(prince),
    fourth: chain(fourth),
    roger: chain(roger),
    church: chain('Church Street'),
    third: chain('Third Line Road S.'),
};

export type Highway = ReturnType<typeof chain>;
