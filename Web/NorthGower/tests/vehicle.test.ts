import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Vector3 } from 'three';
import { vehicles } from '../src/car/vehicles.ts';
import { rail } from '../src/r68/dimensions.ts';
import { advance, fits, parked, wheelPlane, type Controls } from '../src/drive/car.ts';
import { changeVehicle, startAt } from '../src/drive/placement.ts';
import { drivingView } from '../src/drive/view.ts';
import { blocked } from '../src/world/neighbourhood.ts';
import { barriers, distance, mix, nearestRoad, offset, segments } from '../src/world/roads.ts';
import { starts } from '../src/world/locations.ts';
import { home, laneStart } from '../src/world/starts.ts';

const level = { elevation: () => 0, blocked };
const throttle: Controls = { throttle: true, brake: false, left: false, right: false, handbrake: false };

void test('the R68 keeps its full-size proportions and fits inside a lane', () => {
    const { length, width, height, wheelbase, front, rear } = vehicles.r68;
    assert.ok(width < 2.5 && height > 2.9);
    assert.ok(Math.abs(length / rail.scale - 22.86) < 0.0001);
    assert.ok(Math.abs(wheelbase / length - 54 / 75) < 0.0001);
    assert.ok(Math.abs(front.z + rear.z) < 0.0001);
    const grade = wheelPlane(parked({ x: 0, z: 0, heading: 0 }, 'r68'), p => p.z < -5 ? 1 : 0);
    assert.equal(grade.y, 0.5);
    assert.ok(Math.abs(grade.pitch - Math.atan(1 / wheelbase)) < 0.0001);
});

void test('switching in motion parks in place, keeps the trip and clears the controls', () => {
    const gt = parked(home);
    for (let i = 0; i < 10; i++) advance(gt, { ...throttle, right: true }, 0.05, level);
    assert.ok(gt.speed > 1 && gt.steer > 0);
    assert.equal(changeVehicle(gt, 'opel'), gt);
    const train = changeVehicle(gt, 'r68');
    assert.deepEqual(train, { ...parked(gt, 'r68'), trip: gt.trip });
    for (let i = 0; i < 10; i++) advance(train, throttle, 0.1, level);
    assert.ok(train.speed > 1.7 && train.speed < gt.speed);
    const car = changeVehicle(train, 'opel');
    assert.deepEqual(car, { ...parked(train), trip: train.trip });
});

void test('both ends and the gap between the trucks can hit an obstacle', () => {
    const train = parked(home, 'r68');
    for (const forward of [-8.8, -2.67, 0, 4.8, 8.8]) {
        const pole = offset(home, home.heading, 1.1, forward);
        const contact = (p: typeof pole) => distance(p, pole) < 0.9;
        assert.equal(fits(train, 'r68', contact), false, 'pole at ' + forward);
        assert.equal(fits(train, 'opel', contact), true);
    }
});

void test('R68 starts clear on both lanes and can leave every road closure facing town', () => {
    for (const { pose, name } of starts) {
        const train = startAt(pose, 'r68');
        assert.equal(distance(train, pose), 0, name);
    }
    for (const { a, b, length, heading, road } of segments) {
        for (let d = 0; d < length; d += 3) {
            const centre = mix(a, b, d / length);
            for (const side of [-1, 1]) {
                const pose = { ...offset(centre, heading, side * road.width / 4), heading };
                const train = startAt(pose, 'r68');
                assert.ok(fits(train, 'r68', blocked), road.name);
                assert.ok(distance(train, pose) <= 18.3, road.name);
                assert.equal(train.heading, heading);
            }
        }
    }
    for (const end of barriers) {
        const train = startAt(laneStart(nearestRoad(end)), 'r68');
        const start = distance(end, train);
        assert.ok(start > vehicles.r68.length / 2, end.approaches[0].road.name);
        for (let i = 0; i < 10; i++) advance(train, throttle, 0.1, level);
        assert.ok(distance(end, train) > start + 1);
        train.heading += Math.PI;
        train.speed = 15;
        for (let i = 0; i < 2; i++) advance(train, { ...throttle, throttle: false }, 0.1, level);
        assert.equal(train.speed, 0);
        assert.ok(train.impact > 0);
    }
});

void test('portrait, landscape and chase frame both ends of the R68, cab view faces out of each end', () => {
    const train = parked(home, 'r68');
    const { length, width, height } = vehicles.r68;
    const view = drivingView(level.elevation);
    const plane = wheelPlane(train, level.elevation);
    view.reset(train);
    for (const camera of ['Chase', 'Cab', 'Overhead', 'Chase']) {
        for (const aspect of [390 / 844, 1280 / 720, 844 / 390]) {
            view.resize(aspect);
            view.update(train, 0, false, plane);
            view.camera.updateMatrixWorld();
            if (camera === 'Cab') {
                for (const backwards of [false, true]) {
                    view.update(train, 0, backwards, plane);
                    const aim = view.camera.getWorldDirection(new Vector3());
                    assert.ok(backwards ? aim.z > 0.8 : aim.z < -0.8);
                    assert.ok(distance(train, view.camera.position) > 8);
                }
            } else {
                for (const side of [-1, 1]) for (const end of [-1, 1]) for (const y of [0, height]) {
                    const p = offset(train, train.heading, side * width / 2, end * (length / 2 - 0.32));
                    const corner = new Vector3(p.x, y, p.z).project(view.camera);
                    assert.ok(Math.max(Math.abs(corner.x), Math.abs(corner.y)) < 1, camera + ' at ' + aspect + ': ' + JSON.stringify(corner));
                }
            }
        }
        view.cycle();
    }
});
