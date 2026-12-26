import assert from 'node:assert/strict';
import { test } from 'node:test';
import entries from '../src/world/data/entries.json' with { type: 'json' };
import { driveConditions } from '../src/drive/conditions.ts';
import { advance, parked, transmission, type Controls } from '../src/drive/car.ts';
import { structures, buildings, driveEntrances, facade, inside, nearbyBuildings, onDriveway, yard } from '../src/world/buildings.ts';
import { onWalkway } from '../src/world/walkways.ts';
import { landmarks, type Footprint } from '../src/world/footprints.ts';
import frontages from '../src/world/data/frontages.json' with { type: 'json' };
import { blocked, hydro, lamps, trees } from '../src/world/neighbourhood.ts';
import { barriers, bearing, distance, junctions, mix, nearestRoad, nearPavement, offset, roads, segments, separationSquared, turningCircles } from '../src/world/roads.ts';
import { destinations, home, laneStart } from '../src/world/starts.ts';

const level = { blocked, elevation: () => 0 };
const idle: Controls = { throttle: false, brake: false, left: false, right: false, handbrake: false };

void test('slick pavement lengthens emergency stops and widens tight turns without changing dry handling', () => {
    const settings = driveConditions();
    const distances: number[] = [], turns: number[] = [];
    for (const weather of ['clear', 'wet', 'rain', 'snow'] as const) {
        settings.setWeather(weather);
        const { grip } = settings.sample(0, 0);
        const surface = { elevation: () => 0, blocked: () => false, grip };
        const stop = parked(home, 'opel'), turn = parked(home, 'opel');
        stop.speed = turn.speed = 20;
        for (let i = 0; i < 180; i++) {
            advance(stop, { ...idle, handbrake: true }, 1 / 60, surface);
            if (i < 36) advance(turn, { ...idle, right: true }, 1 / 60, surface);
        }
        assert.equal(stop.speed, 0);
        distances.push(stop.trip);
        turns.push(turn.heading - home.heading);
    }
    const [dry, damp, rain, snow] = distances;
    assert.ok(dry > 13 && dry < 14 && damp > dry + 1 && rain > damp + 2 && snow > rain + 3);
    assert.ok(turns[0] > turns[1] && turns[1] > turns[2] && turns[2] > 0.23);
    assert.ok(turns[2] > turns[3] && turns[3] > 0.16);
});

void test('reverse can climb out of a steep ditch in winter rain', () => {
    const settings = driveConditions();
    settings.setSeason('winter');
    settings.setWeather('rain');
    const { grip } = settings.sample(0, 0);
    const surface = { elevation: (p: { z: number }) => p.z * 0.4, blocked: () => false, grip };
    const car = parked({ x: -377, z: 814, heading: 0 }, 'opel');
    for (let i = 0; i < 180; i++) advance(car, { ...idle, brake: true }, 1 / 60, surface);
    assert.ok(car.z > 815 && car.speed < 0);
});

void test('the start faces the northern bend of Michelangelo Court in the right lane', () => {
    const centre = nearestRoad(home);
    assert.equal(centre.road.name, 'Michelangelo Court');
    assert.ok(home.x > centre.x && home.heading > 0 && home.heading < Math.PI / 6);
    assert.ok(Math.abs(centre.distance - centre.road.width / 4) < 0.01);
    assert.ok(junctions.some(j => j.approaches.some(a => a.road.name === 'Russvern Drive') &&
        j.approaches.some(a => a.road.name === 'Prince of Wales Drive')));
});

void test('near a lane or deep in a field, a map tap finds the same street as a full survey search', () => {
    for (let z = -1410; z < 1650; z += 97) for (let x = -1470; x <= 1460; x += 73) {
        const p = { x, z };
        let best = Infinity;
        let road;
        for (const part of segments) {
            const d = separationSquared(p, part);
            if (d >= best) continue;
            best = d;
            road = part.road;
        }
        const hit = nearestRoad(p);
        assert.equal(hit.road, road);
        assert.equal(hit.distance, Math.sqrt(best));
    }
});

