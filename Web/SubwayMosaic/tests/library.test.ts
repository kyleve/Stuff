import assert from 'node:assert/strict';
import { test } from 'node:test';
import { examplesFor, familyKeys } from '../src/signs/agencies.ts';

void test('library examples are distinct within each family and credited or explicitly imagined', () => {
    const imagined = [];
    for (const family of familyKeys) {
        const names = new Set<string>();
        const designs = new Set<string>();
        for (const { name, source, design } of examplesFor(family)) {
            assert.ok(!names.has(name), family + ' repeats ' + name);
            names.add(name);
            const content = JSON.stringify(design);
            assert.ok(!designs.has(content), name + ' duplicates another design');
            designs.add(content);
            if (source) assert.equal(new URL(source).protocol, 'https:', name);
            else imagined.push(name);
        }
    }
    assert.deepEqual(imagined, ['Coney Island (concept)', 'Museum transfer']);
});
