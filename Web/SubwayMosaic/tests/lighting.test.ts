import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import { bayLink, readBay } from '../src/signs/bay/bay-links.ts';
import { initial } from '../src/mosaic/design.ts';
import { environments, type Lighting } from '../src/rendering/lighting.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { signExamples } from '../src/signs/mta/sign-library.ts';
import { readSign, signLink } from '../src/signs/sign-links.ts';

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
