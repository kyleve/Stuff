import { readStreet, streetLink } from '../src/streets/links.ts';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { searchTerms } from '../src/archive/search.ts';
import { catalog, collections, matches, series, previewLettering } from '../src/editor/catalog.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { bayLink, readBay } from '../src/signs/bay/bay-links.ts';
import { readSign, signLink } from '../src/signs/sign-links.ts';

void test('every collection has multiple designs and every favorite has a unique key', () => {
    assert.equal(new Set(catalog.map(item => item.id)).size, catalog.length);
    for (const group of [...collections, ...series]) {
        const members = catalog.filter(group.includes);
        assert.ok(members.length > 1, group.name);
        const terms = searchTerms(group.name).split(' ');
        for (const item of members) assert.ok(matches(item, terms), item.name);
    }
    assert.equal(searchTerms('72nd Street'), searchTerms('72 St'));
    assert.equal(searchTerms('VAN NÉSS'), 'van ness');
    assert.ok(catalog.some(item => item.family === 'wayfinding' && matches(item, searchTerms('72nd St 1/2/3').split(' '))));
});

void test('full and partially typed street names keep the abbreviated library titles', () => {
    const results = (query: string) => catalog.filter(item => matches(item, searchTerms(query).split(' ')));
    const high = catalog.find(item => item.stop === 'A40')!;
    for (const text of ['High St', 'High Str', 'High Stree', 'High Street']) assert.ok(results(text).includes(high));
    assert.ok(results('Court Square').some(item => item.name.startsWith('Court Sq')));
    assert.ok(!results('Avenue M').some(item => item.name === 'Cypress Av'));
});

void test('station collections follow stops across sign families and exclude street namesakes', () => {
    for (const [name, stop] of [['72 St · Broadway', '123'], ['81 St · Natural History', 'A21'], ['Bleecker Street', '637']]) {
        const group = collections.find(c => c.name === name)!;
        const members = catalog.filter(group.includes);
        assert.deepEqual(members, catalog.filter(entry => entry.stop === stop));
        if (stop === '123') {
            const park = catalog.find(entry => entry.stop === 'A22')!;
            assert.ok(!group.includes(park));
            assert.ok(matches(park, searchTerms('72nd Street').split(' ')));
        }
        assert.deepEqual(new Set(members.map(entry => entry.family)), new Set(stop === '637' ? ['mosaic', 'station'] : ['mosaic', 'wayfinding', 'station']));
    }
});

void test('Try my text balances the two lettering sizes independently of the equal-height preview', () => {
    const preview = previewLettering('125TH STREET ST NICHOLAS AVE');
    const original = catalog.find(item => item.stop === 'A10' && !('kind' in item.design) && item.design.line2)!.design;
    assert.ok(!('kind' in original));
    const equal = preview({ ...original, layout: 'equal' });
    const paired = preview(original);
    assert.ok(equal && !('kind' in equal) && paired && !('kind' in paired));
    assert.deepEqual([equal.text, equal.line2], ['125TH STREET ST', 'NICHOLAS AVE']);
    assert.deepEqual([paired.text, paired.line2], ['125TH STREET', 'ST NICHOLAS AVE']);
});

void test('Try my text keeps each High Street destination on its own arrow', () => {
    for (const background of ['highExits', 'highAdamsRight', 'highAdamsBench']) {
        const { design } = catalog.find(({ design }) => !('kind' in design) && design.background === background)!;
        assert.ok(!('kind' in design));
        for (const text of ['JAY', 'JAY ST.']) {
            assert.deepEqual(previewLettering(text)(design), { ...design, text });
        }
        assert.equal(previewLettering('125TH STREET ST NICHOLAS AVE')(design), undefined);
    }
});

void test('preview lettering fits editable links and leaves the original untouched', () => {
    const address = 'https://example.org/';
    const preview = previewLettering('Sunset');
    const tooLong = previewLettering('x'.repeat(80));
    const empty = previewLettering('  ');
    for (const entry of catalog) {
        const original = structuredClone(entry.design);
        const sample = preview(entry.design);
        assert.ok(sample, entry.id);
        assert.deepEqual(entry.design, original);
        assert.equal(tooLong(entry.design), undefined);
        assert.equal(empty(entry.design), entry.design);
        if (!('kind' in sample)) {
            assert.equal(readDesign(new URL(editableLink(sample, address)).hash)?.text, 'SUNSET');
        } else if (sample.kind === 'street') {
            assert.deepEqual(readStreet(new URL(streetLink(sample, address)).hash), sample);
        } else if (sample.kind === 'bay') {
            assert.equal(readBay(new URL(bayLink(sample, address)).hash)?.name, 'Sunset');
        } else {
            const sign = readSign(new URL(signLink(sample, address)).hash);
            assert.ok(sign);
            assert.equal(sign.kind === 'wayfinding' ? sign.rows[0].text : sign.name, 'Sunset');
        }
    }
});
