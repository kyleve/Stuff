import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import { bayLink, readBay } from '../src/signs/bay/bay-links.ts';
import { illuminate } from '../src/rendering/illumination.ts';
import { initial } from '../src/mosaic/design.ts';
import { environments, type Lighting } from '../src/rendering/lighting.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { signExamples } from '../src/signs/mta/sign-library.ts';
import { readSign, signLink } from '../src/signs/sign-links.ts';

void test('the lamp changes reflected light while preserving lit dots, transparency and legacy tiles', () => {
    const view = { x: 0, y: 0, width: 4, height: 1 };
    const original = [80, 80, 80, 255, 255, 235, 95, 255, 90, 90, 90, 155, 0, 0, 0, 0];
    function shade(lighting: Lighting, surface: 'display' | 'mosaic' | 'paint') {
        const pixels = new Uint8ClampedArray(original);
        illuminate({ ...view, pixels }, view, view, surface, lighting, .2);
        assert.deepEqual([...pixels.filter((_, i) => i % 4 === 3)], [255, 255, 155, 0]);
        return [...pixels];
    }
    assert.deepEqual(shade('station', 'mosaic'), original);
    assert.deepEqual(shade('daylight', 'display'), shade('daylight', 'display'));
    const night = shade('night', 'display');
    assert.ok(night[0] < shade('station', 'display')[0]);
    assert.ok(night[4] > shade('night', 'paint')[4] + 120);
    assert.equal(new Set(Object.keys(environments).map(id => shade(id as Lighting, 'display').join())).size, 5);
});

const page = 'https://example.org/Stuff/subway-tile/';
void test('lighting round trips without changing the meaning of existing mosaic, subway and Bay Area links', () => {
    for (const lighting of Object.keys(environments) as Lighting[]) {
        const design = { ...initial, lighting };
        const station = { ...signExamples.station[0].design, lighting };
        const lightbox = { ...bayExample(bayStyle('bart-lightbox')), lighting };
        assert.equal(readDesign(new URL(editableLink(design, page)).hash)?.lighting, lighting);
        assert.deepEqual(readSign(new URL(signLink(station, page)).hash), station);
        assert.deepEqual(readBay(new URL(bayLink(lightbox, page)).hash), lightbox);
    }
    const legacy = [
        [editableLink(initial, page), readDesign],
        [signLink(signExamples.lirr[0].design, page), readSign],
        [bayLink(bayExample(bayStyle('breda')), page), readBay],
    ] as const;
    for (const [href, read] of legacy) {
        const { hash } = new URL(href);
        assert.doesNotMatch(hash, /env=/);
        assert.equal(read(hash)!.lighting, undefined);
        for (const value of ['', 'constructor', 'outside', 'night&env=station']) {
            assert.equal(read(hash + '&env=' + value), undefined);
        }
    }
});
