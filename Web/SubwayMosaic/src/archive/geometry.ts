import type { Point } from './diagram.ts';
import { between, type Position } from './landscape.ts';

export const distance = (a: Point, b: Point) => Math.hypot(a.x - b.x, a.y - b.y);

export function normal(a: Point, b: Point) {
    const length = distance(a, b) || 1;
    return { x: (b.y - a.y) / length, y: (a.x - b.x) / length };
}

// Sample circular arcs once when the map opens. Both layouts then have
// ordinary vertices, including long geographic curves that straighten
// into a single ribbon in the diagram.
function rounded(points: Point[], radius: (i: number) => number) {
    const result = [points[0]];
    for (let i = 1; i < points.length - 1; i++) {
        const before = points[i - 1], p = points[i], after = points[i + 1];
        const a = distance(before, p), b = distance(p, after);
        if (a < .001 || b < .001) continue;
        const start = Math.atan2(p.y - before.y, p.x - before.x);
        const turn = Math.atan2(after.y - p.y, after.x - p.x) - start;
        const angle = Math.atan2(Math.sin(turn), Math.cos(turn));
        if (Math.abs(angle) < .02) continue;
        // Adjacent turns can use at most half of their shared segment.
        const reach = Math.min(a * (i === 1 ? .98 : .48), b * (i === points.length - 2 ? .98 : .48));
        const tangent = Math.tan(angle / 2);
        const length = Math.min(reach, radius(i - 1) * Math.abs(tangent));
        const r = length / tangent;
        const entry = between(p, before, length / a);
        const x = entry.x - r * Math.sin(start), y = entry.y + r * Math.cos(start);
        const steps = Math.ceil(Math.abs(angle) * 6);
        for (let j = 0; j <= steps; j++) {
            const heading = start + angle * j / steps;
            result.push({ x: x + r * Math.sin(heading), y: y - r * Math.cos(heading) });
        }
    }
    result.push(points.at(-1)!);
    return result;
}

function fractions(points: Point[]) {
    const lengths = [0];
    for (let i = 1; i < points.length; i++) lengths.push(lengths[i - 1] + distance(points[i - 1], points[i]));
    const total = lengths.at(-1)!;
    return lengths.map(length => length / total);
}

function pointAt(path: Point[], times: number[], t: number) {
    let i = 1;
    while (times[i] < t) i++;
    return between(path[i - 1], path[i], (t - times[i - 1]) / (times[i] - times[i - 1]));
}

// Pair the same fraction of the trip in each projection. Keep every
// original sample so neither view loses a bend to the other one's grid.
export function pairBends(diagram: Point[], geographic: Point[], radius: (i: number) => number): Position[] {
    if (diagram.length === 2 && geographic.length === 2) return [];
    const a = rounded(diagram, radius), b = rounded(geographic, () => .75);
    const ta = fractions(a), tb = fractions(b);
    const times = [...new Set([...ta, ...tb])].sort((u, v) => u - v);
    return times.slice(1, -1).map(t => ({ diagram: pointAt(a, ta, t), geographic: pointAt(b, tb, t) }));
}
