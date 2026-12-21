import assert from 'node:assert/strict';
import { test } from 'node:test';
import { compose, framing } from '../src/mosaic/layout.ts';
import { render, tileRelief } from '../src/mosaic/render.ts';
import { svg } from '../src/mosaic/svg.ts';
import { vintageExamples } from '../src/mosaic/vintage-stations.ts';
import { softenDistance } from '../src/mosaic/walls/platform-depth.ts';
import { initial } from '../src/mosaic/design.ts';

const end = vintageExamples.find(s => s.design.background === 'westEnd')!.design;
const woodside = vintageExamples.find(s => s.design.background === 'woodside')!.design;

void test('West End casts shadows across the windscreen and keeps the enamel independent of the bench', () => {
    const scene = compose(end);
    const view = framing(scene, true, 'wide');
    const lit = render(scene, view, 870);
    const diffuse = render(compose({ ...end, lighting: 'studio' }), view, 870);
    const { tiles } = scene;
    let shadow = 0, sunlight = 0;
    for (let i = 0; i < lit.ids.length; i++) {
        const tile = tiles[lit.ids[i]];
        if (!tile || tile.material !== 'wall' || tile.y <= scene.height + 1) continue;
        const delta = lit.pixels[i * 4] - diffuse.pixels[i * 4];
        if (delta <= 2) shadow++;
        if (delta > 50) sunlight++;
    }
    assert.ok(shadow > 1000 && sunlight > 1000);
    assert.deepEqual(lit.ids, diffuse.ids);
    const proof = render(scene, view, 435, true, 150, undefined, true);
    const studio = compose({ ...end, lighting: 'studio' });
    assert.deepEqual(proof.pixels, render(studio, view, 435, true, 150, undefined, true).pixels);
    assert.notDeepEqual(proof.pixels, render(scene, view, 435).pixels);
});

void test('changing the platform leaves the isolated lettering and its transparency intact', () => {
    for (const { design, name } of vintageExamples) {
        const scene = compose(design);
        const isolated = render(scene, framing(scene, false), 360, false);
        const clean = compose({ ...design, background: 'plain' });
        assert.deepEqual(isolated.pixels, render(clean, framing(clean, false), 360, false).pixels, name);
    }
});

void test('enamel lettering shares its plate height and can still be individually painted', () => {
    const pieces = compose(end).tiles.filter(tile => tile.material !== 'wall');
    const ink = pieces.findIndex(tile => tile.material === 'letter');
    assert.ok(ink >= 0);
    const strokes = pieces.filter(tile => tile.material === 'letter');
    assert.ok(strokes.length > 1);
    for (const tile of strokes) assert.deepEqual(tile.rgb, [255, 247, 229]);
    const mosaic = compose({ ...end, paint: [{ tile: ink, color: '#ff0044' }] });
    const view = framing(mosaic, false);
    const width = 900, height = Math.round(width * view.height / view.width);
    const surface = tileRelief(mosaic, view, width, height);
    const model = render(mosaic, view, width, false, height, surface);
    const photo = render(mosaic, view, width, false, height);
    assert.deepEqual(model.ids, photo.ids);
    const first = mosaic.tiles.findIndex(tile => tile.material !== 'wall');
    let red = 0;
    for (let i = 0; i < model.ids.length; i++) {
        if (model.ids[i] !== first + ink) continue;
        assert.ok(surface.data[2 * i] > 210);
        if (model.pixels[4 * i] - model.pixels[4 * i + 1] > 130) red++;
    }
    assert.ok(red > 100);
});

void test('the Woodside lamps stay on the post across crops and disappear without the wall', () => {
    const mosaic = compose(woodside);
    const view = framing(mosaic, true, 'wide');
    const shifted = { ...view, x: view.x + 11 };
    const surface = tileRelief(mosaic, view, 870, 300);
    assert.equal(surface.post, mosaic.width / 2 - view.x);
    assert.equal(tileRelief(mosaic, shifted, 1740, 600).post, surface.post - 11);
    assert.equal(tileRelief(mosaic, view, 870, 300, false).post, undefined);
    assert.equal(tileRelief(compose(initial), view, 870, 300).post, undefined);
});

