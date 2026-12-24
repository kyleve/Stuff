import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { facadeAtlas } from '../src/world/facadeAtlas.ts';
import { laneSurface } from '../src/world/laneSurface.ts';
import { distance, junctions, offset, segments, type Point } from '../src/world/roads.ts';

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

void test('each marked street stays in the lane lookup between junctions, including across survey seams', () => {
    const span = 3800;
    const { laneIndex, laneGeometry } = laneSurface(span);
    const { width, data } = laneIndex.image;
    assert.ok(data instanceof Uint16Array);
    const cell = (x: number) => Math.floor((x / span + 0.5) * width);
    const at = (p: Point) => data[cell(p.z) * width + cell(p.x)];
    const crossings = junctions.filter(node => node.approaches.filter(a => a.road.width >= 8).length >= 3);
    for (const node of crossings) assert.equal(at(node), 0);
    for (const { a, heading, length, road } of segments) {
        if (road.width < 8) continue;
        for (let d = 0.5; d < length; d++) {
            const p = offset(a, heading, 0, d);
            if (crossings.some(node => distance(p, node) < 13)) continue;
            const id = at(p);
            assert.ok(id > 0 && id < laneGeometry.image.height, `Missing paint on ${road.name} at ${p.x}, ${p.z}`);
            assert.equal(segments[id - 1].road.name, road.name);
        }
    }
});
