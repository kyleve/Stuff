import { DataTexture, FloatType, RGIntegerFormat, RGBAFormat, UnsignedShortType } from 'three';
import { highways, prince } from './highways.ts';
import { streetPaint } from './streetPaint.ts';
import { crossSection } from './laneProfile.ts';
import { clamp, junctions, segments, separationSquared, type Point } from './roads.ts';

// Near Russvern the coarse shoulders reach the travel lanes. The edge
// lines disappear along the same stretch.
export const gravelSection = { street: prince, north: -383, south: 56, asphalt: 7.74 };

// Store a segment number per two-metre square, not a picture of the lines.
// The shader can then resolve a 12 cm stripe at any camera distance. Each
// record includes the adjoining chords for pixels on either side of a bend.
export function laneSurface(span: number) {
    const size = span / 2;
    const indices = new Uint16Array(size * size * 2);
    const distances = new Float32Array(size * size).fill(Infinity);
    const cell = (x: number) => clamp(Math.floor((x + span / 2) / 2), 0, size - 1);
    const paint = streetPaint(indices, size, cell);
    // Share one sampler for the chords, metre profiles and paint. Each
    // stroke uses a pair of texels that must stay together in the same row.
    const routes = Object.values(highways);
    const width = Math.max(segments.length + 1, ...routes.map(route => Math.ceil(route.length) + 2));
    const columns = 2 * Math.ceil(width / 2);
    const profileRows = 4;
    const paintRow = 3 + profileRows * routes.length;
    const rows = paintRow + Math.ceil(paint.length / (columns * 4));
    const table = new Float32Array(columns * rows * 4);
    table.set(paint, paintRow * columns * 4);
    const put = (row: number, column: number, values: number[]) => table.set(values, (columns * row + column) * 4);
    const profiles = new Map<typeof segments[number], { start: number; row: number }>();
    for (const [index, route] of routes.entries()) {
        const row = 3 + index * profileRows;
        for (const { part, start } of route.steps) profiles.set(part, { start, row });
        for (let m = 0; m <= Math.ceil(route.length) + 1; m++) {
            const p = crossSection(route, m);
            put(row, m, [p.phase, p.cycle, p.left, p.right]);
            put(row + 1, m, [p.yellowLeft, p.yellowRight, p.whiteLeft, p.whiteRight]);
            put(row + 2, m, [Number(p.showLeft), Number(p.showRight), p.divider, p.dividerPhase]);
            put(row + 3, m, [p.tracks.left, p.tracks.right, p.tracks.turn, p.tracks.strength]);
        }
    }
    const coordinate = (i: number) => 2 * i + 1 - span / 2;
    // Intersections split a street into separate survey records. Join
    // both directions by position so a stripe can cross those seams.
    const neighbours = new Map<string, Point[]>();
    const key = (name: string, p: Point) => name + ',' + p.x + ',' + p.z;
    for (const { road, a, b } of segments) {
        for (const [end, other] of [[a, b], [b, a]]) {
            const k = key(road.name, end);
            const list = neighbours.get(k) ?? [];
            list.push(other);
            neighbours.set(k, list);
        }
    }
    for (const [i, part] of segments.entries()) {
        const { a, b, road } = part;
        const before = neighbours.get(key(road.name, a))?.find(p => p !== b) ?? a;
        const after = neighbours.get(key(road.name, b))?.find(p => p !== a) ?? b;
        const id = i + 1;
        const profile = profiles.get(part);
        // The turn pocket at Danbury extends almost twelve metres
        // from the survey axis. Let its edge wrap into the side street.
        const widened = road.name === prince && profile && profile.start < 1268 && profile.start + part.length > 1164;
        const reach = widened ? 13.5 : 8.25;
        put(0, id, [a.x, a.z, b.x, b.z]);
        put(1, id, [before.x, before.z, after.x, after.z]);
        // A positive fourth component selects a highway profile. A
        // negative one encodes the turning radius. All chords of an
        // approach need the same centre, even the short chords on bends.
        const { width, circle } = road;
        if (profile) put(2, id, [width / 2, Number(road.name === prince), profile.start, profile.row]);
        else if (circle) put(2, id, [width / 2, circle.x, circle.z, -circle.radius]);
        else put(2, id, [width / 2, 0, 0, 0]);
        const left = cell(Math.min(a.x, b.x) - reach), right = cell(Math.max(a.x, b.x) + reach);
        const bottom = cell(Math.max(a.z, b.z) + reach);
        for (let row = cell(Math.min(a.z, b.z) - reach); row <= bottom; row++) {
            for (let col = left; col <= right; col++) {
                const p = { x: coordinate(col), z: coordinate(row) };
                const d = separationSquared(p, part);
                // Keep through markings continuous across the mouth of a side street.
                const weight = road.width >= 8 ? d : d + (road.name === 'Danbury Way' ? 174 : 42);
                const index = row * size + col;
                if (d < reach * reach && weight < distances[index]) {
                    distances[index] = weight;
                    indices[2 * index] = id;
                }
            }
        }
    }
    // Leave space between intersecting sets of markings. The separate
    // stop bars and crosswalks span the gap at the signal.
    for (const node of junctions) {
        if (node.approaches.filter(a => a.road.width >= 8).length < 3) continue;
        const radius = 11;
        for (let row = cell(node.z - radius); row <= cell(node.z + radius); row++) {
            for (let col = cell(node.x - radius); col <= cell(node.x + radius); col++) {
                if (Math.hypot(coordinate(col) - node.x, coordinate(row) - node.z) < radius) {
                    indices[2 * (row * size + col)] = 0;
                }
            }
        }
    }
    const laneIndex = new DataTexture(indices, size, size, RGIntegerFormat, UnsignedShortType);
    const laneGeometry = new DataTexture(table, columns, rows, RGBAFormat, FloatType);
    laneIndex.needsUpdate = laneGeometry.needsUpdate = true;
    return { laneIndex, laneGeometry, paintRow };
}
