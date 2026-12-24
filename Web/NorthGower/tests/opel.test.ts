import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Box3, Group, Mesh, Vector3, type BufferGeometry } from 'three';
import { deck } from '../src/car/body.ts';
import { axles, front, rear } from '../src/car/dimensions.ts';
import { headlights, lampEdges } from '../src/car/headlights.ts';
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
    assert.ok(paintLine(0) > 0.4 && paintLine(0) < 0.44);
});

void test('staggered wheels sit on the same road and roll once per tyre circumference', () => {
    const chassis = new Group();
    const m = finishes();
    const move = mountWheels(chassis, m);
    move(0, 0);
    assert.equal(chassis.children.length, 4);
    for (const wheel of chassis.children) {
        const tyre = wheel.children.find(part => part instanceof Mesh && part.material === m.tread);
        assert.ok(tyre);
        wheel.updateWorldMatrix(true, false);
        const bounds = new Box3().setFromObject(tyre, true);
        assert.ok(Math.abs(bounds.min.y) < 0.006);
        const axle = wheel.position.z < 0 ? front : rear;
        assert.equal(Math.abs(wheel.position.x), axle.track / 2);
        assert.ok(Math.abs(bounds.max.x - bounds.min.x - axle.halfWidth * 2) < 0.002);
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

void test('the headlamps roll together through the fenders and light only when seated', () => {
    const nose = new Group();
    const m = finishes();
    const roll = headlights(nose, m);
    const left = nose.getObjectByName('Left headlight');
    const right = nose.getObjectByName('Right headlight');
    assert.ok(left && right);
    const vertex = new Vector3();

    for (let i = 0; i <= 24; i++) {
        roll(i / 24);
        nose.updateMatrixWorld(true);
        assert.equal(m.beam.emissiveIntensity > 0, i === 24);
        assert.equal(left.rotation.z, right.rotation.z);
        assert.ok(Math.abs(left.rotation.z + Math.PI * (1 - i / 24)) < 1e-7);

        // Check the actual bucket mesh, including the brow and bezel.
        // Sweeping too wide cuts through the blue steel halfway through.
        let highest = -Infinity;
        left.traverse(part => {
            if (!(part instanceof Mesh)) return;
            const position = (part.geometry as BufferGeometry).getAttribute('position');
            for (let j = 0; j < position.count; j++) {
                vertex.fromBufferAttribute(position, j).applyMatrix4(part.matrixWorld);
                const { x, y, z } = vertex;
                const above = y - deck(x, z)[1];
                highest = Math.max(highest, above);
                if (above < 0) continue;
                const [a, b] = lampEdges(z);
                assert.ok(Math.abs(x) >= a - 0.001 && Math.abs(x) <= b + 0.001, 'bucket strikes the fender');
            }
        });
        if (i === 0) assert.ok(highest < 0.02, 'closed cover sits proud of the fender');
        if (i === 24) assert.ok(highest > 0.1 && highest < 0.13, 'open lamp should show a low brow');
    }
    roll(0);
    assert.equal(m.beam.emissiveIntensity, 0);
});
