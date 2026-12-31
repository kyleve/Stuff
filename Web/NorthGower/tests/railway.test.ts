import assert from 'node:assert/strict';
import { test } from 'node:test';
import { vehicles, type Vehicle } from '../src/car/vehicles.ts';
import { advance, fits } from '../src/drive/car.ts';
import { toggleDoors } from '../src/drive/doors.ts';
import { changeVehicle, startAt } from '../src/drive/placement.ts';
import { nextSwitch, onTrack, rollOnRails, throwSwitch, type Journey } from '../src/rail/journey.ts';
import { rails, wrapped } from '../src/rail/network.ts';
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
            const run = { cursor, backing: false, settings: new Map() };
            const next = nextSwitch(run, 0);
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

void test('all trucks clear the village, even when the middle of a rigid car cuts inside a bend', () => {
    for (const [line, track] of rails.entries()) {
        const length = track.points.at(-1)!.metres;
        // Include the approaches to each connector. A cab can be in the
        // turn several metres before its centre reaches the switch.
        const run: Journey = { cursor: { line, metres: 0, reverse: false }, settings: new Map(), backing: false };
        const extra = track.street ? 0 : 10;
        for (let s = -extra; s <= length + extra; s += 0.8) {
            const station = rollOnRails(run, s, 0).run;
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
    const turn = nextSwitch(startAt(home, 'gvb15g', 'tracks').journey!, 12);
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
        const half = vehicles[id].length / 2;
        throwSwitch(right.journey!, half, 1);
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
    throwSwitch(origin, 12, 1);
    const poses = [onTrack(origin)];
    let run = origin;
    for (let i = 1; i <= 110; i++) {
        run = rollOnRails(run, 1, 12).run;
        if (i === 31) {
            assert.notEqual(nextSwitch(run, 12).exits, nextSwitch(origin, 12).exits);
            throwSwitch(run, 12, -1);
        }
        poses.push(onTrack(run));
    }
    for (let i = 109; i >= 0; i--) {
        run = rollOnRails(run, -1, 12).run;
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

void test('a last-second switch never weakens the emergency brake', () => {
    const car = startAt(starts.find(s => s.name.includes('Public School'))!.pose, 'gvb15g', 'tracks');
    for (let i = 0; i < 1200 && nextSwitch(car.journey!, 12).metres > 2; i++) advance(car, drive, 1 / 30, level);
    throwSwitch(car.journey!, 12, -1);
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
