import assert from 'node:assert/strict';
import { test } from 'node:test';
import { advance, parked, type Car, type Controls } from '../src/drive/car.ts';
import { doorAction, doorMotion, toggleDoors } from '../src/drive/doors.ts';
import { changeVehicle, startAt } from '../src/drive/placement.ts';
import { home } from '../src/world/starts.ts';

const road = { elevation: () => 0, blocked: () => false };
const idle: Controls = { throttle: false, brake: false, left: false, right: false, handbrake: false };

function run(car: Car, frames: number, held: Partial<Controls> = {}) {
    for (let i = 0; i < frames; i++) advance(car, { ...idle, ...held }, 1 / 60, road);
}

void test('only stopped vehicles with powered doors accept door commands, even at a displayed zero', () => {
    for (const id of ['opel', 'powell'] as const) {
        const car = parked(home, id);
        assert.equal(doorAction(car), undefined);
        toggleDoors(car);
        assert.equal(car.doors, 'closed');
    }
    for (const speed of [-1, -0.02, 0.02, 1]) {
        const train = parked(home, 'r68');
        train.speed = speed;
        assert.equal(doorAction(train), 'locked');
        toggleDoors(train);
        run(train, 90, { handbrake: true });
        assert.equal(doorAction(train), 'open');
        assert.equal(train.doors, 'closed');
    }
});

void test('the interlock holds both directions through the final part of closing', () => {
    for (const id of ['boeing', 'breda', 'siemens', 'gvb15g', 'r68'] as const) {
        const car = parked(home, id);
        toggleDoors(car);
        run(car, 95, { throttle: true, left: true });
        assert.equal(car.doors, 'open');
        run(car, 45, { brake: true, right: true });
        toggleDoors(car);
        run(car, 86, { throttle: true });
        assert.notEqual(car.doors, 'closed');
        assert.equal(car.travel, 0);
        assert.equal(car.trip, 0);
        assert.equal(car.heading, home.heading);
        run(car, 6, { throttle: true });
        assert.equal(car.doors, 'closed');
        assert.ok(car.speed > 0);
    }
});

void test('the leaf clears its seal before sliding and can reverse without jumping', () => {
    const car = parked(home, 'gvb15g');
    toggleDoors(car);
    assert.equal(doorAction(car), 'close');
    run(car, 10);
    const lift = doorMotion(car.doors);
    assert.ok(lift.clearance > 0 && lift.clearance < 1);
    assert.equal(lift.slide, 0);
    run(car, 38);
    const partway = doorMotion(car.doors);
    assert.equal(partway.clearance, 1);
    assert.ok(partway.slide > 0 && partway.slide < 1);
    toggleDoors(car);
    assert.deepEqual(doorMotion(car.doors), partway);
    assert.equal(doorAction(car), 'open');
    run(car, 12);
    assert.ok(doorMotion(car.doors).slide < partway.slide);
    toggleDoors(car);
    run(car, 55);
    assert.equal(car.doors, 'open');
    assert.equal(changeVehicle(car, car.vehicle, 'free').doors, 'open');
    assert.equal(changeVehicle(car, 'boeing', 'free').doors, 'closed');
    assert.equal(startAt(car, car.vehicle, 'free').doors, 'closed');
});
