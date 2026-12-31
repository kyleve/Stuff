import assert from 'node:assert/strict';
import { test } from 'node:test';
import { vehicles } from '../src/car/vehicles.ts';
import { bend, unfolded } from '../src/drive/articulation.ts';
import { distance, offset, type Pose } from '../src/world/roads.ts';

const { hinges, wheelbase } = vehicles.gvb15g;
const pivot = (segment: Pose, forward: number) => offset(segment, segment.heading, 0, forward);

void test('all four pins stay joined and within their stops through a tight S bend', () => {
    let rig = unfolded;
    for (let i = 0; i < 240; i++) {
        rig = bend(rig, hinges, wheelbase, 0.1, i < 90 ? 0.02 : -0.02).rig;
        for (const [sign, end] of [[1, rig.front], [-1, rig.rear]] as const) {
            const a = sign * hinges.link.inner;
            const b = sign * hinges.link.outer;
            for (const part of [end.inner, end.link]) {
                assert.ok(distance(pivot(part, a), { x: 0, z: -a }) < 1e-9);
            }
            for (const part of [end.outer, end.cab]) {
                assert.ok(distance(pivot(part, b), pivot(end.link, b)) < 1e-9);
            }
            assert.ok(Math.abs(end.link.heading) <= hinges.limit + 1e-9);
            assert.ok(Math.abs(end.cab.heading - end.link.heading) <= hinges.limit + 1e-9);
        }
        if (i === 169) {
            // The lead cab has turned left while the rear is still on the
            // earlier right curve. They point left relative to the centre.
            assert.ok(rig.front.cab.heading < -0.4 && rig.rear.cab.heading < -0.4);
        }
    }
});

void test('a bend moves with distance, holds at rest and rolls out at the same end when backing up', () => {
    const one = bend(unfolded, hinges, wheelbase, 3, 0.15);
    const half = bend(unfolded, hinges, wheelbase, 1.5, 0.075);
    const two = bend(half.rig, hinges, wheelbase, 1.5, 0.075);
    assert.ok(Math.abs(two.rig.front.cab.heading - 0.15) < 1e-9);
    assert.ok(Math.abs(two.rig.front.link.heading - one.rig.front.link.heading) < 1e-9);
    assert.equal(one.rig.rear.cab.heading, 0);
    assert.ok(Math.abs(one.yaw) < 1e-9);
    assert.equal(bend(one.rig, hinges, wheelbase, 0, -0.6).rig, one.rig);
    const reverse = bend(one.rig, hinges, wheelbase, -1, 0);
    assert.ok(Math.abs(reverse.rig.front.cab.heading - 0.1) < 1e-9);
    assert.equal(reverse.rig.rear.cab.heading, 0);
    assert.equal(bend(reverse.rig, hinges, wheelbase, -2, 0).rig, unfolded);
});
