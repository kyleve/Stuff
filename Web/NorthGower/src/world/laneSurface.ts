import { DataTexture, FloatType, RedIntegerFormat, RGBAFormat, UnsignedShortType } from 'three';
import { clamp, junctions, segments, separationSquared, type Point } from './roads.ts';

// Near Russvern the coarse shoulders reach the travel lanes. The edge
// lines disappear along the same stretch.
export const gravelSection = { street: 'Prince of Wales Drive', north: -411, south: 56, asphalt: 7.74 };

// The roadside photos show gaps in the white edge lines through town
// and beside the gravel shoulders near Russvern. These are the estimated
// north and south limits, in local metres, of each unpainted stretch.
function unmarked(name: string) {
    switch (name) {
        case gravelSection.street: return [gravelSection.north, gravelSection.south];
        case 'Church Street': return [720, 1330];
        case 'Fourth Line Road': return [451, 996];
        case 'Roger Stevens Drive': return [613, 816];
        default: return [0, 0];
    }
}

// Between the creek and the school, a stripe separates the west curb
// lane from traffic. Store the start and end southings and the distances
// from yellow to white on the west and east sides. Zero omits a line.
function edgeLines(name: string) {
    return name === 'Church Street' ? [896, 1210, 3, 0] : [0, 0, 0, 0];
}

// Store a segment number per two-metre square, not a picture of the lines.
// The shader can then resolve a 12 cm stripe at any camera distance. Each
// record includes the adjoining chords for pixels on either side of a bend.
export function laneSurface(span: number) {
    const size = span / 2;
    const indices = new Uint16Array(size * size);
    const distances = new Float32Array(indices.length).fill(Infinity);
    const chords = new Float32Array((segments.length + 1) * 16);
    const coordinate = (i: number) => 2 * i + 1 - span / 2;
    const cell = (x: number) => clamp(Math.floor((x + span / 2) / 2), 0, size - 1);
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
    const reach = 8.25;
    for (const [i, part] of segments.entries()) {
        const { a, b, road } = part;
        const before = neighbours.get(key(road.name, a))?.find(p => p !== b) ?? a;
        const after = neighbours.get(key(road.name, b))?.find(p => p !== a) ?? b;
        const id = i + 1;
        chords.set([a.x, a.z, b.x, b.z, before.x, before.z, after.x, after.z,
            road.width / 2, ...unmarked(road.name), road.name === gravelSection.street ? 1 : 0,
            ...edgeLines(road.name)], 16 * id);
        const left = cell(Math.min(a.x, b.x) - reach), right = cell(Math.max(a.x, b.x) + reach);
        const bottom = cell(Math.max(a.z, b.z) + reach);
        for (let row = cell(Math.min(a.z, b.z) - reach); row <= bottom; row++) {
            for (let col = left; col <= right; col++) {
                const p = { x: coordinate(col), z: coordinate(row) };
                const d = separationSquared(p, part);
                // Keep through markings continuous across the mouth of a side street.
                const weight = d + (road.width < 8 ? 42 : 0);
                const index = row * size + col;
                if (d < reach * reach && weight < distances[index]) {
                    distances[index] = weight;
                    indices[index] = id;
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
                    indices[row * size + col] = 0;
                }
            }
        }
    }
    const laneIndex = new DataTexture(indices, size, size, RedIntegerFormat, UnsignedShortType);
    const laneGeometry = new DataTexture(chords, 4, segments.length + 1, RGBAFormat, FloatType);
    laneIndex.needsUpdate = laneGeometry.needsUpdate = true;
    return { laneIndex, laneGeometry };
}
