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
        surfaces: GeometryWriter['surfaces'];
        vehicles: Record<Vehicle, { mesh: Mesh; shadow: Mesh; joints: { name: string; origin: number[]; axis: number[] }[] }>;
    };
}

void test('the bundled streets and lane starts agree with the playable survey', async () => {
    const catalog = await loadCatalog();
    assert.equal(catalog.version, 5);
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
    const { vehicles: models, surfaces } = await loadCatalog();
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
    const lit = mesh.draws.map(d => surfaces[d.surface]).filter(s => s.role === 'illuminated' && s.map);
    assert.equal(new Set(lit.map(s => s.map)).size, 2, 'end and side rollsigns');
});

void test('both R68 cabs bow toward the centre and turn smoothly into the roof', async () => {
    const { mesh } = (await loadCatalog()).vehicles.r68;
    const bytes = unpack(await read('Village.ng'), mesh.data);
    for (const end of [-1, 1]) {
        const roof: { x: number; y: number; z: number }[] = [];
        for (let i = 0; i < mesh.vertexCount * 28; i += 28) {
            const y = bytes.readFloatLE(i + 4) / rail.scale;
            const z = end * bytes.readFloatLE(i + 8) / rail.scale;
            if (y < rail.eave - 0.001 || z < 10.6) continue;
            roof.push({ x: bytes.readFloatLE(i) / rail.scale, y, z });
        }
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
