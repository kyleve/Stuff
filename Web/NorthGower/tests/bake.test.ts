import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { inflateRawSync } from 'node:zlib';
import { Ray, Vector3 } from 'three';
import type { Archive, GeometryWriter } from '../src/bake/geometry.ts';
import { segments } from '../src/world/roads.ts';
import type { bake } from '../src/bake/native.ts';
import { survey } from '../src/bake/survey.ts';
import { vehicles, type Vehicle } from '../src/car/vehicles.ts';
import { tram } from '../src/tram/dimensions.ts';
import { powell } from '../src/cable/dimensions.ts';
import { rail } from '../src/r68/dimensions.ts';
import { muni, scale } from '../src/muni/dimensions.ts';
import { front, rear } from '../src/car/dimensions.ts';

const resources = {
    'Catalog.ng': new URL('../../../Apple/Apps/NorthGower/Resources/Catalog.ng', import.meta.url),
    'Terrain.ng': new URL('../../../Apple/Apps/NorthGower/Resources/Terrain.ng', import.meta.url),
    'Village.ng': new URL('../../../Apple/Apps/NorthGower/Resources/Village.ng', import.meta.url),
} satisfies Partial<Record<keyof Awaited<ReturnType<typeof bake>>, URL>>;
const read = (file: keyof typeof resources) => readFile(resources[file]);

type Slice = Awaited<ReturnType<Archive['append']>>;
type Mesh = Awaited<ReturnType<GeometryWriter['write']>>;

function unpack(file: Buffer, range: Slice) {
    const bytes = inflateRawSync(file.subarray(range.offset, range.offset + range.length));
    assert.equal(bytes.length, range.size);
    return bytes;
}

async function loadCatalog() {
    const file = await read('Catalog.ng');
    const json = inflateRawSync(file.subarray(4));
    assert.equal(json.byteLength, file.readUInt32LE());
    return JSON.parse(json.toString()) as {
        version: number;
        survey: ReturnType<typeof survey>;
        maps: { records: Slice };
        decals: Awaited<ReturnType<GeometryWriter['decals']>>;
        surfaces: GeometryWriter['surfaces'];
        vehicles: Record<Vehicle, { mesh: Mesh; shadow: Mesh; joints: { name: string; origin: number[]; axis: number[] }[] }>;
    };
}

void test('the bundled streets and lane starts agree with the playable survey', async () => {
    const catalog = await loadCatalog();
    assert.equal(catalog.version, 10);
    assert.deepEqual(Object.keys(catalog.vehicles).sort(), Object.keys(vehicles).sort());
    // Chromium and Node can differ in the last digit of a trig result.
    // Compare the single-precision coordinates Metal actually receives.
    const round = (value: ReturnType<typeof survey>): unknown => JSON.parse(JSON.stringify(value,
        (_, item: unknown) => typeof item === 'number' ? Math.fround(item) : item));
    assert.deepEqual(round(catalog.survey), round(survey()), 'Rebuild the North Gower Apple assets.');
    // Read the actual lane records used to shade the road, too. A stale
    // Terrain.ng could otherwise pass after only updating Catalog.ng.
    const records = unpack(await read('Terrain.ng'), catalog.maps.records);
    for (const [i, { a, b }] of segments.entries()) {
        const first = (i + 1) * 16;
        assert.deepEqual([0, 4, 8, 12].map(offset => records.readFloatLE(first + offset)),
            [a.x, a.z, b.x, b.z].map(Math.fround));
    }
});

void test('the lightweight shadows follow every moving GT part', async () => {
    const car = (await loadCatalog()).vehicles.opel;
    const { shadow, mesh } = car;
    const indices = (model: Mesh) => model.draws.reduce((count, d) => count + d.count, 0);
    assert.deepEqual(new Set(shadow.draws.map(d => d.joint)), new Set(car.joints.map(j => j.name)));
    assert.ok(indices(shadow) > 0 && indices(shadow) < indices(mesh) / 4);
    const bytes = unpack(await read('Village.ng'), shadow.data);
    assert.equal(bytes.length, shadow.vertexCount * 28 + indices(shadow) * 4);
});

