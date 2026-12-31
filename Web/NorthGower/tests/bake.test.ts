import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { inflateRawSync } from 'node:zlib';
import type { Archive, GeometryWriter } from '../src/bake/geometry.ts';
import { segments } from '../src/world/roads.ts';
import type { bake } from '../src/bake/native.ts';
import { survey } from '../src/bake/survey.ts';
import { vehicles, type Vehicle } from '../src/car/vehicles.ts';
import { rail } from '../src/r68/dimensions.ts';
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
    assert.equal(catalog.version, 6);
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

void test('the flares on all vehicles sit on the faces of the baked lenses', async () => {
    const { vehicles: models, surfaces } = await loadCatalog();
    const file = await read('Village.ng');
    for (const id of Object.keys(vehicles) as Vehicle[]) {
        const { mesh } = models[id];
        const bytes = unpack(file, mesh.data);
        for (const end of ['head', 'tail'] as const) {
            const { x, y, z } = vehicles[id][end];
            const role = end === 'head' ? 'beam' : id === 'opel' ? 'red' : 'tail';
            for (const side of [-1, 1]) {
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

void test('the R68 keeps all four axles on the road through a full revolution', async () => {
    const { vehicles: models } = await loadCatalog();
    const { mesh, joints, shadow } = models.r68;
    const bytes = unpack(await read('Village.ng'), mesh.data);
    const expected = new Set(['Body']);
    for (const [truck, axle] of [['Front truck', vehicles.r68.front], ['Rear truck', vehicles.r68.rear]] as const) {
        expected.add(truck);
        assert.equal(joints.find(j => j.name === truck)?.origin[2], axle.z);
        for (const [suffix, direction] of [[' leading', -1], [' trailing', 1]] as const) {
            const name = truck + suffix;
            expected.add(name);
            const pivot = joints.find(j => j.name === name);
            assert.ok(pivot);
            const [, y, z] = pivot.origin;
            assert.ok(Math.abs(z - axle.z - direction * rail.axle * rail.scale) < 0.0001);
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
        const centre: { y: number; depth: number }[] = [];
        for (const d of glass) {
            for (let i = d.first; i < d.first + d.count; i++) {
                const v = bytes.readUInt32LE(mesh.vertexCount * 28 + i * 4) * 28;
                if (Math.abs(bytes.readFloatLE(v)) > 0.01) continue;
                centre.push({ y: bytes.readFloatLE(v + 4), depth: Math.abs(bytes.readFloatLE(v + 8)) });
            }
        }
        centre.sort((a, b) => a.y - b.y);
        const sill = centre[0], brow = centre.at(-1);
        assert.ok(sill && brow && brow.y - sill.y > 1.45);
        const rake = Math.atan2(sill.depth - brow.depth, brow.y - sill.y) * 180 / Math.PI;
        assert.ok(rake > 18 && rake < 22, end + ' windshield angle ' + rake);
        const lit = draws.filter(d => surfaces[d.surface].role === 'illuminated');
        const sign = decals.find(d => d.height === 382 && lit.some(part => surfaces[part.surface].map === d.name));
        assert.ok(sign);
        // Amsterdam identifies line 5 with green above yellow next to the digit.
        const image = unpack(await read('Terrain.ng'), sign.data);
        const at = (y: number) => 4 * (y * sign.width + 446);
        assert.ok(image[at(66) + 1] > 2 * image[at(66)]);
        assert.ok(image[at(138)] > 2 * image[at(138) + 2] && image[at(138) + 1] > 120);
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
