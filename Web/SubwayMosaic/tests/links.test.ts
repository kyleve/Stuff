import { test } from 'node:test';
import assert from 'node:assert/strict';
import { initial, type Design } from '../src/mosaic/design.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';

const address = 'https://example.test/Stuff/subway-tile/';
const full: Design = {
    ...initial, text: "A & B'S · MUSEUM", layout: 'equal', line2: 'NATURAL HISTORY.', motif: 'monarch',
    directions: [{ text: '1/2', arrow: 'both' }, { text: '81ST ST', arrow: 'right' }],
    light: 0, gloss: 1, overhead: 0, grout: '#000000', colors: { outer: '#FFFFFF', letter: '#aabbcc' },
    paint: [{ tile: 0, color: '#002211' }, { tile: 50245, color: '#ee9922' }],
};

void test('editable links restore the whole wall without putting the name in the page request', () => {
    for (const design of [initial, full]) {
        const url = new URL(editableLink(design, address + '#old'));
        assert.deepEqual(readDesign(url.hash), design);
        url.hash = '';
        assert.equal(url.href, address);
    }
});

void test('a missing pair of exit tiles only belongs to the matching strip at 46 St', () => {
    const edited: Design = {
        ...initial, style: 'ind', tablet: 'indQueens', directions: [{ text: '46TH ST', arrow: 'right' }],
        exitTiles: 'patch46',
    };
    const hash = new URL(editableLink(edited, address)).hash;
    assert.deepEqual(readDesign(hash), edited);
    for (const stale of [
        hash + '&exit=patch46', hash.replace('patch46', 'unknown'), hash.replace('indQueens', 'indName'),
        hash.replace('right', 'left'), hash.replace('46TH', '48TH'), hash + '&sign=TRAINS&arrow=left',
    ]) assert.equal(readDesign(stale), undefined, stale);
});

void test('reject unknown, oversized and invalid settings before rendering', () => {
    const hash = new URL(editableLink(full, address)).hash;
    for (const [key, value] of Object.entries({
        v: '3', name: 'x'.repeat(60), line: '<script>', style: '__proto__', palette: '5', wear: 'NaN',
        layout: 'unknown', art: 'constructor', sign: 'A'.repeat(25), arrow: 'up',
        outer: 'url(test)', grout: 'red', light: '2', gloss: '-1', overhead: '1.01', paint: '00XYZ!',
    })) {
        const params = new URLSearchParams(hash.slice(1));
        params.set(key, value);
        assert.equal(readDesign('#' + params.toString()), undefined, key);
    }
    assert.equal(readDesign(hash + '&overhead=.8'), undefined);
    assert.equal(readDesign(hash + '&sign=EXIT&arrow=both'), undefined);
    assert.equal(readDesign(hash + '&x=' + 'a'.repeat(2048)), undefined);
});
