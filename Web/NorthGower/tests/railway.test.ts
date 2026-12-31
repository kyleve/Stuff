import assert from 'node:assert/strict';
import { test } from 'node:test';
import { vehicles, type Vehicle } from '../src/car/vehicles.ts';
import { axlePose, inWorld } from '../src/drive/articulation.ts';
import { advance, fits } from '../src/drive/car.ts';
import { toggleDoors } from '../src/drive/doors.ts';
import { changeVehicle, startAt } from '../src/drive/placement.ts';
import { activeTurn, board, nextSwitch, onTrack, rollOnRails, throwSwitch, type Journey } from '../src/rail/journey.ts';
import { at, rails, wrapped } from '../src/rail/network.ts';
import { runningGear } from '../src/rail/runningGear.ts';
import { starts } from '../src/world/locations.ts';
import { blocked } from '../src/world/neighbourhood.ts';
import { distance, nearestRoad } from '../src/world/roads.ts';
import { home } from '../src/world/starts.ts';

const railCars = (Object.keys(vehicles) as Vehicle[]).filter(v => v !== 'opel');
const drive = { throttle: true, brake: false, left: false, right: false, handbrake: false };
const level = { blocked, elevation: () => 0 };
const russvern = starts.find(s => s.name === 'Russvern Drive')!.pose;

void test('a run, switch or terminal is reachable from both ends of every surveyed track', () => {
    const choices = new Set<number>();
    for (const [line, track] of rails.entries()) {
        const end = track.points.at(-1)!.metres;
        assert.ok(end > 0);
        for (let i = 1; i < track.points.length; i++) assert.ok(track.points[i].metres > track.points[i - 1].metres);
        for (const reverse of [false, true]) {
            const cursor = { line, metres: reverse ? 0 : end, reverse };
            const run = { cursor, backing: false, halfLength: 0, settings: new Map() };
            const next = nextSwitch(run);
            choices.add(next.exits.length);
            assert.ok(Number.isFinite(next.metres));
            const exits = reverse ? track.start : track.end;
            for (const [index, exit] of exits.entries()) {
                run.settings.set(exits, index);
                const before = onTrack(run), after = onTrack(run, 0.001);
                assert.ok(distance(before, after) < 0.0011);
                assert.ok(Math.abs(wrapped(before.heading - after.heading)) < 0.001);
                const entry = rails[exit.line];
                assert.ok((exit.reverse ? entry.end : entry.start).some(back => back.line === line && back.reverse !== reverse));
            }
        }
    }
    assert.deepEqual(choices, new Set([0, 2, 3]));
});

void test('the leading and trailing trucks sit tangent to the selected curve on Michelangelo Court', () => {
    for (const id of railCars) {
        const spec = vehicles[id];
        const run = board(russvern, spec.length);
        throwSwitch(run, 1);
        const junction = nextSwitch(run);
        const exit = junction.exits[junction.index];
        const curve = rails[exit.line].points;
        const length = curve.at(-1)!.metres;
        const centre = junction.metres + spec.length / 2 + length / 2;
        const { pose, rig } = runningGear(rollOnRails(run, centre).run, id);
        // Sample the actual turnout independently of the offsets used to fit each car.
        for (const end of ['front', 'rear'] as const) {
            const axle = inWorld(pose, axlePose(rig[end], spec[end]));
            let nearest = at(curve, 0);
            for (let s = 0.01; s <= length; s += 0.01) {
                const point = at(curve, s);
                if (distance(axle, point) < distance(axle, nearest)) nearest = point;
            }
            const heading = nearest.heading + (exit.reverse ? Math.PI : 0);
            assert.ok(distance(axle, nearest) < 0.01, id + ' ' + end);
            assert.ok(Math.abs(wrapped(axle.heading - heading)) < 0.01, id + ' ' + end);
        }
    }
});

void test('cycling in reverse takes all three Fourth Line exits and wraps back to the left', () => {
    const fourthLine = { x: -824.49, z: 188.8, heading: 2.434 };
    const run = rollOnRails(board(fourthLine, vehicles.r68.length), -1).run;
    for (const street of ['Fourth Line Road', 'Edward Kidd Crescent', 'Shellstar Drive']) {
        const { exits, index, metres } = nextSwitch(run);
        assert.equal(exits[index].street, street);
        const beyond = rollOnRails(run, -metres - 45).run;
        assert.equal(nearestRoad(onTrack(beyond)).road.name, street);
        throwSwitch(run, 'cycle');
    }
});

