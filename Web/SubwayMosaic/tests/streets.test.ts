import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readStreet, streetLink } from '../src/streets/links.ts';
import { streets } from '../src/streets/examples.ts';
import { scott, streetEras, validateStreet } from '../src/streets/street.ts';
import { renderExample } from '../src/signs/agencies.ts';
import { visibleStreet } from '../src/streets/draft.ts';
import type { StreetArtwork } from '../src/streets/corner.ts';
import { streetImage } from '../src/streets/render.ts';

const base = 'https://example.org/Stuff/subway-tile/';

void test('street links keep the city, both plates and the arrow and reject ambiguous edits', () => {
    const design = { ...scott, name: 'O’Farrell', block: '0200', arrow: 'left' as const };
    const url = new URL(streetLink(design, base + '#old'));
    assert.equal(url.pathname, '/Stuff/subway-tile/');
    assert.deepEqual(readStreet(url.hash), design);
    for (const bad of ['&arrow=right', '&wear=oops', '&city=sf', '&v=1', '&unknown=value']) {
        assert.equal(readStreet(url.hash + bad), undefined);
    }
    for (const [key, value] of Object.entries({ name: ' ', block: '-1', city: 'ny', arrow: 'up', era: 'future', view: '3d' })) {
        const fields = new URLSearchParams(url.hash.slice(1));
        fields.set(key, value);
        assert.equal(readStreet('#' + fields.toString()), undefined);
    }
    assert.ok(validateStreet({ ...scott, name: '<b>' }));
});

void test('street plates retain their proportions with and without the block number', () => {
    const draw = (block: string) => streetImage({ design: { ...scott, block }, wall: false, format: 'svg', width: 3300 })!;
    const pair = draw('1400');
    assert.equal(pair.height, 1170);
    assert.equal(pair.plates[1].width, 12);
    assert.equal(pair.plates[1].x, 10.5);
    assert.doesNotMatch(pair.svg!, /<text|<image/);
    assert.equal(draw('').height, 700);
    assert.equal(draw('').plates.length, 1);
});

void test('every SF era supports 3D and Flat links without changing the vector plates', () => {
    assert.deepEqual(new Set(streets.map(item => item.design.era)), new Set(Object.keys(streetEras)));
    for (const { design } of streets) {
        const sample = { ...design, wear: .67, lighting: 'sunset' as const };
        const proof = (design: StreetArtwork) => streetImage({ design, wall: false, format: 'svg', width: 1360 })!.svg!;
        const original = proof(sample);
        for (const view of ['3d', 'flat'] as const) {
            const rendered = renderExample(sample, view);
            assert.ok('kind' in rendered && rendered.kind === 'street');
            assert.equal(rendered.view, view === '3d' ? 'model' : undefined);
            assert.equal(rendered.flat, view === 'flat' ? true : undefined);
            const hash = new URL(streetLink(rendered, base)).hash;
            assert.deepEqual(readStreet(hash), rendered);
            assert.equal(proof(rendered), original);
        }
    }
    assert.deepEqual(readStreet('#v=4&city=sf&era=embossed&name=Scott&block=1400&arrow=right&view=flat'), { ...scott, flat: true });
});

void test('blue plates omit hidden block data and reject ambiguous links or invalid lighting', () => {
    const blue = { ...scott, era: 'blue' as const, arrow: 'left' as const };
    const url = new URL(streetLink(blue, base));
    assert.ok(!url.hash.includes('1400'));
    assert.deepEqual(readStreet(url.hash), visibleStreet(blue));
    for (const bad of ['&env=fog', '&env=studio&env=night', '&view=flat&view=model']) {
        assert.equal(readStreet(url.hash + bad), undefined);
    }
    assert.equal(readStreet(url.hash.replace('block=', 'block=20')), undefined);
    for (const wear of ['1.3', '-1', ' ', 'NaN', '']) assert.equal(readStreet(url.hash.replace('0.28', wear)), undefined);
    const plate = streetImage({ design: blue, wall: false, format: 'svg', width: 2200 })!;
    assert.equal(plate.plates.length, 1);
    assert.equal(plate.height, 500);
    assert.doesNotMatch(plate.svg!, /<text|Q/);
});

void test('wallpaper and exact street crops preserve the die and match the requested size', () => {
    const job = { design: scott, wall: true, format: 'svg' as const, width: 1800 };
    const face = streetImage(job)!;
    const phone = streetImage({ ...job, frame: { wallpaper: { width: 9, height: 18 } } })!;
    assert.equal(phone.width, 900);
    assert.deepEqual(face.plates, phone.plates);
    const wide = streetImage({ ...job, frame: { exact: { width: 1800, height: 600 } } })!;
    assert.equal(wide.height, 600);
    assert.deepEqual(face.plates, wide.plates);
    assert.ok(wide.view.width >= 33 && wide.view.height >= 11.7);
    assert.equal(streetImage({ ...job, frame: { exact: { width: 88888, height: 600 } } }), undefined);
});

void test('the old post fits in the wide preview and default background export', () => {
    for (const design of [scott, { ...scott, block: '' }, { ...scott, era: 'blue' as const }]) {
        const job = { design, wall: true, format: 'raster' as const, width: 2048 };
        assert.ok(streetImage({ ...job, preview: 'wide' })!.view.y < -2.62);
        assert.ok(streetImage(job)!.view.y < -2.62);
        assert.equal(streetImage({ ...job, wall: false })!.view.y, 0);
        assert.equal(streetImage({ ...job, frame: { margin: 0 } })!.view.y, 0);
    }
});
