import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readStreet, streetLink } from '../src/streets/links.ts';
import { cornelia } from '../src/streets/street.ts';
import { streetDraft, visibleStreet } from '../src/streets/draft.ts';
import { newYorkPlate } from '../src/streets/new-york/plate.ts';
import type { NewYorkPlate } from '../src/streets/new-york/styles.ts';

void test('printable New York lettering needs no installed font, including numerals and punctuation', () => {
    for (const name of ['ABCDEFGHIJKLMN', 'OPQRSTUVWXYZ', 'abcdefghijklmn', 'opqrstuvwxyz', "1st 234567890. ’-'&"]) {
        const signs: NewYorkPlate[] = [
            { era: 'modern', name, district: name },
            { era: 'humpback', name, cross: name },
            { era: 'borough', name, borough: 'queens' },
        ];
        for (const sign of signs) {
            const { face } = newYorkPlate(sign);
            assert.match(face, /<path/);
            assert.doesNotMatch(face, /<text|<image|undefined|NaN|Infinity/);
        }
    }
});

void test('hidden New York fields stay local and each plate has one unambiguous link', () => {
    const base = 'https://example.org/Stuff/subway-tile/';
    const draft = streetDraft(cornelia);
    assert.equal(draft.city, 'nyc');
    const options = { ...draft.first, borough: 'bronx' as const, district: 'SoHo Historic District' };
    for (const choice of [
        options, { ...options, era: 'borough' as const }, { ...options, era: 'humpback' as const },
        { ...options, treatment: 'green' as const },
    ]) {
        const plate = visibleStreet({ ...draft, first: choice, second: { ...draft.second, name: 'Webb Av' } });
        const hash = new URL(streetLink(plate, base)).hash;
        assert.deepEqual(readStreet(hash), plate);
        const fields = new URLSearchParams(hash.slice(1));
        assert.equal(fields.has('cross'), choice.era === 'humpback');
        assert.equal(fields.has('borough'), choice.era === 'borough');
        assert.equal(fields.has('district'), choice.era === 'modern' && choice.treatment === 'district');
        for (const extra of ['cross=A', 'borough=queens', 'district=Old', 'block=5', 'city=sf', 'era=blue']) {
            if (extra === 'district=Old' && choice.era === 'modern' && choice.treatment === 'green') {
                assert.deepEqual(readStreet(hash + '&' + extra), { ...plate, district: 'Old' });
            } else assert.equal(readStreet(hash + '&' + extra), undefined);
        }
    }
    const modern = '#v=4&city=nyc&name=Bell+St&wear=0.7&era=';
    for (const style of ['modern&district=', 'modern&district=%3C', 'humpback', 'humpback&cross=+', 'borough',
        'borough&borough=constructor', 'borough&borough=boston', 'aluminum']) {
        assert.equal(readStreet(modern + style), undefined);
    }
});