void test('the outdoor sky has no fluorescent reflection or tile joints in either renderer', () => {
    const mosaic = compose(woodside);
    const view = framing(mosaic, true, 'wide');
    const surface = tileRelief(mosaic, view, 870, 300);
    assert.equal(surface.reflectStrip, false);
    assert.equal(tileRelief(compose(initial), view, 870, 300).reflectStrip, true);
    const model = render(mosaic, view, 870, true, 300, surface);
    const photo = render(mosaic, view, 870, true, 300);
    assert.deepEqual(model.pixels, photo.pixels);
    const pink = compose({ ...woodside, colors: { ...woodside.colors, wall: '#ff7799' } });
    const tinted = render(pink, view, 870, true, 300);
    // Sample the uninterrupted sky to the left of the lamp post.
    const row = Math.round((-1.54 - view.y) * surface.pitch);
    for (let offset = -8; offset <= 8; offset++) {
        const i = (row + offset) * 870 + 65;
        assert.equal(surface.data[i * 2 + 1], 255);
        assert.ok(photo.pixels[i * 4 + 2] > photo.pixels[i * 4] + 20);
        assert.ok(tinted.pixels[i * 4] > tinted.pixels[i * 4 + 2] + 20);
    }
});

void test('distant colors soften within each gap between posts, in either direction', () => {
    const scene = compose(woodside);
    const far = scene.tiles.findIndex(t => t.material === 'wall' && t.elevation < .5);
    const post = scene.tiles.findIndex(t => t.material === 'wall' && t.elevation >= .5);
    const letter = scene.tiles.findIndex(t => t.material === 'letter');
    for (const id of [far, post, letter]) assert.ok(id >= 0);
    const ids = Uint32Array.of(far, far, post, far, far, letter, far);
    for (const width of [1, ids.length]) {
        const pixels = new Uint8ClampedArray([0, 80, 10, 220, 200, 70, 160].flatMap(v => [v, v, v, 255]));
        const expected = new Uint8ClampedArray([40, 40, 10, 210, 210, 70, 160].flatMap(v => [v, v, v, 255]));
        softenDistance(scene, ids, pixels, width, ids.length / width, 6);
        assert.deepEqual(pixels, expected);
        assert.deepEqual(ids, Uint32Array.of(far, far, post, far, far, letter, far));
    }
});

void test('the grout color follows the shared cut without tracing each painted stroke', () => {
    const { design } = vintageExamples.find(s => s.design.background === 'pier23')!;
    const red = compose({ ...design, grout: '#ff0000' });
    const blue = compose({ ...design, grout: '#0000ff' });
    const view = framing(red, false);
    const a = render(red, view, 1120, false), b = render(blue, view, 1120, false);
    const [, top, bottom] = red.tiles.find(tile => tile.material === 'field')!.shape;
    const scale = view.width / a.width;
    let seam = 0;
    for (let i = 0; i < a.ids.length; i++) {
        const y = view.y + (Math.floor(i / a.width) + .5) * scale;
        const x = view.x + (i % a.width + .5) * scale;
        if (Math.min(x, y, red.width - x, red.height - y) < .5) continue;
        const at = top[0] + (bottom[0] - top[0]) * (y - top[1]) / (bottom[1] - top[1]);
        const delta = a.pixels[4 * i] - b.pixels[4 * i];
        if (Math.abs(x - at) < .05) {
            assert.ok(delta > 150);
            seam++;
        } else if (Math.abs(x - at) > .25) assert.equal(delta, 0);
    }
    assert.ok(seam > 1000);
});

void test('the accent color reaches all four screw heads on worn plates', () => {
    for (const background of ['westFourth', 'continental']) {
        const { design } = vintageExamples.find(s => s.design.background === background)!;
        const scene = compose(design);
        const view = framing(scene, false);
        const color = compose({ ...design, colors: { ...design.colors, accent: '#ff0099' } });
        assert.equal(color.tiles.filter(t => t.material === 'accent').length, 4);
        assert.notEqual(svg(scene, view, false), svg(color, view, false));
        assert.notDeepEqual(render(scene, view, 360, false).pixels, render(color, view, 360, false).pixels);
    }
});
