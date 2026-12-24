import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { advance, parked, wheelPlane } from '../src/drive/car.ts';
import { buildings } from '../src/world/buildings.ts';
import bridges from '../src/world/data/bridges.json' with { type: 'json' };
import { terrain } from '../src/world/elevation.ts';
import { blocked } from '../src/world/neighbourhood.ts';
import { bearing, distance, home, mix, offset, segments } from '../src/world/roads.ts';

const bytes = await readFile(new URL('../public/elevation.bin', import.meta.url));
const elevation = await terrain(new Response(bytes));

void test('the high bend, low bend and roadside ditch keep their surveyed elevations', () => {
    // Independent metre samples of the ungraded federal bare-earth model.
    for (const [x, z, metres] of [[5, -9, 90.17], [-59, 167, 92.83], [-18, -185, 89.26], [-14, 74, 90.6], [-7, 75, 89.73]]) {
        assert.ok(Math.abs(elevation({ x, z }) - metres) < 0.1);
    }
    assert.ok(Math.abs(elevation(home) - 90.29) < 0.12);
});

void test('both lanes have a continuous driving surface even where the ground survey drops to a creek bed', () => {
    for (const { a, b, length, heading, road } of segments) {
        for (const side of [-1, 1]) {
            for (let d = 0; d < length; d++) {
                const p = offset(mix(a, b, d / length), heading, side * road.width / 4);
                const plane = wheelPlane({ ...p, heading }, elevation);
                assert.ok(plane.y > 85 && plane.y < 106);
                assert.ok(Math.abs(plane.pitch) < 0.09 && Math.abs(plane.roll) < 0.09,
                    road.name + ' near ' + JSON.stringify(p));
            }
        }
    }
    assert.ok(bridges.length > 0);
    for (const bridge of bridges) {
        assert.ok(!blocked(bridge));
        for (const side of [-1, 1]) {
            assert.ok(blocked(offset(bridge, bridge.heading, side * (bridge.width / 2 + 0.48))));
        }
    }
});

void test('driveway crossings bridge the ditches without tipping the car', () => {
    for (const { style, drive } of buildings) {
        if (!style || !drive) continue;
        for (const path of drive.paths) {
            for (let i = 1; i < path.length; i++) {
                const a = path[i - 1], b = path[i];
                const length = distance(a, b);
                for (let s = 0; s < length; s += 0.5) {
                    const p = mix(a, b, s / length);
                    if (distance(p, drive.front) < 2) continue;
                    const plane = wheelPlane({ ...p, heading: bearing(a, b) }, elevation);
                    assert.ok(Math.abs(plane.pitch) < 0.13 && Math.abs(plane.roll) < 0.09, JSON.stringify(p));
                }
            }
        }
    }
});

void test('reversing the heading swaps uphill and downhill without moving a parked GT', () => {
    const input = { throttle: false, brake: false, left: false, right: false, handbrake: false };
    const slope = { blocked, elevation: ({ z }: { z: number }) => 90 - z * 0.065 };
    for (const heading of [0, Math.PI]) {
        const car = parked({ ...home, heading });
        const facing = heading === 0 ? 1 : -1;
        const plane = wheelPlane(car, slope.elevation);
        assert.ok(Math.abs(Math.tan(plane.pitch) - facing * 0.065) < 1e-6);
        assert.ok(Math.abs(plane.roll) < 1e-6);
        advance(car, input, 0.1, slope);
        assert.equal(car.travel, 0);
        car.speed = 10;
        advance(car, input, 0.1, slope);
        const level = parked({ ...home, heading });
        level.speed = 10;
        advance(level, input, 0.1, { ...slope, elevation: () => 90 });
        assert.ok((level.speed - car.speed) * facing > 0.05);
    }
});