void test('each curb entrance clears in both the Metal vehicle and its shadow', async () => {
    const { vehicles: models } = await loadCatalog();
    const village = await read('Village.ng');
    const paired = (distance: number) => [-distance, distance];
    function entrances(id: Vehicle) {
        if (id === 'opel' || id === 'powell') return [];
        if (id === 'r68') return [-1.5, -0.5, 0.5, 1.5].map(n => n * rail.doorPitch * rail.scale);
        if (id === 'gvb15g') return [tram.single, tram.double].flatMap(d => paired(d.centre * tram.scale));
        const c = muni[id];
        const cab = (width: number) => (c.cab - 0.06 - width / 2) * scale;
        const centres = [-cab(c.rightDoor), ...paired(c.inner * scale)];
        if (c.leftDoor) centres.push(cab(c.leftDoor));
        return centres;
    }
    for (const id of Object.keys(vehicles) as Vehicle[]) {
        // Sample both leaves in the solid kick panels. A door can have
        // the right travel in the wrong direction on the rear section.
        const y = id === 'gvb15g' ? 0.37 : id === 'r68' ? 1.29 : 1.03;
        const rays = entrances(id).flatMap(z => paired(0.16).map(offset =>
            new Ray(new Vector3(0.8, y, z + offset), new Vector3(1, 0, 0))));
        for (const mesh of [models[id].mesh, models[id].shadow]) {
            const data = unpack(village, mesh.data);
            const hit = new Vector3();
            const vertex = (i: number) => {
                const offset = data.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
                return new Vector3(data.readFloatLE(offset), data.readFloatLE(offset + 4), data.readFloatLE(offset + 8));
            };
            const covered = new Set<Ray>();
            for (const draw of mesh.draws) {
                if (draw.door) {
                    assert.ok(rays.length > 0, id + ' must not have moving doors');
                    assert.equal(draw.door.clearance < 0, id === 'r68');
                }
                for (let i = draw.first; i < draw.first + draw.count; i += 3) {
                    const a = vertex(i), b = vertex(i + 1), c = vertex(i + 2);
                    if (draw.door) assert.ok(Math.min(a.x, b.x, c.x) > 0.8, id + ' left door moved');
                    if (Math.max(a.x, b.x, c.x) < 0.8 || Math.min(a.y, b.y, c.y) > y || Math.max(a.y, b.y, c.y) < y) continue;
                    if (draw.door) {
                        for (const ray of rays) {
                            if (!ray.intersectTriangle(a, b, c, false, hit)) continue;
                            const z = ray.origin.z;
                            const end = z < 0 ? 'Front' : 'Rear';
                            const link = id === 'gvb15g' && Math.abs(z) < tram.outer * tram.scale;
                            assert.equal(draw.joint, id === 'r68' ? 'Body' : end + (link ? ' link' : ' cab'));
                            covered.add(ray);
                        }
                        for (const v of [a, b, c]) {
                            v.x += draw.door.clearance;
                            v.z += draw.door.slide;
                        }
                    }
                    for (const ray of rays) {
                        assert.ok(!ray.intersectTriangle(a, b, c, false, hit), id + ' blocked at ' + ray.origin.z);
                    }
                }
            }
            assert.equal(covered.size, rays.length, id + ' missing door leaves');
        }
    }
});

