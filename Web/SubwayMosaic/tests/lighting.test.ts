import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import { bayLink, readBay } from '../src/signs/bay/bay-links.ts';
import { initial, mosaicLook, princeStreet } from '../src/mosaic/design.ts';
import { environments, type Lighting } from '../src/rendering/lighting.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { signExamples } from '../src/signs/mta/sign-library.ts';
import { readSign, signLink } from '../src/signs/sign-links.ts';

const page = 'https://example.org/Stuff/subway-tile/';
void test('a shared mosaic keeps the chosen look or opens with the wall’s original treatment', () => {
    const steinway = { ...initial, background: 'steinwayBroadway' } as const;
    assert.equal(mosaicLook(princeStreet), 'illustration');
    assert.equal(mosaicLook(steinway), 'realistic');
    for (const [design, look] of [[princeStreet, 'realistic'], [steinway, 'illustration']] as const) {
        const { hash } = new URL(editableLink({ ...design, look, overhead: 0 }, page));
        assert.doesNotMatch(hash, /env=/);
        const shared = readDesign(hash)!;
        assert.equal(mosaicLook(shared), look);
        assert.equal(shared.overhead, 0);
    }
    const { hash } = new URL(editableLink(initial, page));
    assert.equal(readDesign(hash)?.look, undefined);
    for (const value of ['', 'constructor', 'night', 'illustration&look=realistic']) {
        assert.equal(readDesign(hash + '&look=' + value), undefined);
    }
});

void test('subway and Bay Area sign links retain their lighting', () => {
    for (const lighting of Object.keys(environments) as Lighting[]) {
        const station = { ...signExamples.station[0].design, lighting };
        const lightbox = { ...bayExample(bayStyle('bart-lightbox')), lighting };
        assert.deepEqual(readSign(new URL(signLink(station, page)).hash), station);
        assert.deepEqual(readBay(new URL(bayLink(lightbox, page)).hash), lightbox);
    }
    const legacy = [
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