void test('all trucks clear the village, even when the middle of a rigid car cuts inside a bend', () => {
    for (const [line, track] of rails.entries()) {
        const length = track.points.at(-1)!.metres;
        // Include the approaches to each connector. A cab can be in the
        // turn several metres before its centre reaches the switch.
        const run: Journey = { cursor: { line, metres: 0, reverse: false }, settings: new Map(), backing: false, halfLength: 0 };
        const extra = track.street ? 0 : 10;
        for (let s = -extra; s <= length + extra; s += 0.8) {
            const station = rollOnRails(run, s).run;
            for (const id of railCars) {
                const { length: size, hinges } = vehicles[id];
                if ((!track.start.length && s < size / 2) || (!track.end.length && length - s < size / 2)) continue;
                const { pose, rig } = runningGear(station, id);
                const label = id + ' on track ' + line + ' at ' + s;
                assert.ok(fits(pose, id, blocked, rig), label);
                if (!hinges) continue;
                if (hinges.link) {
                    for (const end of [rig.front, rig.rear]) {
                        assert.ok(Math.abs(end.link.heading) <= hinges.limit, label);
                        assert.ok(Math.abs(end.cab.heading - end.link.heading) <= hinges.limit, label);
                    }
                } else {
                    assert.ok(Math.abs(rig.front.cab.heading - rig.rear.cab.heading) <= hinges.limit, label);
                }
            }
        }
    }
});

void test('garage and map starts give every rail car a clear track while the GT keeps its lane', () => {
    assert.equal(startAt(home, 'opel', 'tracks').journey, undefined);
    for (const id of railCars) {
        for (const { pose } of starts) {
            const car = startAt(pose, id, 'tracks');
            assert.ok(car.journey && fits(car, id, blocked, car.rig));
            assert.equal(car.trip, 0);
        }
    }
    const turn = nextSwitch(startAt(home, 'gvb15g', 'tracks').journey!);
    assert.ok(turn.metres > 400 && turn.metres < 425);
    assert.deepEqual(turn.exits.map(e => e.street), ['Michelangelo Court', 'Russvern Drive']);
});

void test('selecting the same vehicle only reboards when changing mode', () => {
    const car = startAt(russvern, 'siemens', 'free');
    advance(car, drive, 0.1, level);
    const tram = changeVehicle(car, 'siemens', 'tracks');
    assert.ok(tram.journey && !tram.speed && tram.trip === car.trip && tram.trip > 0);
    assert.equal(changeVehicle(tram, 'siemens', 'tracks'), tram);
    assert.equal(changeVehicle(tram, 'siemens', 'free').journey, undefined);
});

void test('selecting a branch before the points sends the whole train down that street', () => {
    for (const id of railCars) {
        const left = startAt(russvern, id, 'tracks'), right = startAt(russvern, id, 'tracks');
        throwSwitch(right.journey!, 1);
        for (const car of [left, right]) {
            for (let t = 0; t < 240 && car.trip < 79; t++) advance(car, drive, 0.1, level);
            assert.ok(car.trip > 78 && !car.impact);
        }
        assert.equal(nearestRoad(left).road.name, 'Russvern Drive', id);
        assert.equal(nearestRoad(right).road.name, 'Michelangelo Court', id);
        assert.ok(distance(left, right) > 50);
    }
});

void test('a stopped, straddling tram cannot throw the switch underneath itself and retraces the same rails', () => {
    const car = startAt(russvern, 'gvb15g', 'tracks');
    const origin = car.journey!;
    throwSwitch(origin, 1);
    const poses = [onTrack(origin)];
    let run = origin;
    for (let i = 1; i <= 110; i++) {
        run = rollOnRails(run, 1).run;
        if (i === 31) {
            assert.notEqual(nextSwitch(run).exits, nextSwitch(origin).exits);
            throwSwitch(run, -1);
        }
        poses.push(onTrack(run));
    }
    for (let i = 109; i >= 0; i--) {
        run = rollOnRails(run, -1).run;
        assert.ok(distance(onTrack(run), poses[i]) < 0.0001);
        assert.ok(Math.abs(wrapped(onTrack(run).heading - poses[i].heading)) < 0.0001);
    }
    toggleDoors(car);
    advance(car, drive, 0.1, level);
    assert.equal(car.trip, 0);
    assert.equal(car.journey, origin);
    const blockedCar = startAt(russvern, 'r68', 'tracks');
    const initial = blockedCar.journey;
    advance(blockedCar, drive, 0.1, { ...level, blocked: () => true });
    assert.equal(blockedCar.journey, initial);
    assert.equal(blockedCar.trip, 0);
});