void test('the forward leaf on the Boeing and Breda passes inside the cab mirror', async () => {
    const { vehicles: models } = await loadCatalog();
    const village = await read('Village.ng');
    for (const car of [muni.boeing, muni.breda]) {
        const { mesh } = models[car.id];
        const data = unpack(village, mesh.data);
        let outerEdge = 0, mirror = Infinity;
        for (const draw of mesh.draws) {
            if (draw.joint !== 'Front cab') continue;
            for (let i = draw.first; i < draw.first + draw.count; i++) {
                const offset = data.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
                const x = data.readFloatLE(offset) / scale;
                const y = data.readFloatLE(offset + 4) / scale;
                const z = data.readFloatLE(offset + 8) / scale;
                if (z > -car.cab + car.rightDoor) continue;
                if (draw.door) {
                    if (draw.door.slide < 0) outerEdge = Math.max(outerEdge, x + draw.door.clearance / scale);
                } else if (Math.abs(z + car.cab) < 0.3 && y > 2.14 && y < 2.58 && x > car.width / 2 + 0.01) {
                    // At eye level the only fitting beyond the window trim is the mirror.
                    mirror = Math.min(mirror, x);
                }
            }
        }
        assert.ok(outerEdge > car.width / 2 && Number.isFinite(mirror));
        assert.ok(outerEdge < mirror, car.name);
    }
});

void test('the flares on all vehicles sit on the faces of the baked lenses', async () => {
    const { vehicles: models, surfaces } = await loadCatalog();
    const file = await read('Village.ng');
    for (const id of Object.keys(vehicles) as Vehicle[]) {
        const { mesh } = models[id];
        const bytes = unpack(file, mesh.data);
        for (const end of ['head', 'tail'] as const) {
            const { x, y, z } = vehicles[id][end];
            const role = end === 'head' ? 'beam' : id === 'opel' ? 'red' : 'tail';
            for (const side of x === 0 ? [0] : [-1, 1]) {
                let nearest = Infinity;
                for (const draw of mesh.draws) {
                    if (surfaces[draw.surface].role !== role) continue;
                    for (let i = draw.first; i < draw.first + draw.count; i++) {
                        const v = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
                        nearest = Math.min(nearest, Math.hypot(
                            bytes.readFloatLE(v) - side * x, bytes.readFloatLE(v + 4) - y, bytes.readFloatLE(v + 8) - z));
                    }
                }
                assert.ok(nearest < 0.015, `${id} ${end} lens (${side}) is ${nearest} m from its flare`);
            }
        }
    }
});

void test('the packed tyre meshes and pivots use the GT axle positions', async () => {
    const catalog = await loadCatalog();
    const { mesh } = catalog.vehicles.opel;
    const bytes = unpack(await read('Village.ng'), mesh.data);
    for (const [name, axle] of [['Front', front], ['Rear', rear]] as const) {
        for (const side of ['left', 'right']) {
            const pivot = catalog.vehicles.opel.joints.find(p => p.name === name + ' ' + side);
            assert.ok(pivot);
            assert.equal(pivot.origin[2], axle.z);
            assert.equal(pivot.origin[0], (side === 'left' ? -1 : 1) * axle.track / 2);
            let low = Infinity, high = -Infinity;
            for (const draw of mesh.draws) {
                if (draw.joint !== pivot.name || catalog.surfaces[draw.surface].role !== 'tyre') continue;
                for (let i = draw.first; i < draw.first + draw.count; i++) {
                    const index = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4);
                    const z = bytes.readFloatLE(index * 28 + 8);
                    low = Math.min(low, z);
                    high = Math.max(high, z);
                }
            }
            assert.ok(Math.abs((high + low) / 2 - axle.z) < 0.0001, pivot.name);
        }
    }
});

