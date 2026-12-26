import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Euler, Quaternion, Vector3 } from 'three';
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
    const gt = parked(home, 'opel');
    for (let i = 0; i < 10; i++) advance(gt, { ...throttle, right: true }, 0.05, level);
    assert.ok(gt.speed > 1 && gt.steer > 0);
    assert.equal(changeVehicle(gt, 'opel'), gt);
    const train = changeVehicle(gt, 'r68');
    assert.deepEqual(train, { ...parked(gt, 'r68'), trip: gt.trip });
    for (let i = 0; i < 10; i++) advance(train, throttle, 0.1, level);
    assert.ok(train.speed > 1.7 && train.speed < gt.speed);
    const car = changeVehicle(train, 'opel');
    assert.deepEqual(car, { ...parked(train, 'opel'), trip: train.trip });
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

function checkFrame(view: ReturnType<typeof drivingView>, train: ReturnType<typeof parked>) {
    const { width, height } = vehicles.r68;
    view.camera.updateMatrixWorld();
    for (const side of [-1, 1]) for (const end of [-1, 1]) for (const y of [0, height]) {
        const p = offset(train, train.heading, side * width / 2, end * rail.endWall * rail.scale);
        const corner = new Vector3(p.x, y, p.z).project(view.camera);
        assert.ok(Math.max(Math.abs(corner.x), Math.abs(corner.y)) < 1, JSON.stringify({ p, corner, aspect: view.camera.aspect }));
    }
}

void test('the parked view keeps the full train in frame near Andrew Street walls and after turning around at home', () => {
    const view = drivingView(level.elevation);
    for (const pose of [
        laneStart(nearestRoad({ x: -447.56, z: 608.91 })),
        laneStart(nearestRoad({ x: -409.22, z: 576.8147 })),
        { x: -452.16, z: 612.76, heading: 0.873825 },
        { x: -0.33081, z: 13.02241, heading: -1.128573 },
    ]) {
        const train = startAt(pose, 'r68');
        view.reset(train);
        for (const aspect of [390 / 844, 844 / 390]) {
            view.resize(aspect);
            for (const backwards of [false, true]) {
                view.update(train, 0, backwards, wheelPlane(train, level.elevation));
                checkFrame(view, train);
            }
        }
    }
});

void test('a driver can lower the camera and zoom in for a platform-height view of either cab', () => {
    const train = parked(home, 'r68');
    const plane = wheelPlane(train, level.elevation);
    const view = drivingView(level.elevation);
    view.reset(train);
    view.resize(1.5);
    view.drag(true);
    view.rotate(91, -83);
    view.drag(false);
    view.magnify(2);
    for (const backwards of [false, true]) {
        view.update(train, 0, backwards, plane);
        assert.ok(view.camera.position.y > 1.5 && view.camera.position.y < 2);
        assert.ok(distance(train, view.camera.position) < 14);
        checkFrame(view, train);
    }
});

void test('pinching to zoom keeps the nearest cab windows in portrait at every named start', () => {
    const view = drivingView(level.elevation);
    for (const { pose, name } of starts) {
        const train = startAt(pose, 'r68');
        view.reset(train);
        view.resize(390 / 844);
        view.magnify(2);
        for (const backwards of [false, true]) {
            view.update(train, 0, backwards, wheelPlane(train, level.elevation));
            view.camera.updateMatrixWorld();
            for (const side of [-1, 1]) {
                const p = offset(train, train.heading, side * rail.brow * rail.scale, (backwards ? 1 : -1) * rail.endWall * rail.scale);
                const edge = new Vector3(p.x, 2, p.z).project(view.camera);
                assert.ok(Math.abs(edge.x) < 1, name);
            }
        }
    }
});

void test('the operator stays at the same height above the desk as the body pitches and rolls', () => {
    const train = parked(home, 'r68');
    const view = drivingView(level.elevation);
    const plane = wheelPlane(train, level.elevation);
    const slope = new Quaternion().setFromEuler(new Euler(-0.021, 0, 0.027));
    view.reset(train);
    view.cycle();
    for (const backwards of [false, true]) {
        view.update(train, 0, backwards, plane, slope);
        const eye = view.camera.position.clone().sub(new Vector3(train.x, 0, train.z));
        eye.applyAxisAngle(new Vector3(0, 1, 0), train.heading).applyQuaternion(slope.clone().invert());
        assert.ok(Math.abs(eye.y - vehicles.r68.eye.y) < 0.001);
    }
});

void test('portrait, landscape and chase frame both ends of the R68, cab view faces out of each end', () => {
    const train = parked(home, 'r68');
    const view = drivingView(level.elevation);
    const plane = wheelPlane(train, level.elevation);
    view.reset(train);
    for (const camera of ['Chase', 'Cab', 'Overhead', 'Chase']) {
        for (const aspect of [390 / 844, 1280 / 720, 844 / 390]) {
            view.resize(aspect);
            view.update(train, 0, false, plane);
            if (camera === 'Cab') {
                for (const backwards of [false, true]) {
                    view.update(train, 0, backwards, plane);
                    const aim = view.camera.getWorldDirection(new Vector3());
                    assert.ok(backwards ? aim.z > 0.8 : aim.z < -0.8);
                    assert.ok(distance(train, view.camera.position) > 8);
                }
            } else {
                checkFrame(view, train);
            }
        }
        view.cycle();
    }
});
