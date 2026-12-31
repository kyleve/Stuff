import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Euler, Quaternion, Vector3 } from 'three';
import { vehicles } from '../src/car/vehicles.ts';
import { axlePose, bend, inWorld, unfolded } from '../src/drive/articulation.ts';
import { rail } from '../src/r68/dimensions.ts';
import { advance, fits, parked, wheelPlane, type Controls } from '../src/drive/car.ts';
import { toggleDoors } from '../src/drive/doors.ts';
import { changeVehicle, startAt } from '../src/drive/placement.ts';
import { drivingView } from '../src/drive/view.ts';
import { blocked } from '../src/world/neighbourhood.ts';
import { barriers, distance, mix, nearestRoad, offset, segments } from '../src/world/roads.ts';
import { starts } from '../src/world/locations.ts';
import { home, laneStart } from '../src/world/starts.ts';

const level = { elevation: () => 0, blocked };
const throttle: Controls = { throttle: true, brake: false, left: false, right: false, handbrake: false };

const articulated = ['gvb15g', 'boeing', 'breda', 'siemens'] as const;
for (const id of articulated) {
    for (const sBend of [false, true]) {
        void test(id + ' rear tram axle follows the front in both directions through ' + (sBend ? 'an S bend' : 'a corner'), () => {
            const { front, rear, wheelbase } = vehicles[id];
            const clear = { ...level, blocked: () => false };
            for (const reverse of [false, true]) {
                const tram = parked({ x: 0, z: 0, heading: 0 }, id);
                const axle = (back: boolean) => inWorld(tram, back
                    ? axlePose(tram.rig.rear, rear)
                    : axlePose(tram.rig.front, front));
                const trail = [];
                let i = 0;
                for (let frame = 0; frame < 1800 && tram.trip < 44; frame++) {
                    const right = tram.trip < (sBend ? 9 : 18);
                    const left = sBend && !right && tram.trip < 18;
                    advance(tram, { ...throttle, throttle: !reverse, brake: reverse, right, left }, 1 / 120, clear);
                    const lead = axle(reverse), tail = axle(!reverse);
                    trail.push({ distance: tram.trip, lead });
                    if (tram.trip < wheelbase / 2) {
                        assert.ok(Math.abs(tram.x) < 0.001);
                        if (tram.trip > 4) assert.ok(Math.abs(lead.heading) > 0.15);
                    }
                    if (tram.trip < wheelbase) {
                        assert.ok(Math.abs(tail.x) < 0.05 && Math.abs(tail.heading) < 0.001);
                        continue;
                    }
                    const at = tram.trip - wheelbase;
                    while (trail[i + 1].distance < at) i++;
                    const a = trail[i], b = trail[i + 1];
                    const t = (at - a.distance) / (b.distance - a.distance);
                    const earlier = mix(a.lead, b.lead, t);
                    const lateral = (tail.x - earlier.x) * Math.cos(tail.heading) + (tail.z - earlier.z) * Math.sin(tail.heading);
                    assert.ok(Math.abs(lateral) < 0.03);
                    assert.ok(distance(tail, earlier) < 0.1);
                    assert.ok(Math.abs(tail.heading - (a.lead.heading + t * (b.lead.heading - a.lead.heading))) < 0.004);
                }
                assert.ok(tram.trip >= 44);
                assert.equal(tram.rig, unfolded);
            }
        });
    }
}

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
    assert.equal(changeVehicle(gt, 'opel', 'free'), gt);
    const train = changeVehicle(gt, 'r68', 'free');
    assert.deepEqual(train, { ...parked(gt, 'r68'), trip: gt.trip });
    for (let i = 0; i < 10; i++) advance(train, throttle, 0.1, level);
    assert.ok(train.speed > 1.7 && train.speed < gt.speed);
    const car = changeVehicle(train, 'opel', 'free');
    assert.deepEqual(car, { ...parked(train, 'opel'), trip: train.trip });
});