for (const id of ['r68', 'powell'] as const) {
    void test(id + ' keeps all four axles on the road through a full revolution', async () => {
        const { vehicles: models } = await loadCatalog();
        const { mesh, joints, shadow } = models[id];
        const { front, rear } = vehicles[id];
        const { axle: offset, scale } = id === 'r68' ? rail : powell;
        const bytes = unpack(await read('Village.ng'), mesh.data);
        const expected = new Set(id === 'r68' ? ['Body'] : ['Body', 'Grip', 'Track brake']);
        for (const [truck, axle] of [['Front truck', front], ['Rear truck', rear]] as const) {
            expected.add(truck);
            assert.equal(joints.find(j => j.name === truck)?.origin[2], axle.z);
            for (const [suffix, direction] of [[' leading', -1], [' trailing', 1]] as const) {
                const name = truck + suffix;
                expected.add(name);
                const pivot = joints.find(j => j.name === name);
                assert.ok(pivot);
                const [, y, z] = pivot.origin;
                assert.ok(Math.abs(z - axle.z - direction * offset * scale) < 0.0001);
                assert.ok(Math.abs(y - axle.radius) < 0.0001);
                // A shaft pointing down the car can appear correct when parked
                // but sweeps below the road as the wheels rotate around X.
                let radius = 0;
                for (const draw of mesh.draws) {
                    if (draw.joint !== name) continue;
                    for (let i = draw.first; i < draw.first + draw.count; i++) {
                        const vertex = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
                        radius = Math.max(radius, Math.hypot(bytes.readFloatLE(vertex + 4) - y, bytes.readFloatLE(vertex + 8) - z));
                    }
                }
                assert.ok(Math.abs(radius - axle.radius) < 0.0001, name);
            }
        }
        for (const model of [mesh, shadow]) assert.deepEqual(new Set(model.draws.map(d => d.joint)), expected);
        for (const joint of joints) assert.ok(Math.abs(Math.hypot(...joint.axis) - 1) < 0.0001);
    });
}

void test('both cabs carry the red rollsign with a white 1 inside the window', async () => {
    const { vehicles: models, surfaces, decals } = await loadCatalog();
    const { mesh } = models.r68;
    const lit = mesh.draws.filter(d => surfaces[d.surface].role === 'illuminated');
    const signs = decals.filter(decal => lit.some(d => surfaces[d.surface].map === decal.name));
    assert.equal(signs.length, 2, 'end and side rollsigns');
    const face = signs.find(d => d.height > d.width);
    assert.ok(face);
    const { width, height } = face;
    const image = unpack(await read('Terrain.ng'), face.data);
    function pixel(u: number, v: number) {
        const start = 4 * (Math.floor(v * height) * width + Math.floor(u * width));
        const [r, g, b] = image.subarray(start, start + 3);
        if (Math.min(r, g, b) > 220) return 'white';
        if (r > 200 && Math.max(g, b) < 90) return 'red';
    }
    // The short flag on the upper left distinguishes a 1 from a stripe.
    assert.equal(pixel(0.4, 0.39), 'white');
    assert.equal(pixel(0.4, 0.54), 'red');
    assert.equal(pixel(0.5, 0.54), 'white');
    assert.equal(pixel(0.68, 0.54), 'red');
    const bytes = unpack(await read('Village.ng'), mesh.data);
    const ends = new Set<number>();
    for (const draw of lit) {
        if (surfaces[draw.surface].map !== face.name) continue;
        for (let i = draw.first; i < draw.first + draw.count; i++) {
            const vertex = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
            const x = bytes.readFloatLE(vertex), y = bytes.readFloatLE(vertex + 4), z = bytes.readFloatLE(vertex + 8);
            assert.ok(x * Math.sign(z) > 0 && y > 1.5 && Math.abs(z) > 8.4);
            ends.add(Math.sign(z));
        }
    }
    assert.deepEqual(ends, new Set([-1, 1]));
});

// Measure the actual centre strip of glass from the exported triangles.
// Both ends should lean back toward the hinge, even after welding.
function windshield(bytes: Buffer, mesh: Mesh, glass: Mesh['draws'], end: string) {
    const centre: { y: number; depth: number }[] = [];
    for (const d of glass) {
        for (let i = d.first; i < d.first + d.count; i++) {
            const v = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
            if (Math.abs(bytes.readFloatLE(v)) > 0.01) continue;
            centre.push({ y: bytes.readFloatLE(v + 4), depth: bytes.readFloatLE(v + 8) * (end === 'Front' ? -1 : 1) });
        }
    }
    centre.sort((a, b) => a.y - b.y);
    const sill = centre[0], brow = centre.at(-1);
    assert.ok(sill && brow && brow.depth > 0);
    const height = brow.y - sill.y;
    return { height, rake: Math.atan2(sill.depth - brow.depth, height) * 180 / Math.PI };
}

