import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Box3, Group } from 'three';
import { axles, front, rear, track } from '../src/car/dimensions.ts';
import { paintLine } from '../src/car/paint.ts';
import { finishes } from '../src/car/parts.ts';
import { mountWheels } from '../src/car/wheels.ts';

void test('the two-tone stripe clears each full opening and meets the rocker between wheels', () => {
    for (const axle of axles) {
        const { base, radius, rise } = axle.arch;
        for (let step = -100; step <= 100; step++) {
            const t = step / 100;
            const gap = paintLine(axle.z + radius * t) - base - rise * Math.sqrt(1 - t * t);
            assert.ok(gap > 0.048, 'paint band disappears at the wheel opening');
        }
    }
    assert.ok(paintLine(0) > 0.37 && paintLine(0) < 0.42);
});

void test('staggered wheels sit on the same road and roll once per tyre circumference', () => {
    const chassis = new Group();
    const move = mountWheels(chassis, finishes());
    move(0, 0);
    assert.equal(chassis.children.length, 4);
    for (const wheel of chassis.children) {
        const bounds = new Box3().setFromObject(wheel, true);
        assert.ok(Math.abs(bounds.min.y) < 0.006);
        assert.ok(Math.abs(wheel.position.x) === track / 2);
    }
    const distance = 2 * Math.PI * front.radius;
    move(0.28, distance);
    for (const wheel of chassis.children) {
        const side = Math.sign(wheel.position.x);
        const axle = wheel.position.z < 0 ? front : rear;
        const yaw = side * Math.PI / 2 - wheel.rotation.y;
        assert.ok(Math.abs(yaw - (axle === front ? 0.28 : 0)) < 1e-6);
        assert.ok(Math.abs(distance + side * wheel.rotation.z * axle.radius) < 1e-6);
    }
    assert.ok(front.radius < rear.radius);
});
