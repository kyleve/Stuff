import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { inflateRawSync } from 'node:zlib';
import type { bake } from '../src/bake/native.ts';
import { survey } from '../src/bake/survey.ts';
import { front, rear } from '../src/car/dimensions.ts';

const resources = new URL('../../../Apple/Apps/NorthGower/Resources/', import.meta.url);
const read = (file: keyof Awaited<ReturnType<typeof bake>>) => readFile(new URL(file, resources));

void test('the bundled streets, lane starts and steering pivots agree with the playable survey', async () => {
    const file = await read('Catalog.ng');
    const json = inflateRawSync(file.subarray(4));
    assert.equal(json.byteLength, file.readUInt32LE());
    const catalog = JSON.parse(json.toString()) as {
        version: number;
        survey: ReturnType<typeof survey>;
        car: { joints: { name: string; origin: number[] }[] };
    };
    assert.equal(catalog.version, 1);
    // Chromium and Node can differ in the last digit of a trig result.
    // Compare the single-precision coordinates Metal actually receives.
    const round = (value: ReturnType<typeof survey>): unknown => JSON.parse(JSON.stringify(value,
        (_, item: unknown) => typeof item === 'number' ? Math.fround(item) : item));
    assert.deepEqual(round(catalog.survey), round(survey()), 'Rebuild the North Gower Apple assets.');
    for (const [name, axle] of [['Front', front], ['Rear', rear]] as const) {
        for (const side of ['left', 'right']) {
            const pivot = catalog.car.joints.find(p => p.name === name + ' ' + side);
            assert.ok(pivot);
            assert.equal(pivot.origin[2], axle.z);
            assert.equal(pivot.origin[0], (side === 'left' ? -1 : 1) * axle.track / 2);
        }
    }
});