void test('both 15G cabs carry the line 5 display behind the raked windshield', async () => {
    const { vehicles: models, surfaces, decals } = await loadCatalog();
    const { mesh, shadow, joints } = models.gvb15g;
    const ends = ['Front', 'Rear'];
    const pieces = ['inner bellows', 'link', 'outer bellows', 'cab'];
    const expected = new Set(['Body', ...ends.flatMap(end => pieces.map(piece => end + ' ' + piece))]);
    assert.deepEqual(new Set(joints.map(j => j.name)), expected);
    for (const model of [mesh, shadow]) assert.deepEqual(new Set(model.draws.map(d => d.joint)), expected);
    const bytes = unpack(await read('Village.ng'), mesh.data);
    for (const end of ends) {
        const draws = mesh.draws.filter(d => d.joint === end + ' cab');
        const glass = draws.filter(d => surfaces[d.surface].role === 'glass');
        const { height, rake } = windshield(bytes, mesh, glass, end);
        assert.ok(height > 1.45);
        assert.ok(rake > 18 && rake < 22, end + ' windshield angle ' + rake);
        const lit = draws.filter(d => surfaces[d.surface].role === 'illuminated');
        const sign = decals.find(d => d.height === 382 && lit.some(part => surfaces[part.surface].map === d.name));
        assert.ok(sign);
        // Amsterdam identifies line 5 with green above yellow next to the digit.
        const image = unpack(await read('Terrain.ng'), sign.data);
        const at = (y: number) => 4 * (y * sign.width + 399);
        assert.ok(image[at(66) + 1] > 2 * image[at(66)]);
        assert.ok(image[at(138)] > 2 * image[at(138) + 2] && image[at(138) + 1] > 120);
    }
});

void test('each Muni generation keeps its windshield slope, signs and independent trucks at both ends', async () => {
    const { vehicles: models, surfaces, decals } = await loadCatalog();
    const village = await read('Village.ng');
    const parts = new Set(['Body', 'Front cab', 'Rear cab', 'Front truck', 'Rear truck']);
    const artwork = await read('Terrain.ng');
    for (const [id, angle, route] of [['boeing', 4.4, 'J'], ['breda', 3.5, 'N'], ['siemens', 14.1, 'T']] as const) {
        const { mesh, shadow, joints } = models[id];
        assert.deepEqual(new Set(joints.map(j => j.name)), parts);
        for (const model of [mesh, shadow]) assert.deepEqual(new Set(model.draws.map(d => d.joint)), parts);
        const bytes = unpack(village, mesh.data);
        for (const end of ['Front', 'Rear']) {
            const cab = mesh.draws.filter(d => d.joint === end + ' cab');
            const glass = cab.filter(d => surfaces[d.surface].role === 'glass');
            const { height, rake } = windshield(bytes, mesh, glass, end);
            assert.ok(height > 0.84 && Math.abs(rake - angle) < 0.7, id + ' ' + end + ' windshield ' + rake);
            const lit = cab.filter(d => surfaces[d.surface].role === 'illuminated');
            const direction = end === 'Front' ? -1 : 1;
            const onFace = lit.find(draw => {
                for (let i = draw.first; i < draw.first + draw.count; i++) {
                    const v = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
                    if (Math.abs(bytes.readFloatLE(v)) < 0.01 && bytes.readFloatLE(v + 4) > 2.1 &&
                        bytes.readFloatLE(v + 8) * direction > 8) return true;
                }
                return false;
            });
            const sign = onFace && decals.find(d => d.name === surfaces[onFace.surface].map);
            assert.ok(sign, id + ' ' + end + ' destination sign');
            // Sample the vertical strokes across the middle of the route letter.
            // J is lit on the right, T down the centre, N also on the left.
            const image = unpack(artwork, sign.data);
            const stroke = (centre: number) => {
                let ink = 0;
                for (let x = centre - 6; x < centre + 6; x++) {
                    for (let y = 65; y < 118; y++) if (image[4 * (y * sign.width + x)] > 96) ink++;
                }
                return ink > 12 * 53 / 2;
            };
            assert.deepEqual([64, 105, 123].map(stroke), [route === 'N', route !== 'J', route === 'J'], id + ' ' + end);
        }
    }
});