void test('both ends and the gap between the trucks can hit an obstacle', () => {
    const train = parked(home, 'r68');
    for (const forward of [-8.8, -2.67, 0, 4.8, 8.8]) {
        const pole = offset(home, home.heading, 1.1, forward);
        const contact = (p: typeof pole) => distance(p, pole) < 0.9;
        assert.equal(fits(train, 'r68', contact, unfolded), false, 'pole at ' + forward);
        assert.equal(fits(train, 'opel', contact, unfolded), true);
    }
});

for (const id of ['r68', 'powell', ...articulated] as const) {
    void test(id + ' starts clear on both lanes and can leave every road closure facing town', () => {
        for (const { pose, name } of starts) {
            const train = startAt(pose, id, 'free');
            assert.equal(distance(train, pose), 0, name);
        }
        for (const { a, b, length, heading, road } of segments) {
            for (let d = 0; d < length; d += 3) {
                const centre = mix(a, b, d / length);
                for (const side of [-1, 1]) {
                    const pose = { ...offset(centre, heading, side * road.width / 4), heading };
                    const train = startAt(pose, id, 'free');
                    assert.ok(fits(train, id, blocked, train.rig), road.name);
                    assert.ok(distance(train, pose) <= vehicles[id].length, road.name);
                    assert.equal(train.heading, heading);
                }
            }
        }
        for (const end of barriers) {
            const train = startAt(laneStart(nearestRoad(end)), id, 'free');
            const start = distance(end, train);
            assert.ok(start > vehicles[id].length / 2, end.approaches[0].road.name);
            for (let i = 0; i < 10; i++) advance(train, throttle, 0.1, level);
            assert.ok(distance(end, train) > start + 1);
            train.heading += Math.PI;
            train.speed = Math.min(15, vehicles[id].handling.maxSpeed);
            // The shorter cable car starts farther from the gate and tops
            // out at 9.5 mph. Budget five metres of run-up at each speed.
            const frames = Math.ceil(5 / (train.speed * 0.1));
            for (let i = 0; i < frames && !train.impact; i++) advance(train, { ...throttle, throttle: false }, 0.1, level);
            assert.equal(train.speed, 0);
            assert.ok(train.impact > 0);
        }
    });
}

void test('the 15G keeps both cabs and the pantograph in the parked view at every named start', () => {
    const view = drivingView(level.elevation);
    for (const { pose, name } of starts) {
        const train = startAt(pose, 'gvb15g', 'free');
        view.reset(train);
        for (const aspect of [390 / 844, 844 / 390, 1440 / 900]) {
            view.resize(aspect);
            for (const backwards of [false, true]) {
                view.update(train, 0, backwards, wheelPlane(train, level.elevation));
                checkFrame(view, train);
                const wire = offset(train, train.heading, 0, 3.5);
                const roof = new Vector3(wire.x, 4.2, wire.z).project(view.camera);
                assert.ok(Math.abs(roof.y) < 1, name);
            }
        }
    }
});

void test('overhead keeps both ends of the 24 metre tram on screen', () => {
    const train = parked(home, 'gvb15g');
    const view = drivingView(level.elevation);
    view.reset(train);
    view.cycle();
    view.cycle();
    for (const aspect of [390 / 844, 844 / 390]) {
        view.resize(aspect);
        for (const backwards of [false, true]) {
            view.update(train, 0, backwards, wheelPlane(train, level.elevation));
            checkFrame(view, train);
        }
    }
});