void test('a next-lap choice on Craighurst cannot move a stopped cab on this lap', () => {
    const pose = starts.find(s => s.name === 'Craighurst Drive')!.pose;
    const first = startAt(pose, 'gvb15g', 'tracks').journey!;
    throwSwitch(first, -1);
    const stopped = rollOnRails(first, 46).run;
    const lap = nextSwitch(stopped);
    assert.ok(lap.metres > 500);
    const light = activeTurn(stopped);
    const gear = runningGear(stopped, 'gvb15g');
    throwSwitch(stopped, 'cycle');
    assert.equal(activeTurn(stopped), light);
    assert.deepEqual(runningGear(stopped, 'gvb15g'), gear);
    assert.notEqual(nextSwitch(stopped).index, lap.index);
    const again = rollOnRails(stopped, lap.metres - 5).run;
    assert.ok(Math.abs(nextSwitch(again).metres - 5) < 0.001);
    assert.notEqual(activeTurn(again), light);
    const backed = rollOnRails(stopped, -20).run;
    const approach = rollOnRails(backed, 12).run;
    assert.notEqual(activeTurn(approach), light);
});

void test('Fourth Line lights the Roger Stevens turn before the short approach locks', () => {
    const car = startAt({ x: -480, z: 580, heading: 2.43 }, 'gvb15g', 'tracks');
    const run = rollOnRails(car.journey!, 80).run;
    const straight = activeTurn(run);
    throwSwitch(run, -1);
    const { exits, index, metres } = nextSwitch(run);
    assert.ok(metres > 5 && metres < 8);
    assert.equal(exits[index].street, 'Roger Stevens Drive');
    assert.notEqual(straight, activeTurn(run));
    assert.equal(activeTurn(run), exits[index].line);
    const locked = rollOnRails(run, 10).run;
    throwSwitch(locked, 1);
    assert.equal(activeTurn(locked), exits[index].line);
});

void test('cruising on a curve does not chatter the air brake between slowdowns', () => {
    const car = startAt(russvern, 'r68', 'tracks');
    throwSwitch(car.journey!, 1);
    let braking = false;
    for (let i = 0; i < 720; i++) {
        advance(car, drive, 1 / 60, level);
        if (car.brakes) {
            braking = true;
            assert.ok(car.acceleration < -0.05);
        }
    }
    assert.ok(braking);
});

void test('a last-second switch never weakens the emergency brake', () => {
    const car = startAt(starts.find(s => s.name.includes('Public School'))!.pose, 'gvb15g', 'tracks');
    for (let i = 0; i < 1200 && nextSwitch(car.journey!).metres > 2; i++) advance(car, drive, 1 / 30, level);
    throwSwitch(car.journey!, -1);
    const before = car.speed;
    assert.ok(before > 19);
    advance(car, { ...drive, handbrake: true }, 0.1, level);
    assert.ok(before - car.speed >= 0.91 && car.brakes);
});

void test('a buffer stop holds the cab inside the village and lets the driver back out', () => {
    const last = rails.find(r => r.street === 'Carolin Court')!.points.at(-1)!;
    const car = startAt(last, 'r68', 'tracks');
    for (let i = 0; i < 30; i++) advance(car, drive, 0.1, level);
    const metres = car.trip;
    assert.equal(car.speed, 0);
    assert.ok(metres > 0 && metres < 1 && car.brakes);
    advance(car, drive, 0.15, level);
    assert.equal(car.trip, metres);
    for (let i = 0; i < 20; i++) advance(car, { ...drive, brake: true, throttle: false }, 0.1, level);
    assert.ok(car.speed < 0 && car.trip > metres + 1 && car.journey!.backing);
});
