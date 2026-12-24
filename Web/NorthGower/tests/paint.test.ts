import assert from 'node:assert/strict';
import { test } from 'node:test';
import { laneSurface } from '../src/world/laneSurface.ts';
import { distance, junctions, offset, segments, type Point } from '../src/world/roads.ts';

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
