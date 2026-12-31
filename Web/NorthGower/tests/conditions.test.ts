import assert from 'node:assert/strict';
import { test } from 'node:test';
import { PerspectiveCamera } from 'three';
import { driveClock } from '../src/drive/clock.ts';
import { driveConditions } from '../src/drive/conditions.ts';
import { lightChange } from '../src/world/reflectedLight.ts';
import { nextCapture } from '../src/world/mirrorView.ts';
import { sunAt, villageTime } from '../src/world/sun.ts';

void test('the North Gower sun rises in the east and sets in the west earlier in winter', () => {
    const winter = sunAt(Date.parse('2026-12-21T17:03Z'));
    const summer = sunAt(Date.parse('2026-06-21T17:05Z'));
    // Noon at 45° north, with the Earth tilted about 23.4° each way.
    assert.ok(Math.abs(winter.altitude - 21.5) < 0.5 && winter.z > 0.9);
    assert.ok(Math.abs(summer.altitude - 68.3) < 0.5 && summer.z > 0.36);
    const dawn = sunAt(Date.parse('2026-06-21T09:17Z'));
    const dusk = sunAt(Date.parse('2026-12-24T21:25Z'));
    assert.ok(Math.abs(dawn.altitude) < 1 && dawn.x > 0.8 && dawn.z < 0);
    assert.ok(Math.abs(dusk.altitude) < 1 && dusk.x < -0.8 && dusk.z > 0);
    assert.ok(sunAt(Date.parse('2026-06-21T21:25Z')).altitude > 30);
});

void test('the Ottawa clock skips an hour in March without moving the sun by an hour', () => {
    const before = Date.parse('2026-03-08T06:59Z');
    const after = before + 60000;
    assert.match(villageTime(before), /1:59/);
    assert.match(villageTime(after), /3:00/);
    assert.ok(Math.abs(sunAt(after).altitude - sunAt(before).altitude) < 0.25);
});

void test('local light follows wall time by default and a manual choice holds until the next transition', () => {
    const conditions = driveConditions();
    const noon = Date.parse('2026-06-21T17:05Z');
    const midnight = noon + 43200000;
    assert.equal(conditions.sample(0, noon).headlights, false);
    const dark = conditions.sample(0, midnight);
    assert.equal(dark.night, 1);
    assert.equal(dark.headlights, true);
    conditions.toggleLights(0, midnight);
    assert.equal(conditions.sample(1, midnight + 1000).headlights, false);
    conditions.setTime('day', 1);
    assert.equal(conditions.sample(2, midnight).twilight, 0);
    conditions.setTime('local', 2);
    assert.equal(conditions.sample(2, midnight).headlights, true);
});

void test('rain and fog call for headlights in daylight, and surface grip follows the weather', () => {
    const c = driveConditions();
    c.setTime('day', 0);
    c.setWeather('rain');
    const rain = c.sample(1, 0);
    assert.equal(rain.headlights, true);
    assert.equal(rain.wetness, 1);
    c.setWeather('wet');
    const damp = c.sample(1, 0);
    assert.ok(damp.grip > rain.grip && damp.grip < 1);
    assert.equal(damp.headlights, false);
    c.setWeather('fog');
    assert.equal(c.sample(2, 0).headlights, true);
    c.setWeather('clear');
    assert.equal(c.sample(3, 0).grip, 1);
    c.setTime('night', 3);
    assert.equal(c.sample(4, 0).headlights, true);
    assert.equal(c.sample(4, 0).grip, 1);
});

void test('a snow shower leaves a ploughed road when it clears, without changing the local sun', () => {
    const c = driveConditions();
    const noon = Date.parse('2026-12-21T17:03Z');
    const start = c.sample(0, noon);
    assert.equal(start.season, 'summer');
    c.setWeather('snow');
    const storm = c.sample(0, noon);
    assert.equal(storm.season, 'winter');
    assert.equal(storm.headlights, true);
    assert.deepEqual(storm.sun, start.sun);
    c.setWeather('clear');
    const winter = c.sample(0, noon);
    assert.equal(winter.season, 'winter');
    assert.equal(winter.precipitation, 'none');
    assert.equal(winter.headlights, false);
    assert.ok(storm.grip < winter.grip && winter.grip < start.grip);
    c.setWeather('snow');
    c.setSeason('spring');
    const spring = c.sample(0, noon);
    assert.equal(spring.weather, 'clear');
    assert.equal(spring.grip, start.grip);
    c.setWeather('rain');
    c.setSeason('autumn');
    assert.equal(c.sample(0, noon).precipitation, 'rain');
});

