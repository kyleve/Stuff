import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Vector3 } from 'three';
import { parked, wheelPlane } from '../src/drive/car.ts';
import { driveClock } from '../src/drive/clock.ts';
import { drivingView } from '../src/drive/view.ts';
import { inside, nearbyBuildings } from '../src/world/buildings.ts';
import signs from '../src/world/data/highwaySigns.json' with { type: 'json' };
import { onStreet } from '../src/world/margins.ts';
import { locationName } from '../src/world/locations.ts';
import { blocked } from '../src/world/neighbourhood.ts';
import { parkHuts } from '../src/world/parkGrounds.ts';
import { playShed } from '../src/world/schoolSite.ts';
import { medianPost } from '../src/world/refuges.ts';
import { distance, junctions, nearPavement, offset } from '../src/world/roads.ts';
import { home } from '../src/world/starts.ts';
import { approaches, crossing, masts, signalPhase, signalStart, signsAt } from '../src/world/traffic.ts';
import { drivingHeight, onWalkway } from '../src/world/walkways.ts';

void test('the entrance sign and warning posts stand outside the pavement and block the car', () => {
    const entrance = signs.find(s => s.face === 'village')!;
    assert.ok(entrance.x < -1200 && !entrance.reverse);
    for (const sign of signs) {
        assert.ok(!onStreet(sign, 0.5) && !onWalkway(sign));
        assert.ok(blocked(sign));
    }
});

void test('Roger Stevens and Fourth Line each go through amber and clear the crossing before releasing traffic', () => {
    for (const start of [0, 42, 84]) {
        for (const [time, fourth, roger, remaining] of [
            [0, 'green', 'red', 16], [16, 'amber', 'red', 3], [19, 'red', 'red', 2],
            [21, 'red', 'green', 16], [37, 'red', 'amber', 3], [40, 'red', 'red', 2],
        ] as const) {
            assert.deepEqual(signalPhase(start + time), { fourth, roger, remaining });
            assert.deepEqual(signalPhase(start + time + remaining - 0.25), { fourth, roger, remaining: 0.25 });
        }
    }
});

void test('waiting at the lights counts the parked interval, excludes the pause and never advances the car on wake', () => {
    const clock = driveClock(500);
    clock.frame(500);
    clock.frame(1400);
    clock.rest();
    // Fourteen seconds pass with no frames before the driver opens the map.
    clock.pause(15_400);
    clock.resume(40_400);
    const wake = clock.frame(40_400);
    assert.equal(wake.dt, 0);
    assert.equal(wake.seconds, 14.9);
    assert.equal(signalPhase(wake.seconds).fourth, 'green');
    clock.rest();
    const amber = clock.frame(41_500);
    assert.equal(amber.dt, 0);
    assert.equal(signalPhase(amber.seconds).fourth, 'amber');
    assert.equal(clock.frame(41_520).dt, 0.02);
});

void test('the light destination faces the crossing and every approach sees two or more heads beyond it', () => {
    const { pose } = signalStart;
    assert.ok(!blocked(pose) && nearPavement(pose));
    assert.equal(locationName(pose), 'Fourth Line Road');
    assert.ok(distance(offset(pose, pose.heading, 0, distance(pose, crossing)), crossing) < 3);
    assert.deepEqual(signsAt(crossing), []);
    assert.equal(approaches.filter(a => a.fourth).length, 2);
    assert.equal(approaches.filter(a => !a.fourth).length, 2);
    for (const { outward, width, stop, heads } of approaches) {
        const line = offset(crossing, outward, -width / 4, stop);
        assert.ok(nearPavement(line) && !blocked(line));
        assert.ok(heads.length >= 2);
        const intoIntersection = offset(crossing, outward, 0, -1);
        for (const lamp of heads) {
            assert.ok(distance(lamp, intoIntersection) < distance(lamp, crossing));
            assert.ok(distance(lamp.mast, intoIntersection) < distance(lamp.mast, crossing));
        }
    }
});

void test('all five signal poles have foundations clear of the walks and driving lanes', () => {
    const supports = new Set(approaches.flatMap(a => a.heads.map(h => h.mast)));
    assert.deepEqual(supports, new Set(masts));
    assert.equal(supports.size, 5);
    for (const p of supports) {
        assert.ok(blocked(p) && !onWalkway(p));
        if (p === medianPost) assert.ok(drivingHeight(() => 0)(p) > 0.08);
        else assert.ok(!nearPavement(p));
    }
});

