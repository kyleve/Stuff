import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { Color, Raycaster, Vector3 } from 'three';
import { courtLines } from '../src/world/parkPaint.ts';
import { buildings, yard, type Building } from '../src/world/buildings.ts';
import profiles from '../src/world/data/roofs.json' with { type: 'json' };
import { Faces } from '../src/world/geometry.ts';
import { profile, roofPanels } from '../src/world/roofs.ts';
import { roofline } from '../src/world/roofline.ts';
import { facadeAtlas } from '../src/world/facadeAtlas.ts';
import { laneSurface } from '../src/world/laneSurface.ts';
import { highways } from '../src/world/highways.ts';
import { crossSection } from '../src/world/laneProfile.ts';
import { parkingLots } from '../src/world/parking.ts';
import { approaches, crossing } from '../src/world/traffic.ts';
import { sideStreets } from '../src/world/turns.ts';
import { distance, junctions, mix, offset, segments, turningCircles, type Point } from '../src/world/roads.ts';

void test('each measured ridge lands inside a single roof above the eaves and garage door', () => {
    const fitted = buildings.filter(b => b.ridge);
    assert.equal(fitted.length, profiles.length);
    for (const h of buildings) {
        if (!h.style && !h.ridge) continue;
        const { eave, across, ridgeOffset, hip } = profile(h);
        const span = across ? h.depth : h.width;
        const length = across ? h.width : h.depth;
        assert.ok(eave < h.height && Math.abs(ridgeOffset) < span / 2);
        assert.ok(hip >= 0 && hip < length / 2 + 0.43);
        if (h.drive) assert.ok(eave >= 2.46);
    }
});

void test('both roof slopes and both hips receive shadows on their upper face', () => {
    for (const across of [true, false]) {
        const faces = new Faces();
        const point = (x: number, y: number, z: number) => across ? new Vector3(z, y, -x) : new Vector3(x, y, z);
        roofPanels({ width: 9, depth: 12, eave: 3, peak: 5, hip: 2.3, ridgeOffset: 1.2, roof: new Color(), across }, point, faces);
        const normals = faces.geometry().getAttribute('normal');
        assert.equal(normals.count, 16);
        for (let i = 0; i < normals.count; i += 4) {
            assert.ok(normals.getY(i) > 0, 'Downward roof panel ' + i / 4);
        }
    }
});

// Use measured elevations above each building's pad. A change to the
// ridge direction, the offset or the order of the corners changes the hits.
function checkRoof(house: Building, samples: number[][]) {
    const faces = new Faces();
    roofline(house, () => 0, faces);
    const mesh = faces.mesh();
    for (const [x, z, height] of samples) {
        const p = yard(house, x, z);
        const ray = new Raycaster(new Vector3(p.x, 20, p.z), new Vector3(0, -1, 0));
        const [hit] = ray.intersectObject(mesh);
        assert.ok(Math.abs(hit.point.y - height) < 0.22, JSON.stringify({ p, height, actual: hit.point.y }));
        assert.ok(hit.face && hit.face.normal.y > 0);
    }
}

void test('the distant roofs on Garmil and Church keep their measured hip and ridge directions', () => {
    checkRoof(buildings.find(h => h.x === -545.2 && h.z === 1563.9)!,
        [[0, 0, 4.95], [9.3, 0, 4.5], [0, -4.4, 3.77]]);
    checkRoof(buildings.find(h => h.x === -455.7 && h.z === 986.5)!,
        [[0, 0, 7.35], [4.6, 0, 4.68]]);
});

void test('the two roof levels at Alfred Taylor meet above the west entrance', () => {
    checkRoof(buildings.find(h => h.landmark === 'taylorHall')!,
        [[-3, 0, 6.96], [-1, 0, 8.77], [0, 14, 5.0], [0, -17, 4.98]]);
});

void test('the park roofs keep the cupola, the hip and the slope over the open porch', () => {
    checkRoof(buildings.find(h => h.landmark === 'picnicShelter')!,
        [[0, 0, 7.91], [3.52, 0, 5.74], [-3.7, 1.44, 4.51], [3.57, 2.2, 3.84]]);
    checkRoof(buildings.find(h => h.landmark === 'ballHouse')!, [[0, 0, 4.26], [3, 3, 3.09]]);
    checkRoof(buildings.find(h => h.landmark === 'ballStore')!, [[-5, 1, 3.5], [-1.43, 0, 4.66], [2, 2, 3.65]]);
});

