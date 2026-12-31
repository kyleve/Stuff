import assert from 'node:assert/strict';
import { test } from 'node:test';
import { articulate, bend, unfolded } from '../src/drive/articulation.ts';
import { distance, offset, type Pose } from '../src/world/roads.ts';

const layout = { inner: 2, outer: 6, limit: 0.32 };
const pivot = (segment: Pose, forward: number) => offset(segment, segment.heading, 0, forward);

void test('links, bellows and cabs keep a common hinge pin even at full lock', () => {
    for (const angle of [-1, -0.19, 0, 0.19, 1]) {
        const { front, rear } = articulate(layout, angle);
        for (const [sign, end] of [[1, front], [-1, rear]] as const) {
            const a = sign * layout.inner;
            const b = sign * layout.outer;
            for (const part of [end.inner, end.link]) {
                assert.ok(distance(pivot(part, a), { x: 0, z: -a }) < 1e-9);
            }
            for (const part of [end.outer, end.cab]) {
                assert.ok(distance(pivot(part, b), pivot(end.link, b)) < 1e-9);
            }
            assert.ok(Math.abs(end.cab.heading) <= 2 * layout.limit);
            assert.equal(Math.sign(pivot(end.cab, 12 * sign).x), Math.sign(angle));
        }
    }
});

void test('bend depends on the curve travelled, including reverse, with no drift at rest', () => {
    const one = bend(unfolded, layout, 16, 3, 0.15);
    const half = bend(unfolded, layout, 16, 1.5, 0.075);
    const two = bend(half, layout, 16, 1.5, 0.075);
    assert.ok(Math.abs(two.angle - one.angle) < 1e-9);
    assert.deepEqual(one, bend(unfolded, layout, 16, -3, -0.15));
    assert.equal(bend(one, layout, 16, 0, -0.6), one);
    assert.equal(bend(one, layout, 16, 50, 0), unfolded);
});
