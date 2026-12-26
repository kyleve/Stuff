import assert from 'node:assert/strict';
import { test } from 'node:test';
import { drivingResolution } from '../src/resolution.ts';

void test('a slow stretch lowers the pixel limit once and a sustained recovery restores it', () => {
    const drive = drivingResolution();
    const full = 2_600_000;
    assert.equal(drive.pixels, full);
    const changes = (frames: number, fps: number) => {
        let count = 0;
        for (let i = 0; i < frames; i++) if (drive.update(1 / fps, true)) count++;
        return count;
    };

    assert.equal(changes(30, 30), 0);
    assert.equal(changes(90, 30), 1);
    assert.equal(drive.pixels, 1_800_000);
    assert.equal(changes(450, 48), 0);
    assert.equal(changes(90, 60), 0);
    assert.equal(changes(720, 60), 1);
    assert.equal(drive.pixels, full);
    assert.equal(changes(250, 45), 0);
});

void test('a display alternating between 30 and 60 fps gets one recovery attempt before stopping', () => {
    const drive = drivingResolution();
    const full = drive.pixels;
    function changes() {
        let count = 0;
        for (let i = 0; i < 1800; i++) {
            const fps = drive.pixels === full ? 30 : 60;
            if (drive.update(1 / fps, true)) count++;
        }
        return count;
    }
    assert.equal(changes(), 3);
    assert.ok(drive.pixels < full);
    drive.reset();
    assert.equal(drive.pixels, full);
    assert.equal(changes(), 3);
    drive.update(0, false);
    assert.equal(changes(), 3);
});

void test('a wake, a stop or a preview clears slow frames and restores full detail immediately', () => {
    for (const [dt, driving] of [[0, true], [1 / 60, false], [0, false]] as const) {
        const drive = drivingResolution();
        const full = drive.pixels;
        for (let i = 0; i < 30; i++) drive.update(1 / 30, true);
        assert.equal(drive.update(dt, driving), false);
        for (let i = 0; i < 30; i++) assert.equal(drive.update(1 / 30, true), false);
        for (let i = 0; i < 30; i++) drive.update(1 / 30, true);
        assert.ok(drive.pixels < full);
        assert.equal(drive.update(dt, driving), true);
        assert.equal(drive.pixels, full);
    }
});

void test('occasional stalls during a smooth drive leave the pixel limit alone', () => {
    const drive = drivingResolution();
    for (let i = 0; i < 300; i++) assert.equal(drive.update(i % 12 ? 1 / 60 : 0.15, true), false);
});