void test('the shared roof over the store and porch closes at both gables', () => {
    const store = buildings.find(h => h.landmark === 'ballStore')!;
    const faces = new Faces();
    roofline(store, () => 0, faces);
    const mesh = faces.mesh();
    for (const side of [-1, 1]) {
        const eye = yard(store, -1.43, 12 * side);
        const p = yard(store, -1.43, 0);
        const direction = new Vector3(p.x - eye.x, 0, p.z - eye.z).normalize();
        const ray = new Raycaster(new Vector3(eye.x, 4, eye.z), direction);
        const [hit] = ray.intersectObject(mesh);
        assert.ok(hit && Math.abs(hit.distance - (12 - store.depth / 2)) < 0.02);
    }
});

void test('the garage doors opposite the start keep their own shadows when a batch changes order', async () => {
    const bytes = await readFile(new URL('../public/facades.bin', import.meta.url));
    const atlas = await facadeAtlas(new Response(bytes));
    // Two adjacent panels from the Court light bake. The key should
    // survive the rounding to Float32 when Three uploads each quad.
    const left = [
        19.09559, 90.11788, 8.15344, 18.63534, 90.11788, 10.57,
        18.63534, 92.54788, 10.57, 19.09559, 92.54788, 8.15344,
    ];
    const right = [
        18.56798, 90.11788, 10.92365, 18.10773, 90.11788, 13.34021,
        18.10773, 92.54788, 13.34021, 18.56798, 92.54788, 10.92365,
    ];
    const result = atlas(new Float32Array([...left, ...right]));
    assert.ok(result.every(n => n > 0 && n < 65535));
    assert.notDeepEqual(result.slice(0, 8), result.slice(8));
    assert.deepEqual(atlas([...right, ...left]), new Uint16Array([...result.slice(8), ...result.slice(0, 8)]));
    const moved = left.map((n, i) => i % 3 ? n : n + 0.14);
    assert.deepEqual(atlas(moved), new Uint16Array(8));
});

void test('a broken centre line carries its phase and correct passing side through a survey join', () => {
    const { roger, prince, fourth } = highways;
    const a = crossSection(roger, 2489), b = crossSection(roger, 2491);
    // The City splits this road at x 657.4, midway through a series
    // of passing dashes on the north side of Roger Stevens.
    assert.ok(roger.at(2489).x < 657.4 && roger.at(2491).x > 657.4);
    assert.deepEqual([a.phase, a.cycle, a.left, a.right], [2337.3, 9.4, 3.2, 9.4]);
    assert.deepEqual([b.phase, b.cycle, b.left, b.right], [a.phase, a.cycle, a.left, a.right]);
    const field = crossSection(roger, 184);
    assert.ok(field.yellowLeft === 0);
    assert.equal(field.right, 0);
    const west = crossSection(fourth, 918);
    assert.ok(west.left === west.cycle && west.right < west.cycle);
    const mouth = crossSection(prince, 1881);
    assert.equal(mouth.left + mouth.right, 0);
});

void test('the Danbury double yellow opens across the junction and returns around a striped island', () => {
    const p = (metres: number) => crossSection(highways.prince, metres);
    assert.ok(p(1120).yellowRight < -1.3 && p(1120).divider > 2 && p(1120).whiteRight > 5);
    assert.ok(p(1120).dividerPhase > 0 && p(1150).dividerPhase < 0);
    for (const s of [661, 1188]) {
        assert.equal(p(s).left + p(s).right, 0);
        assert.equal(p(s).dividerPhase, 0);
        assert.equal(p(s).showLeft, false);
    }
    assert.ok(p(1188).showRight);
    const island = p(1210);
    assert.ok(island.yellowRight - island.yellowLeft > 3 && island.divider < -4);
    assert.ok(island.dividerPhase < 0 && p(1231).dividerPhase > 0);
    assert.ok(p(1316).yellowRight - p(1316).yellowLeft < 0.1);
});

void test('the wheel paths at Danbury stay in their lanes around the island and on both tapers', () => {
    let last = crossSection(highways.prince, 884).tracks;
    for (let s = 885; s <= 1395; s++) {
        const p = crossSection(highways.prince, s);
        const { left, right, strength, turn } = p.tracks;
        assert.ok(Math.abs(left - last.left) < 0.1 && Math.abs(right - last.right) < 0.1);
        assert.ok(left + 0.9 < p.yellowLeft && right - 0.9 > Math.max(p.yellowRight, p.divider));
        if (p.showLeft) assert.ok(left - 0.9 > p.whiteLeft);
        if (p.showRight) assert.ok(right + 0.9 < p.whiteRight);
        if (strength > 0) {
            assert.ok(turn + 0.9 < p.divider);
            assert.ok(turn - 0.9 > (p.divider > 0 ? p.yellowRight : p.whiteLeft));
        }
        last = p.tracks;
    }
    assert.ok(crossSection(highways.prince, 1120).tracks.strength > 0.5);
    assert.ok(crossSection(highways.prince, 1210).tracks.strength > 0.4);
    assert.equal(crossSection(highways.prince, 1188).tracks.strength, 0);
});

