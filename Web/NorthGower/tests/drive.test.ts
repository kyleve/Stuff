import assert from 'node:assert/strict';
import { test } from 'node:test';
import { advance, parked, transmission, type Controls } from '../src/drive/car.ts';
import { barriers, blocked } from '../src/world/neighbourhood.ts';
import { distance, home, junctions, mix, nearestRoad, offset, segments } from '../src/world/roads.ts';

const idle: Controls = { throttle: false, brake: false, left: false, right: false, handbrake: false };

void test('the start faces the northern bend of Michelangelo Court in the right lane', () => {
    const centre = nearestRoad(home);
    assert.equal(centre.road.name, 'Michelangelo Court');
    assert.ok(home.x > centre.x && home.heading > 0 && home.heading < Math.PI / 6);
    assert.ok(Math.abs(centre.distance - centre.road.width / 4) < 0.01);
    assert.ok(junctions.some(j => j.approaches.some(a => a.road.name === 'Russvern Drive') &&
        j.approaches.some(a => a.road.name === 'Prince of Wales Drive')));
});

void test('both lanes remain clear of roadside scenery up to the edge barriers', () => {
    for (const part of segments) {
        for (let d = 0; d < part.length; d += 1.5) {
            const centre = mix(part.a, part.b, d / part.length);
            if (barriers.some(p => distance(p, centre) < 3)) continue;
            for (const side of [-1, 1]) {
                const point = offset(centre, part.heading, side * part.road.width / 4);
                assert.ok(!blocked(point), part.road.name + ' near ' + JSON.stringify(point));
            }
        }
    }
});

void test('braking stops before reversing, while the handbrake holds', () => {
    const car = parked(home);
    const tick = (input: Partial<Controls>) => advance(car, { ...idle, ...input }, 0.1, blocked);
    for (let i = 0; i < 15; i++) tick({ throttle: true });
    assert.ok(car.z < home.z && car.speed > 5);
    assert.equal(transmission(car.speed).gear, 1);
    for (let i = 0; i < 8; i++) tick({ brake: true });
    assert.equal(car.speed, 0);
    const stopped = car.z;
    for (let i = 0; i < 10; i++) tick({ brake: true });
    assert.ok(car.z > stopped && car.speed < 0);
    assert.equal(transmission(car.speed).gear, -1);
    for (let i = 0; i < 10; i++) tick({ handbrake: true, throttle: true });
    assert.equal(car.speed, 0);
    assert.ok(car.trip > car.travel);
});

void test('steering turns the other way in reverse and does not pivot a parked car', () => {
    for (const direction of [0, 1, -1]) {
        const car = parked(home);
        car.speed = direction * 5;
        advance(car, { ...idle, right: true }, 0.1, blocked);
        assert.equal(Math.sign(car.heading - home.heading), direction);
    }
});

void test('a long frame cannot move the nose through a barrier or replay suspended time', () => {
    const car = parked({ x: 0, z: 0, heading: 0 });
    car.speed = 44;
    advance(car, idle, 40, p => Math.abs(p.z + 5) < 0.5);
    assert.ok(car.z > -3.76 && car.z < -2.5);
    assert.equal(car.speed, 0);
    assert.ok(car.impact > 0);
    const released = parked(home);
    released.speed = 40;
    advance(released, idle, 15, blocked);
    assert.ok(released.travel <= 6);
});
