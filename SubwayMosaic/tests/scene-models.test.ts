import assert from 'node:assert/strict';
import { test } from 'node:test';
import { systemFor, examplesFor, familyFor, familyKeys, renderExample } from '../src/signs/agencies.ts';
import { initial } from '../src/mosaic/design.ts';
import { rectangle } from '../src/rendering/geometry.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { panelCamera } from '../src/rendering/scene-camera.ts';
import { render, tileRelief } from '../src/mosaic/render.ts';
import { readSign, signLink } from '../src/signs/sign-links.ts';
import { signImage } from '../src/signs/sign-render.ts';

const url = 'https://example.org/Stuff/subway-tile/';
const measure = (value: string, size: number) => value.length * size * .55;

void test('MTA 3D and Flat links open in the same editor and retain the editable sign artwork', () => {
    for (const family of familyKeys.filter(key => systemFor(key) === 'mta')) {
        for (const { design: front } of examplesFor(family)) {
            assert.equal(familyFor(front), family);
            if (!('kind' in front)) {
                const design = { ...front, view: 'model' as const };
                assert.equal(familyFor(design), family);
                const hash = new URL(editableLink(design, url)).hash;
                assert.deepEqual(readDesign(hash), design);
                assert.equal(readDesign(hash + '&view=model'), undefined);
                assert.equal(readDesign(hash.replace('view=model', 'view=led')), undefined);
                assert.deepEqual(renderExample(front, 'flat'), design);
                continue;
            }
            assert.ok(front.kind !== 'bay' && front.kind !== 'street');
            const design = { ...front, view: 'model' as const };
            assert.equal(familyFor(design), family);
            const hash = new URL(signLink(design, url)).hash;
            assert.deepEqual(readSign(hash), design);
            assert.equal(readSign(hash + '&view=flat'), undefined);
            const flat = readSign(hash.replace('view=model', 'view=flat'));
            assert.deepEqual(flat, { ...front, flat: true });
            assert.deepEqual(renderExample(front, 'flat'), flat);
            const frame = { width: 1024, format: 'svg' as const, wall: false };
            const svg = signImage({ ...frame, design }, measure)!.svg;
            assert.equal(svg, signImage({ ...frame, design: front }, measure)!.svg);
        }
    }
});

void test('tile relief uses the original paint indices and leaves open grout at the base', () => {
    const design = examplesFor('mosaic')[0].design;
    assert.ok(!('kind' in design));
    const mosaic = compose({ ...design, view: 'model' });
    const view = framing(mosaic, false, 'wide');
    const relief = tileRelief(mosaic, view, 1160, 400);
    const model = render(mosaic, view, 1160, false, 400, relief);
    const original = render(mosaic, view, 1160, false, 400);
    assert.deepEqual(model.ids, original.ids);
    assert.deepEqual(model.pixels, original.pixels);
    assert.ok(relief.data.some((value, i) => i % 2 === 0 && value > 200));
    assert.equal(relief.data[0], 0);
    assert.equal(model.pixels[3], 0);
});

void test('raised ceramic has individual glaze and a recessed, rough joint that ignores the gloss slider', () => {
    const mosaic = compose(initial);
    mosaic.tiles = [0, 1].map(x => ({
        material: 'field', shape: rectangle(x, 0, 1, 1), x: x + .5, y: .5,
        elevation: 0, tiltX: .3, tiltY: 0, gloss: x, rgb: [20, 40, 90],
    }));
    const scan = (gloss: number) => {
        const surface = { ...mosaic, design: { ...initial, gloss } };
        const view = { x: 0, y: 0, width: 2, height: 1 };
        const relief = tileRelief(surface, view, 128, 64);
        render(surface, view, 128, false, 64, relief);
        return (x: number) => {
            const offset = (32 * 128 + x) * 2;
            return { height: relief.data[offset], roughness: relief.data[offset + 1] };
        };
    };
    const glazed = scan(.8);
    const matte = scan(0);
    assert.ok(glazed(96).roughness < glazed(32).roughness);
    assert.ok(glazed(32).roughness < matte(32).roughness);
    assert.equal(glazed(32).height, matte(32).height);
    assert.ok(glazed(63).roughness > matte(32).roughness);
    assert.deepEqual(glazed(63), matte(63));
    assert.ok(glazed(63).height < glazed(59).height && glazed(59).height < glazed(52).height);
    assert.ok(glazed(52).height > glazed(12).height);
});

void test('portrait scene framing clears the clock even on columns and respects every margin step', () => {
    for (const bounds of [{ width: .44, height: 5 }, { width: 8, height: 1.2 }]) {
        for (const aspect of [.25, 9 / 19.5, .99]) {
            let previous = 0;
            for (const margin of [0, 1, 6]) {
                const camera = panelCamera(bounds, aspect, true, margin, true);
                const visible = 2 * camera.position.z * Math.tan(camera.fov * Math.PI / 360);
                assert.ok(visible > previous);
                assert.ok(.57 - bounds.height / (2 * visible) >= 1 / 3 - 1e-8);
                assert.ok(bounds.width < aspect * visible);
                previous = visible;
            }
        }
    }
});