void test('stop bars, court lines and parking stripes share the same vector record across every cell they cross', () => {
    const { laneIndex, laneGeometry, paintRow } = laneSurface(3800);
    const index = laneIndex.image.data;
    const { width: columns, data } = laneGeometry.image;
    assert.ok(index instanceof Uint16Array && data instanceof Float32Array);
    assert.equal(columns % 2, 0, 'each stroke must fit its endpoints and style on the same row');
    const marks = data.subarray(paintRow * columns * 4);
    const cell = (x: number) => Math.floor(x / 2 + laneIndex.image.width / 2);
    const check = (a: Point, b: Point, width: number) => {
        for (let k = 0; k <= 20; k++) {
            const p = mix(a, b, k / 20);
            const first = index[2 * (cell(p.z) * laneIndex.image.width + cell(p.x)) + 1];
            const count = marks[first * 8 + 7];
            assert.ok(first && count > 0 && (first + count) * 8 <= marks.length);
            let found = false;
            for (let j = first * 8; j < (first + count) * 8; j += 8) {
                const expected = [a.x, a.z, b.x, b.z, width, width, 1];
                if (expected.every((v, i) => Math.abs(v - marks[j + i]) < 0.0001)) found = true;
            }
            assert.ok(found, 'missing white stripe at ' + JSON.stringify(p));
        }
    };
    for (const line of courtLines) for (let i = 1; i < line.length; i++) check(line[i - 1], line[i], 0.085);
    for (const { stop } of sideStreets) check(stop[0], stop[1], 0.45);
    for (const { outward, width, stop } of approaches) {
        check(offset(crossing, outward, -width / 2 + 0.14, stop), offset(crossing, outward, 0, stop), 0.46);
    }
    for (const lot of parkingLots) {
        for (const line of lot.stripes) check(line[0], line[1], 0.135);
    }
});

void test('each marked street stays in the lane lookup between junctions, including across survey seams', () => {
    const span = 3800;
    const { laneIndex, laneGeometry, paintRow } = laneSurface(span);
    const { width, data } = laneIndex.image;
    assert.ok(data instanceof Uint16Array);
    const cell = (x: number) => Math.floor((x / span + 0.5) * width);
    const at = (p: Point) => data[2 * (cell(p.z) * width + cell(p.x))];
    const geometry = laneGeometry.image.data;
    assert.ok(geometry instanceof Float32Array);
    for (const route of Object.values(highways)) {
        for (const { part, start } of route.steps) {
            const column = segments.indexOf(part) + 1;
            const i = 4 * (2 * laneGeometry.image.width + column);
            assert.ok(Math.abs(geometry[i + 2] - start) < 0.001);
            const row = geometry[i + 3];
            assert.ok(row >= 3 && row + 3 < paintRow);
            assert.ok(laneGeometry.image.width > Math.ceil(start + part.length));
        }
    }
    for (const circle of turningCircles) {
        // The 2 m index can change segments in the middle of the fade.
        // Check the lookup at the actual surface of the circle and its approach.
        const chords = new Set<number>();
        for (let dx = -20; dx <= 20; dx++) for (let dz = -20; dz <= 20; dz++) {
            const id = at({ x: circle.x + dx, z: circle.z + dz });
            if (!id || segments[id - 1].road.name !== circle.name) continue;
            chords.add(id);
            const i = 4 * (2 * laneGeometry.image.width + id);
            assert.ok(Math.abs(geometry[i + 1] - circle.x) < 0.001 && Math.abs(geometry[i + 2] - circle.z) < 0.001);
            assert.ok(Math.abs(geometry[i + 3] + circle.radius) < 0.001);
        }
        assert.ok(chords.size > 0, circle.name);
        if (circle.name === 'Autumn Meadow Way') assert.ok(chords.size > 1);
    }
    const crossings = junctions.filter(node => node.approaches.filter(a => a.road.width >= 8).length >= 3);
    for (const node of crossings) assert.equal(at(node), 0);
    for (const { a, heading, length, road } of segments) {
        if (road.width < 8) continue;
        for (let d = 0.5; d < length; d++) {
            const p = offset(a, heading, 0, d);
            if (crossings.some(node => distance(p, node) < 13)) continue;
            const id = at(p);
            assert.ok(id > 0 && id <= segments.length && id < laneGeometry.image.width, `Missing paint on ${road.name} at ${p.x}, ${p.z}`);
            assert.equal(segments[id - 1].road.name, road.name);
        }
    }
});