void test('the portrait camera follows the near destination sign through a turn', () => {
    const start = starts.find(p => p.name === 'Andrew Street');
    assert.ok(start);
    for (const backwards of [false, true]) {
        const train = startAt(start.pose, 'gvb15g', 'free');
        const view = drivingView(level.elevation);
        view.resize(390 / 844);
        view.reset(train);
        for (let i = 0; i < 120; i++) {
            advance(train, { ...throttle, right: true }, 1 / 60, level);
            view.update(train, 1 / 60, backwards, wheelPlane(train, level.elevation));
        }
        assert.ok(train.rig.front.cab.heading > 0.2);
        assert.equal(train.rig.rear.cab.heading, 0);
        const end = inWorld(train, (backwards ? train.rig.front : train.rig.rear).cab);
        view.camera.updateMatrixWorld();
        for (const side of [-0.8, 0.8]) {
            const p = offset(end, end.heading, side, backwards ? 11.42 : -11.42);
            const edge = new Vector3(p.x, 2.29, p.z).project(view.camera);
            assert.ok(Math.max(Math.abs(edge.x), Math.abs(edge.y)) < 1);
        }
    }
});

void test('the centre stays on grade as the tram folds on a banked road', () => {
    const { hinges, wheelbase } = vehicles.gvb15g;
    for (const metres of [-18, -10, -5, 0, 5, 10, 18]) {
        const train = parked({ x: 0, z: 0, heading: 0 }, 'gvb15g');
        train.rig = bend(unfolded, hinges, wheelbase, metres, metres * 0.1).rig;
        const plane = wheelPlane(train, p => 91 + 0.1 * p.x - 0.06 * p.z);
        assert.ok(Math.abs(plane.y - 91) < 1e-9);
        assert.ok(Math.abs(Math.tan(plane.roll) - 0.1) < 1e-9);
        assert.ok(Math.abs(Math.tan(plane.pitch) - 0.06) < 1e-9);
    }
});

void test('each cab follows the turn, collides outside the straight body and stays put when blocked', () => {
    const clear = { ...level, blocked: () => false };
    const train = parked(home, 'gvb15g');
    const steer = { ...throttle, right: true };
    for (let i = 0; i < 70 && train.trip < 18; i++) advance(train, steer, 0.1, clear);
    assert.ok(train.rig.front.cab.heading > 0.2 && train.rig.rear.cab.heading < -0.2);
    const view = drivingView(level.elevation);
    view.reset(train);
    view.cycle();
    for (const backwards of [false, true]) {
        const side = backwards ? -1 : 1;
        const { cab } = backwards ? train.rig.rear : train.rig.front;
        const part = inWorld(train, cab);
        const eye = offset(part, part.heading, 0, -side * vehicles.gvb15g.eye.z);
        view.update(train, 0, backwards, wheelPlane(train, level.elevation));
        assert.ok(distance(view.camera.position, eye) < 0.001);
        const pole = offset(part, part.heading, 0, 11.6 * side);
        const contact = (p: typeof pole) => distance(p, pole) < 0.65;
        assert.ok(fits(train, 'gvb15g', contact, unfolded));
        assert.ok(!fits(train, 'gvb15g', contact, train.rig));
    }
    const { rig, trip, heading } = train;
    advance(train, steer, 0.01, { ...level, blocked: () => true });
    assert.ok(train.impact > 0);
    advance(train, { ...steer, throttle: false, left: true }, 0.1, clear);
    assert.equal(train.rig, rig);
    assert.equal(train.heading, heading);
    assert.equal(train.trip, trip);
    assert.equal(changeVehicle(train, 'opel', 'free').rig, unfolded);
});

