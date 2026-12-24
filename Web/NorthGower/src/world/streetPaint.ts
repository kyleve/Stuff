import { DataTexture, FloatType, RGBAFormat } from 'three';
import { parkingLots } from './parking.ts';
import { courtLines, yellowLines } from './parkPaint.ts';
import { accessHatching } from './recreationSite.ts';
import { keepRight, medianLines, turnLine } from './refuges.ts';
import { bearing, distance, merges, mix, nearestRoad, offset, type Point } from './roads.ts';
import { approaches, crossing } from './traffic.ts';
import { sideStreets, turnArrows } from './turns.ts';

// A merging lane tapers into the through lane. Mark the old shoulder
// with dashes until there is no longer room for two cars side by side.
const mergeLines = merges.map(({ name, width, points }) => {
    const outside: Point[] = [], inside: Point[] = [], divider: Point[] = [];
    for (const [i, v] of points.entries()) {
        const heading = bearing(points[i - 1] ?? v, points[i + 1] ?? v);
        const edge = offset(v, heading, width / 2 - 0.24);
        outside.push(edge);
        const centre = nearestRoad(offset(v, heading, -width / 2));
        if (centre.road.name !== name) continue;
        const border = offset(centre, centre.heading, centre.road.width / 2 - 0.39);
        inside.push(border);
        if (distance(edge, border) > 1.64) divider.push(offset(border, centre.heading, -0.39));
    }
    return { outside, inside, divider };
});

// Draw into separate channels so the ground shader can erase the
// edge of a lane under a junction and apply new markings over it.
const erase = 0, white = 1, yellow = 2;
interface Stroke { a: Point; b: Point; channel: number; width: number; tip: number }

function markings() {
    const marks: Stroke[] = [];
    function stripe(path: Point[], channel: number, width: number, dash?: [number, number]) {
        let travelled = 0;
        for (let i = 1; i < path.length; i++) {
            const a = path[i - 1], b = path[i];
            const length = distance(a, b);
            if (length < 0.001) continue;
            if (!dash) {
                marks.push({ a, b, channel, width, tip: width });
                continue;
            }
            // Carry a dash across short chords on a curve.
            const period = dash[0] + dash[1];
            for (let s = -(travelled % period); s < length; s += period) {
                const start = Math.max(0, s), end = Math.min(s + dash[0], length);
                if (end - start < 0.001) continue;
                marks.push({ a: mix(a, b, start / length), b: mix(a, b, end / length), channel, width, tip: width });
            }
            travelled += length;
        }
    }
    for (const mouth of sideStreets) {
        stripe(mouth.yellow, yellow, 0.12);
        stripe(mouth.dash, white, 0.14, [3.2, 2.9]);
        for (const line of mouth.white) stripe(line, white, 0.13);
        stripe(mouth.stop, white, 0.45);
    }
    for (const arrow of turnArrows) {
        const point = (x: number, d: number) => offset(arrow, arrow.heading, x, d);
        stripe([arrow, point(0, 2.65), point(-0.46, 3.3)], white, 0.39);
        marks.push({ a: point(-0.34, 3.3), b: point(-1.38, 3.3), channel: white, width: 2.42, tip: 0.02 });
    }
    for (const { inside, outside, divider } of mergeLines) {
        stripe(inside, erase, 0.64);
        stripe(divider, white, 0.15, [3.15, 3.15]);
        stripe(outside, white, 0.14);
    }
    // Guide the two directions around the nose of the raised median.
    stripe([offset(keepRight, keepRight.heading, 0, -16.3), keepRight], erase, 1.08);
    for (const line of medianLines) stripe(line, yellow, 0.147);
    // The crosswalks follow each leg because Roger Stevens bends here.
    for (const { outward, stop } of approaches) {
        stripe([crossing, offset(crossing, outward, 0, stop)], erase, 10.6);
    }
    stripe(turnLine, white, 0.17);
    for (const { outward, stop, width } of approaches) {
        for (const [along, thickness] of [[stop, 0.46], [stop - 1.36, 0.22], [stop - 4.1, 0.22]]) {
            const left = offset(crossing, outward, -width / 2 + 0.14, along);
            const right = offset(crossing, outward, along === stop ? 0 : width / 2 - 0.14, along);
            stripe([left, right], white, thickness);
        }
    }
    for (const lot of parkingLots) {
        for (const gap of lot.gaps) stripe(gap, erase, 1.55);
        for (const line of lot.stripes) stripe(line, white, 0.135);
    }
    for (const line of accessHatching) stripe(line, yellow, 0.13);
    for (const line of courtLines) stripe(line, white, 0.085);
    for (const line of yellowLines) stripe(line, yellow, 0.068);
    return marks;
}

// The second channel of each lane cell points to a contiguous run of
// strokes. The filter can reach just past the cell, so include neighbours.
// Most of the village has no markings beyond the main lane profile.
export function streetPaint(indices: Uint16Array, size: number, cell: (x: number) => number) {
    const cells = new Map<number, Stroke[]>();
    for (const stroke of markings()) {
        const { a, b, width } = stroke;
        const reach = width / 2 + 0.78;
        const x0 = cell(Math.min(a.x, b.x) - reach), x1 = cell(Math.max(a.x, b.x) + reach);
        const z0 = cell(Math.min(a.z, b.z) - reach), z1 = cell(Math.max(a.z, b.z) + reach);
        for (let z = z0; z <= z1; z++) for (let x = x0; x <= x1; x++) {
            const id = z * size + x;
            const list = cells.get(id) ?? [];
            list.push(stroke);
            cells.set(id, list);
        }
    }
    // Every stroke occupies two consecutive RGBA texels. Reserve
    // record zero for an empty cell. All indices must fit RG16UI.
    const records = [0, 0, 0, 0, 0, 0, 0, 0];
    for (const [cell, list] of cells) {
        indices[2 * cell + 1] = records.length / 8;
        for (const { a, b, channel, width, tip } of list) {
            records.push(a.x, a.z, b.x, b.z, width, tip, channel, list.length);
        }
    }
    if (records.length / 8 > 65536) throw new Error('Too many street paint records for the lane index.');
    const width = 1024, height = Math.ceil(records.length / (width * 4));
    const pixels = new Float32Array(width * height * 4);
    pixels.set(records);
    const paint = new DataTexture(pixels, width, height, RGBAFormat, FloatType);
    paint.needsUpdate = true;
    return paint;
}
