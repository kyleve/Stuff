import assert from 'node:assert/strict';
import { test } from 'node:test';
import { signExamples } from '../src/signs/mta/sign-library.ts';
import { readDesign } from '../src/mosaic/links.ts';
import { readSign, signLink, validateSign } from '../src/signs/sign-links.ts';
import type { RailSign, StationSign, TransitSign, Wayfinding } from '../src/signs/signs.ts';

const address = 'https://example.test/Stuff/subway-tile/?demo=1';
const station: StationSign = {
    kind: 'station', placement: 'entrance', name: '81 Street\nMuseum of\nNatural History',
    detail: 'Uptown &  The Bronx', routes: 'BC', accessible: true, elevator: 'Elevator at\n81 St', wear: 0,
};
const way: Wayfinding = {
    kind: 'wayfinding', wear: 0.25,
    rows: [
        { type: 'exit', arrow: '↗', routes: '', text: '', accessible: false },
        { type: 'trains', arrow: '', routes: '127Z', text: 'Queens\n& Brooklyn', accessible: true },
        { type: 'transfer', arrow: '←', routes: 'X0', text: '', accessible: false },
    ],
};
const rail: RailSign = {
    kind: 'lirr', name: 'Mastic – Shirley', italic: false, band: '#30a8F0',
    left: 'Direction to New York', right: 'Direction to Points East', wear: 1,
};

void test('sign links retain all fields and keep the design out of the page request', () => {
    const signs: TransitSign[] = [
        { ...station, flat: true, lighting: 'night' }, { ...way, flat: true },
        { ...rail, flat: true, lighting: 'sunset' },
        { ...rail, kind: 'north', flat: true, italic: true, left: '', right: 'Track 1' },
        station, { ...station, placement: 'column', name: '駅'.repeat(72), detail: '北'.repeat(60), elevator: '東'.repeat(80) },
        { ...station, placement: 'platform', name: '  <27> & 7 + 8 # 1  ' }, way, rail,
        { ...rail, kind: 'north', name: 'Katonah', italic: true, left: '', right: '' },
    ];
    for (const sign of signs) {
        assert.equal(validateSign(sign), undefined);
        const url = new URL(signLink(sign, address + '#old'));
        assert.deepEqual(readSign(url.hash), sign);
        assert.equal(readDesign(url.hash), undefined);
        url.hash = '';
        assert.equal(url.href, address);
    }
});

void test('reject invalid label lengths, line counts and markup in non-text fields', () => {
    const train = new URL(signLink(rail, address)).hash;
    const subway = new URL(signLink(station, address)).hash;
    assert.equal(readSign(train + '&view=flat&view=model'), undefined);
    assert.equal(readSign(subway + '&view=flat&view=flat'), undefined);
    assert.equal(readSign(subway + '&view=3d'), undefined);
    const invalid: TransitSign[] = [
        { ...station, name: ' \n ' }, { ...station, name: 'a\nb\nc\nd' },
        { ...station, name: 'Union\u0000Square' }, { ...station, detail: 'a\nb\nc' },
        { ...station, elevator: 'x'.repeat(81) }, { ...station, routes: '123456789' },
        { ...rail, name: 'a\nb' }, { ...rail, right: 'x'.repeat(33) }, { ...rail, band: 'url(#x)' },
        { ...way, rows: [] }, { ...way, rows: [...way.rows, way.rows[0]] },
        { ...way, rows: [{ ...way.rows[2], type: 'text' }] },
        { ...way, rows: [{ ...way.rows[1], routes: '<svg>' }] },
        { ...way, rows: [{ ...way.rows[0], text: 'x'.repeat(61) }] },
    ];
    for (const sign of invalid) {
        assert.ok(validateSign(sign));
        assert.equal(readSign(new URL(signLink(sign, address)).hash), undefined);
    }
});

void test('reject malformed fragments before a hidden or ambiguous field can change the restored sign', () => {
    const hash = new URL(signLink({ ...way, rows: [way.rows[0]] }, address)).hash;
    for (const [key, value] of Object.entries({
        v: '1', kind: 'mosaic', wear: 'NaN', arrow: 'constructor', type: '__proto__', accessible: 'true',
    })) {
        const fields = new URLSearchParams(hash.slice(1));
        fields.set(key, value);
        assert.equal(readSign('#' + fields.toString()), undefined, key);
    }
    assert.equal(readSign(hash + '&wear=0.25'), undefined);
    assert.equal(readSign(hash + '&arrow='), undefined);
    assert.equal(readSign(hash.replace('&text=', '')), undefined);
    const entrance = new URL(signLink(station, address)).hash;
    assert.equal(readSign(entrance.replace('entrance', '__proto__')), undefined);
    assert.equal(readSign(hash + 'x'.repeat(4096)), undefined);
});

void test('each sign preset has a shareable design in its own family', () => {
    for (const [family, examples] of Object.entries(signExamples)) {
        assert.ok(examples.length);
        for (const { design } of examples) {
            assert.equal(design.kind, family);
            assert.deepEqual(readSign(new URL(signLink(design, address)).hash), design);
        }
    }
});