function checkFrame(view: ReturnType<typeof drivingView>, train: ReturnType<typeof parked>) {
    const { width, height, length } = vehicles[train.vehicle];
    const extent = train.vehicle === 'r68' ? rail.endWall * rail.scale : length / 2;
    view.camera.updateMatrixWorld();
    for (const side of [-1, 1]) for (const end of [-1, 1]) for (const y of [0, height]) {
        const p = offset(train, train.heading, side * width / 2, end * extent);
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
        const train = startAt(pose, 'r68', 'free');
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

void test('the curbside swing clears the walls on Church Street and after turning around at home', () => {
    for (const pose of [
        laneStart(nearestRoad({ x: -383.249, z: 908.714 })),
        { x: -0.33081, z: 13.02241, heading: -1.128573 },
    ]) {
        for (const id of ['r68', ...articulated] as const) for (const aspect of [390 / 844, 844 / 390]) {
            const view = drivingView(level.elevation);
            const train = startAt(pose, id, 'free');
            const plane = wheelPlane(train, level.elevation);
            view.reset(train);
            view.resize(aspect);
            view.update(train, 0, false, plane);
            const previous = view.camera.position.clone();
            toggleDoors(train);
            for (let frame = 0; frame < 120; frame++) {
                advance(train, { ...throttle, throttle: false }, 1 / 60, level);
                view.update(train, 1 / 60, false, plane);
                checkFrame(view, train);
                assert.ok(previous.distanceTo(view.camera.position) < 3);
                previous.copy(view.camera.position);
            }
            assert.ok(distance(previous, offset(train, train.heading, 1)) < distance(previous, train));
        }
    }
});

void test('a stop frames the curb without unwinding past camera turns or overriding a manual close-up', () => {
    for (const aspect of [390 / 844, 844 / 390]) {
        const train = parked(home, 'siemens');
        const view = drivingView(level.elevation);
        view.reset(train);
        view.resize(aspect);
        const plane = wheelPlane(train, level.elevation);
        const update = () => view.update(train, 1 / 60, false, plane);
        view.drag(true);
        view.rotate(898, 0);
        view.drag(false);
        update();
        const framed = view.camera.position.clone();
        toggleDoors(train);
        update();
        assert.ok(framed.distanceTo(view.camera.position) < 0.001);
        toggleDoors(train);
        const look = () => Math.atan2(view.camera.position.x - train.x, view.camera.position.z - train.z);
        for (let i = 0; i < 320; i++) {
            advance(train, { ...throttle, throttle: i < 80, handbrake: i >= 80 }, 1 / 60, level);
            if (i === 200) toggleDoors(train);
            const before = look();
            update();
            const delta = look() - before;
            assert.ok(Math.abs(Math.atan2(Math.sin(delta), Math.cos(delta))) < 0.22);
        }
        const right = offset(train, train.heading, 1);
        assert.ok(distance(view.camera.position, right) < distance(view.camera.position, train));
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
        const train = startAt(pose, 'r68', 'free');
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

void test('the Powell car holds cable speed and puts the conductor behind the saloon', () => {
    const car = parked(home, 'powell');
    const view = drivingView(level.elevation);
    const plane = wheelPlane(car, level.elevation);
    view.reset(car);
    for (const aspect of [390 / 844, 1280 / 720, 844 / 390]) {
        view.resize(aspect);
        view.update(car, 0, false, plane);
        checkFrame(view, car);
        const leaving = parked(home, 'powell');
        for (let i = 0; i < 60; i++) {
            advance(leaving, throttle, 1 / 60, level);
            view.update(leaving, 1 / 60, false, plane);
            checkFrame(view, leaving);
        }
        view.reset(car);
    }
    view.cycle();
    for (const backwards of [false, true]) {
        view.update(car, 0, backwards, plane);
        const eye = view.camera.position.clone().sub(new Vector3(car.x, 0, car.z));
        eye.applyAxisAngle(new Vector3(0, 1, 0), car.heading);
        assert.ok(backwards ? eye.z > 3.1 && eye.z < 4 : eye.z > -2.5 && eye.z < -0.7);
    }
    for (let i = 0; i < 50; i++) advance(car, throttle, 0.1, level);
    assert.ok(Math.abs(car.speed / 0.44704 - 9.5) < 0.02);
    assert.equal(car.rig, unfolded);
    assert.ok(car.pullingForward);
    advance(car, { ...throttle, throttle: false }, 0.1, level);
    assert.ok(car.speed > 0 && !car.pullingForward && !car.brakes);
    advance(car, { ...throttle, throttle: false, brake: true }, 0.1, level);
    assert.ok(car.speed > 0 && !car.pullingForward && car.brakes);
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