void test('wet reflections follow the sun through a pause and a replay even when lamps stay on', () => {
    const c = driveConditions();
    c.setWeather('rain');
    const light = (epoch: number) => ({ vehicle: 'opel' as const, conditions: c.sample(180, epoch), brakes: false, beams: true });
    const before = Date.parse('2026-12-24T20:30Z');
    const afternoon = light(before);
    assert.equal(lightChange(afternoon, light(before + 50)), 'none');
    assert.equal(lightChange(afternoon, light(before + 60000)), 'sun');
    assert.equal(lightChange(afternoon, light(before + 6000000)), 'scene');
    c.setTime('sunset', 0);
    const end = light(before);
    c.setTime('sunset', 180);
    const replay = light(before);
    assert.equal(lightChange(end, replay), 'scene');
    assert.equal(lightChange(replay, { ...replay, brakes: true }), 'lamps');
    c.toggleLights(180, before);
    assert.equal(lightChange(replay, light(before)), 'lamps');
    c.setSeason('autumn');
    assert.equal(lightChange(replay, light(before)), 'scene');
});

void test('wet pavement reuses a nearby view briefly but follows turns, slopes and changes in lighting', () => {
    const c = driveConditions();
    c.setTime('dusk', 0);
    c.setWeather('wet');
    const light = { vehicle: 'opel' as const, conditions: c.sample(0, 0), brakes: false, beams: true };
    const camera = new PerspectiveCamera(43, 1.6);
    camera.position.set(100, 91.5, 100);
    const view = { camera, seconds: 4, level: 89, light, driving: true, doors: 'closed' as const };
    const start = camera.clone();
    const first = nextCapture(undefined, view);
    assert.ok(first);
    const next = { ...view, seconds: 4.02 };
    assert.ok(!nextCapture(first, { ...next, seconds: 4.2 }));
    assert.ok(nextCapture(first, { ...next, seconds: 4.3 }));
    const boarding = nextCapture(first, { ...next, driving: false, doors: { motion: 'opening', progress: 0.9 } });
    assert.ok(boarding);
    const stop = { ...next, driving: false, doors: 'open' as const };
    const open = nextCapture(boarding, stop);
    assert.ok(open);
    assert.ok(!nextCapture(open, stop));

    camera.translateZ(-0.27);
    assert.ok(!nextCapture(first, next));
    const rolling = { ...next, seconds: 4.033 };
    assert.ok(!nextCapture(first, rolling));
    assert.ok(nextCapture(first, rolling, first.seconds));
    assert.ok(!nextCapture(first, rolling, 4.016));
    assert.ok(nextCapture(first, { ...next, driving: false }));
    assert.ok(nextCapture(first, { ...next, seconds: 4.06 }));
    assert.ok(nextCapture(first, { ...next, level: 89.12 }));
    assert.ok(nextCapture(first, { ...next, light: { ...light, brakes: true } }));
    assert.ok(nextCapture(first, { ...next, light: { ...light, vehicle: 'r68' } }));
    const phase = { fourth: 'red', roger: 'green', remaining: 8 } as const;
    const green = { ...first, light: { ...light, phase } };
    assert.ok(!nextCapture(green, {
        ...next, light: { ...light, conditions: c.sample(0.02, 20), phase: { ...phase, remaining: 7.98 } },
    }));
    assert.ok(nextCapture(green, {
        ...next, light: { ...light, phase: { ...phase, roger: 'amber' } },
    }));
    camera.rotateY(0.015);
    assert.ok(!nextCapture(first, next));
    camera.rotateY(0.015);
    assert.ok(nextCapture(first, next));
    camera.copy(start);
    camera.aspect = 0.6;
    assert.ok(nextCapture(first, next));
    camera.copy(start);
    camera.fov = 63;
    assert.ok(nextCapture(first, next));
    camera.copy(start);
    camera.translateZ(1.2);
    assert.ok(nextCapture(first, next));
});

void test('a light switch command wins if dusk arrived while the map was open', () => {
    const conditions = driveConditions();
    const day = Date.parse('2026-12-24T20:00Z');
    const night = Date.parse('2026-12-24T22:00Z');
    assert.equal(conditions.sample(0, day).headlights, false);
    assert.equal(conditions.toggleLights(4, day).headlights, true);
    assert.equal(conditions.toggleLights(4, night).headlights, false);
    assert.equal(conditions.sample(5, night + 1000).headlights, false);
});

void test('the accelerated sunset pauses with the drive, ends at night and can be replayed', () => {
    const clock = driveClock(0);
    const conditions = driveConditions();
    const sample = (now: number) => conditions.sample(clock.frame(now).seconds, now);
    conditions.setTime('sunset', 8);
    assert.ok(sample(8000).sun.altitude > 10);
    clock.pause(98000);
    const dusk = sample(390000);
    assert.equal(dusk.twilight, 1);
    assert.equal(dusk.night, 0);
    assert.equal(dusk.headlights, true);
    clock.resume(390000);
    const end = sample(480000);
    assert.equal(end.night, 1);
    assert.equal(end.nextSky, undefined);
    conditions.setTime('sunset', 188);
    assert.equal(sample(480000).headlights, false);
});