void test('the parked profile fits after a resize and the camera follows the car on departure', () => {
    const level = () => 90;
    const car = parked(home, 'opel');
    const plane = wheelPlane(car, level);
    const view = drivingView(level);
    view.reset(car);
    for (const aspect of [390 / 844, 844 / 390, 390 / 844, 1440 / 860]) {
        view.resize(aspect);
        assert.equal(view.update(car, 0, false, plane), false);
        view.camera.updateMatrixWorld();
        for (const end of [-1.98, 2.19]) {
            for (const side of [-0.76, 0.76]) {
                const p = offset(car, car.heading, side, end);
                const screen = new Vector3(p.x, plane.y + 0.46, p.z).project(view.camera);
                assert.ok(Math.abs(screen.x) < 0.975);
            }
        }
    }
    car.speed = 8;
    for (let i = 0; i < 60; i++) view.update(car, 1 / 60, false, plane);
    const chase = offset(home, car.heading, 0, -6.3);
    assert.ok(distance(view.camera.position, chase) < 0.1);
});

void test('returning home keeps the overhead camera clear of the side profile', () => {
    const level = () => 90;
    const car = parked(home, 'opel');
    const plane = wheelPlane(car, level);
    const view = drivingView(level);
    view.resize(1440 / 860);
    view.cycle();
    assert.equal(view.cycle(), 'Overhead');
    view.update(car, 0, false, plane);
    const overhead = view.camera.position.clone();
    view.reset(car);
    view.update(car, 0, false, plane);
    assert.deepEqual(view.camera.position, overhead);
});

void test('orbiting on Roger Stevens keeps the lens in front of the opposite wall', () => {
    const fromEast = approaches.find(a => !a.fourth && Math.sin(a.outward) > 0)!;
    const car = parked({ ...offset(crossing, fromEast.outward, -2.2, 18.5), heading: fromEast.outward + Math.PI }, 'opel');
    const level = () => 90;
    const view = drivingView(level);
    view.resize(1440 / 860);
    view.drag(true);
    view.rotate(-351, 34);
    view.drag(false);
    view.zoomBy(280);
    view.update(car, 1, false, wheelPlane(car, level));
    const eye = view.camera.position;
    assert.ok(distance(eye, car) > 4);
    assert.ok(!nearbyBuildings(eye).some(h => inside(eye, h, 0.5)));
});

void test('the chase view stops in front of the park and school sheds even when the eye would clear the far side', () => {
    const level = () => 90;
    for (const hut of [...parkHuts, playShed]) {
        const heading = -hut.yaw;
        const start = 4.2;
        const car = parked({ ...offset(hut, heading, 0, start), heading }, 'opel');
        for (const z of [-1.2, 0, 1.2]) assert.ok(!blocked(offset(car, heading, 0, z)));
        const view = drivingView(level);
        view.resize(16 / 9);
        for (const mode of ['Hood', 'Overhead', 'Chase']) assert.equal(view.cycle(), mode);
        view.update(car, 0, false, wheelPlane(car, level));
        const eye = view.camera.position;
        assert.ok(!inside(eye, hut, 0.5));
        assert.ok(distance(eye, car) < start - hut.depth / 2);
    }
});

void test('the parked camera keeps requesting frames until it fully clears a garage on a narrow screen', () => {
    const car = parked({ x: -249.55, z: -86.84, heading: -0.19 }, 'opel');
    const level = () => 90;
    const plane = wheelPlane(car, level);
    const view = drivingView(level);
    view.resize(390 / 844);
    view.update(car, 0, false, plane);
    const radius = distance(view.camera.position, car);
    view.update(car, 1 / 60, true, plane);
    assert.ok(distance(view.camera.position, car) < 2);
    let pending = true;
    let frames = 0;
    while (pending && frames < 120) {
        pending = view.update(car, 1 / 60, false, plane);
        frames++;
    }
    assert.ok(frames > 48 && !pending);
    assert.ok(Math.abs(distance(view.camera.position, car) - radius) < 0.01);
});

void test('the west end of Michelangelo yields and all three legs of Andrew at James Craig stop', () => {
    const west = junctions.find(j => j.x === -196.8 && j.z === -61.2)!;
    const [sign] = signsAt(west);
    assert.equal(sign.kind, 'yield');
    assert.equal(west.approaches.find(a => a.outward === sign.outward)?.road.name, 'Michelangelo Court');
    const andrew = junctions.find(j => j.x === -343.4 && j.z === 519.4)!;
    assert.deepEqual(signsAt(andrew).map(s => s.kind), ['allWay', 'allWay', 'allWay']);
});