void test('each named street is selectable and starts in a clear lane on that street', () => {
    const names = new Set(roads.map(road => road.name));
    names.delete('Turn Lane');
    assert.deepEqual(new Set(destinations.map(d => d.name)), names);
    for (const { name, pose } of destinations) {
        const car = parked(pose, 'opel');
        assert.equal(nearestRoad(car).road.name, name);
        for (let i = 0; i < 10; i++) advance(car, { ...idle, throttle: true }, 0.1, level);
        assert.ok(car.trip > 1.7 && !car.offRoad, name);
    }
});

void test('a map click west of Russvern keeps the selected Prince of Wales approach at their shared endpoint', () => {
    const selected = nearestRoad({ x: -337.75, z: -76 });
    assert.equal(selected.road.name, 'Prince of Wales Drive');
    const car = parked(laneStart(selected), 'opel');
    assert.equal(nearestRoad(car).road.name, selected.road.name);
    assert.equal(car.heading, selected.heading);
    assert.ok(Math.abs(car.heading) < 0.2);
    advance(car, { ...idle, throttle: true }, 0.1, level);
    assert.ok(car.speed > 0 && !car.offRoad);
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

void test('collisions reach every building corner, pole and tree even across cell boundaries', () => {
    for (const h of structures) {
        if (h.radius !== undefined) {
            for (let i = 0; i < 16; i++) {
                assert.ok(blocked(offset(h, i * Math.PI / 8, h.radius + 0.7)), 'Silo at ' + JSON.stringify(h));
            }
            continue;
        }
        for (const x of [-1, 1]) for (const z of [-1, 1]) {
            const corner = yard(h, x * (h.width / 2 + 0.7), z * (h.depth / 2 + 0.7));
            assert.ok(blocked(corner), 'Building at ' + JSON.stringify(corner));
        }
    }
    for (const p of [...lamps, ...hydro, ...trees]) {
        for (const x of [-0.5, 0.5]) for (const z of [-0.5, 0.5]) {
            assert.ok(blocked({ x: p.x + x, z: p.z + z }), 'Obstacle at ' + p.x + ', ' + p.z);
        }
    }
});

void test('the farmyard is open beside the gambrel barn and the Church Street towers are solid', () => {
    const silo = structures.find(h => distance(h, landmarks.highwaySilo) < 0.1)!;
    assert.equal(silo.radius, 3.15);
    assert.ok(inside(yard(silo, 2.1, 2.1), silo, 0));
    assert.ok(!inside(yard(silo, 3, 3), silo, 0));
    const yardCentre = { x: -215, z: -278 };
    assert.ok(inside(yardCentre, landmarks.highwayBarn, 0));
    assert.ok(!blocked(yardCentre));
    for (const centre of [landmarks.hillSilo, landmarks.hillBin, { x: -699.64, z: 1350.43 }]) {
        assert.ok(blocked(centre));
        assert.ok(structures.some(h => h.radius && distance(h, centre) < 0.1));
    }
});

void test('the whole turning circle has road grip up to the surveyed edge', () => {
    const paved = parked(home, 'opel');
    paved.speed = 6;
    advance(paved, idle, 1 / 120, level);
    assert.ok(turningCircles.length > 0);
    for (const circle of turningCircles) {
        const end = nearestRoad(circle);
        assert.equal(end.road.name, circle.name);
        assert.ok(end.distance < circle.radius);
        let grass = 0;
        for (let i = 0; i < 24; i++) {
            const angle = i * Math.PI / 12;
            const p = offset(circle, angle, 0, circle.radius - 1.6);
            const car = parked({ ...p, heading: angle + Math.PI / 2 }, 'opel');
            car.speed = 6;
            advance(car, idle, 1 / 120, level);
            assert.equal(car.speed, paved.speed, circle.name);
            const outside = offset(circle, angle, 0, circle.radius + 1.5);
            // The approach and driveways continue beyond the turning circle.
            if (nearestRoad(outside).distance < 5 || onDriveway(outside)) continue;
            const lawn = parked({ ...outside, heading: angle }, 'opel');
            advance(lawn, idle, 1 / 120, level);
            assert.ok(lawn.offRoad, circle.name);
            grass++;
        }
        assert.ok(grass > 0, circle.name);
    }
});

void test('each landmark occupies one surveyed building without an inferred garage', () => {
    const corners = (h: Footprint) => [-1, 1].flatMap(side =>
        [-1, 1].map(end => yard(h, side * h.width / 2, end * h.depth / 2)));
    for (const [name, footprint] of Object.entries(landmarks)) {
        const matches = buildings.filter(h => h.landmark === name);
        assert.equal(matches.length, 1, name);
        const [site] = matches;
        assert.equal(distance(site, footprint), 0, name);
        assert.equal(site.drive, undefined, name);
        if (site.walk) assert.ok(onWalkway(site.walk.at(-1)!), name + ' path must reach the sidewalk');
        // Reorienting the entrance must keep all four corners in place.
        for (const corner of corners(footprint)) {
            assert.ok(corners(site).some(p => distance(p, corner) < 0.01), name);
        }
    }
});

void test('each detailed frontage has a garage and a front walk', () => {
    const plans = buildings.filter(h => h.style);
    const garages = plans.flatMap(h => h.drive ?? []);
    const doors = (site: typeof frontages[number]) => site.parts.filter(p => p.door !== undefined);
    assert.equal(garages.length, frontages.flatMap(doors).length);
    for (const site of frontages) {
        const { via } = site;
        if (!via) continue;
        const lanes = garages.filter(d => distance(d.paths[0][1], via[0]) < 0.01);
        assert.equal(lanes.length, doors(site).length);
        for (const lane of lanes) assert.deepEqual(lane.paths[0], [lane.kerb, ...via, lane.front]);
        if (lanes.length === 2) {
            const [left, right] = lanes;
            assert.deepEqual(left.kerb, right.kerb);
            assert.ok(distance(left.front, right.front) > site.width);
            const mid = mix(left.front, right.front, 0.5);
            assert.ok(onDriveway(mix(mid, via.at(-1)!, 0.14)));
        }
    }
    const homes = plans.filter(h => h.walk);
    assert.equal(homes.length, frontages.length);
    for (const h of homes) {
        const path = h.walk!;
        assert.ok(distance(path[0], yard(h, facade(h).door, h.depth / 2)) < 0.01);
        assert.ok(onDriveway(path.at(-1)!));
        for (let i = 1; i < path.length; i++) {
            const a = path[i - 1], b = path[i];
            for (let step = 0; step < distance(a, b); step += 0.24) {
                const p = mix(a, b, step / distance(a, b));
                assert.ok(!nearbyBuildings(p).some(other => inside(p, other, -0.08)), 'Walk crosses a wall');
            }
        }
    }
});

void test('the walk from the raised landing leaves through the open side of the railing', () => {
    const house = buildings.find(h => h.style?.design === 'landing' && h.walk)!;
    const [start, outside, bend] = house.walk!;
    const step = yard(house, facade(house).door + 2.5, house.depth / 2);
    assert.ok(distance(start, step) + distance(step, outside) - distance(start, outside) < 0.01);
    assert.ok(distance(outside, bend) > 1.5);
});

void test('every driveway has a clear paved route from the street to the garage', () => {
    const drives = buildings.flatMap(h => h.drive ?? []);
    assert.equal(driveEntrances.length, frontages.length + entries.length);
    for (const pole of [...lamps, ...hydro]) assert.ok(!onDriveway(pole), 'Pole at ' + JSON.stringify(pole));
    for (const { paths, kerb, front, twin } of drives) {
        assert.ok(nearPavement(kerb));
        assert.ok(blocked(front));
        for (const path of paths) {
            if (path.at(-1) !== front) assert.ok(nearPavement(path.at(-1)!));
            for (let i = 1; i < path.length; i++) {
                const a = path[i - 1], b = path[i];
                const length = distance(a, b), heading = bearing(a, b);
                for (let s = 0; s < length; s += 0.5) {
                    const p = mix(a, b, s / length);
                    if (distance(p, front) < 2.5) continue;
                    // A clear centreline alone can leave a lamp in front of one of the two doors.
                    for (const side of twin ? [-1.4, 0, 1.4] : [0]) {
                        const car = parked({ ...offset(p, heading, side, 0), heading }, 'opel');
                        car.speed = 3;
                        advance(car, idle, 1 / 60, level);
                        assert.ok(car.speed > 0 && !car.offRoad, 'Driveway near ' + JSON.stringify(p));
                    }
                }
            }
        }
    }
});

void test('Prince of Wales pavement still has grip where the narrower Russvern centreline is closer', () => {
    const car = parked({ x: -298.9, z: -67.8, heading: 0 }, 'opel');
    assert.equal(nearestRoad(car).road.name, 'Russvern Drive');
    advance(car, idle, 1 / 60, level);
    assert.equal(car.offRoad, false);
});

void test('selecting a closed end of the map places the car inside it facing town', () => {
    assert.ok(barriers.length > 0);
    for (const end of barriers) {
        const car = parked(laneStart(nearestRoad(end)), 'opel');
        const start = distance(end, car);
        for (let i = 0; i < 10; i++) advance(car, { ...idle, throttle: true }, 0.1, level);
        assert.ok(distance(end, car) > start + 1.7, end.approaches[0].road.name);
    }
});

void test('turning around and driving into each real closure stops the GT before its centre passes the fence', () => {
    for (const end of barriers) {
        const car = parked(laneStart(nearestRoad(end)), 'opel');
        car.heading += Math.PI;
        car.speed = 24;
        for (let i = 0; i < 2; i++) advance(car, idle, 0.1, level);
        assert.equal(car.speed, 0, end.approaches[0].road.name);
        assert.ok(car.impact > 0 && car.travel > 0 && car.travel < 7);
    }
});

void test('braking stops before reversing, while the handbrake holds', () => {
    const car = parked(home, 'opel');
    const tick = (input: Partial<Controls>) => advance(car, { ...idle, ...input }, 0.1, level);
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
        const car = parked(home, 'opel');
        car.speed = direction * 5;
        advance(car, { ...idle, right: true }, 0.1, level);
        assert.equal(Math.sign(car.heading - home.heading), direction);
    }
});

const straight = destinations.find(d => d.name === 'Prince of Wales Drive')!.pose;

void test('the GT gets to 100 km/h in about six seconds and stops within 32 m on pavement', () => {
    const car = parked(straight, 'opel');
    for (let i = 0; i < 60; i++) advance(car, { ...idle, throttle: true }, 0.1, level);
    assert.ok(car.speed * 3.6 > 98 && car.speed * 3.6 < 102);
    const before = car.trip;
    for (let i = 0; i < 22; i++) advance(car, { ...idle, brake: true }, 0.1, level);
    assert.equal(car.speed, 0);
    assert.ok(car.trip - before < 32 && !car.offRoad && !car.impact);
});

void test('a tap makes a small correction while a held turn mostly happens before release', () => {
    for (const side of ['left', 'right']) {
        for (const frames of [9, 36]) {
            const car = parked(straight, 'opel');
            car.speed = 50 / 3.6;
            const degrees = () => (car.heading - straight.heading) * 180 / Math.PI * (side === 'left' ? -1 : 1);
            for (let i = 0; i < frames; i++) advance(car, { ...idle, [side]: true }, 1 / 120, level);
            const held = degrees();
            for (let i = 0; i < 60; i++) advance(car, idle, 1 / 120, level);
            if (frames === 9) assert.ok(degrees() > 0.5 && degrees() < 2);
            else assert.ok(held > 10 && degrees() - held < 3);
        }
    }
});

void test('a long frame cannot move the nose through a barrier or replay suspended time', () => {
    const car = parked({ x: 0, z: 0, heading: 0 }, 'opel');
    car.speed = 44;
    advance(car, idle, 40, { ...level, blocked: p => Math.abs(p.z + 5) < 0.5 });
    assert.ok(car.z > -3.76 && car.z < -2.5);
    assert.equal(car.speed, 0);
    assert.ok(car.impact > 0);
    const released = parked(home, 'opel');
    released.speed = 40;
    advance(released, idle, 15, level);
    assert.ok(released.travel <= 6);
});