void test('the outside folds still overlap each Muni cab at maximum bend', async () => {
    const { vehicles: models } = await loadCatalog();
    const village = await read('Village.ng');
    for (const c of Object.values(muni)) {
        const { mesh } = models[c.id];
        const bytes = unpack(village, mesh.data);
        const halfTurn = vehicles[c.id].hinges.limit / 2;
        for (const side of [-1, 1]) {
            for (const end of [-1, 1]) {
                let reach = 0;
                for (const d of mesh.draws) {
                    if (d.joint !== 'Body') continue;
                    for (let i = d.first; i < d.first + d.count; i++) {
                        const v = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
                        const x = side * bytes.readFloatLE(v), y = bytes.readFloatLE(v + 4);
                        // Exclude the undercarriage and roof. Project the outside
                        // pleats along the axis of the coach they connect to.
                        if (x < 0.7 || y < 1 || y > 2.45) continue;
                        const z = end * bytes.readFloatLE(v + 8);
                        reach = Math.max(reach, z * Math.cos(halfTurn) - x * Math.sin(halfTurn));
                    }
                }
                assert.ok(reach > c.gap * scale, c.name + ' bellows separate at full lock');
            }
        }
    }
});

void test('both R68 cabs bow toward the centre and turn smoothly into the roof', async () => {
    const { mesh } = (await loadCatalog()).vehicles.r68;
    const bytes = unpack(await read('Village.ng'), mesh.data);
    for (const end of [-1, 1]) {
        const roof: { x: number; y: number; z: number }[] = [];
        let seat = false, desk = false;
        let waist = 0, doorway = false;
        for (let i = 0; i < mesh.vertexCount * 28; i += 28) {
            const y = bytes.readFloatLE(i + 4) / rail.scale;
            const z = end * bytes.readFloatLE(i + 8) / rail.scale;
            const x = end * bytes.readFloatLE(i) / rail.scale;
            // Each operator sits to the right facing out of their end.
            if (x > -1.3 && x < -0.5 && y > 1.64 && y < 2.35) {
                if (z > 9.72 && z < 10.24) seat = true;
                if (z > 10.32 && z < 10.82) desk = true;
            }
            if (z > 10.6 && Math.abs(y - rail.waist) < 0.01) waist = Math.max(waist, Math.abs(x));
            if (Math.abs(x) < 0.2 && y > 1.2 && y < 1.8 && Math.abs(z - (rail.endWall - rail.recess)) < 0.01) {
                doorway = true;
            }
            if (y >= rail.eave - 0.001 && z >= 10.6) roof.push({ x, y, z });
        }
        assert.ok(seat && desk, 'operator controls at end ' + end);
        assert.ok(doorway, 'the end door sits behind the platform at both ends');
        const eaves = Math.max(...roof.map(p => Math.abs(p.x)));
        assert.ok(waist - eaves > 0.09 && waist - eaves < 0.15, 'the upper body tapers inward');
        const centre = roof.filter(p => Math.abs(p.x) < 0.01);
        const edge = roof.filter(p => Math.abs(p.x) > 1.26);
        const nose = Math.max(...centre.map(p => p.z));
        const setback = nose - Math.max(...edge.map(p => p.z));
        assert.ok(setback > 0.12 && setback < 0.2, 'the outer window posts sweep back');
        // Halfway up a rolled brow the curve still projects ahead of
        // the straight bevel that would join the same two endpoints.
        assert.ok(centre.some(p => p.y > rail.eave + 0.17 && p.z > nose - 0.08));
        assert.ok(centre.some(p => p.y > rail.height - 0.002 && p.z < nose - 0.3));
    }
});
