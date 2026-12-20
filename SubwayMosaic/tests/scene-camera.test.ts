import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Vector3 } from 'three';
import { sceneCamera } from '../src/scene-camera.ts';

void test('each background margin reframes the whole cabinet, even for a phone or panoramic export', () => {
    for (const view of ['led', 'platform', 'passenger', 'across', 'close'] as const) {
        const [w, h, front, back] = view === 'led' ? [2.5, .91, .155, -.45] : [3.3, .56, .03, -.38];
        for (const aspect of [.25, 9 / 19.5, .9997, 1, 16 / 9, 2.9, 12]) {
            let previous = 0;
            for (let margin = -1; margin <= 6; margin += .5) {
                const wall = margin >= 0;
                const camera = sceneCamera(view, aspect, wall, Math.max(0, margin));
                camera.updateMatrixWorld();
                const label = view + ' at ' + aspect + ' with margin ' + margin;
                if (wall) {
                    assert.ok(camera.fov > previous, label);
                    previous = camera.fov;
                }
                for (const x of [-w, w]) for (const y of [-h, h]) for (const z of [front, back]) {
                    const p = new Vector3(x, y, z).project(camera);
                    const clock = wall && aspect < 1 ? .14 : 0;
                    assert.ok(Math.abs(p.x) <= 1 && Math.abs(p.y - clock) <= 1, label + ' ' + p.toArray().join(','));
                }
            }
        }
    }
});

void test('the arrival board stays square to the camera', () => {
    const camera = sceneCamera('led', 16 / 9, true, 1);
    camera.updateMatrixWorld();
    const a = new Vector3(-2.5, .91, 0).project(camera);
    const b = new Vector3(2.5, .91, 0).project(camera);
    assert.equal(a.y, b.y);
    assert.equal(a.x, -b.x);
});
