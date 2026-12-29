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

void test('recut tablets and artwork keep the design without replaying strokes on unrelated pieces', () => {
    const links = [
        'name=72+ST&style=irt&tablet=panel&background=broadway',
        'name=72+ST&style=irt&tablet=broadway',
        'name=COLUMBUS&style=irt&tablet=caravel',
        'name=MONTROSE&style=dual&tablet=interlocked',
        'name=WALL+ST&style=irt&art=stockade',
        'name=MUSEUM&style=ind&art=monarch',
    ];
    for (const fields of links) {
        const hash = '#v=1&palette=0&wear=0.3&' + fields + '&letter=%230077ff';
        const unpainted = readDesign(hash)!;
        assert.ok(unpainted, fields);
        assert.deepEqual(readDesign(hash + '&paint=41cff0077'), unpainted, fields);
        const repainted = { ...unpainted, paint: [{ tile: 5232, color: '#ff0077' }] };
        const shared = new URL(editableLink(repainted, address)).hash;
        assert.ok(!new URLSearchParams(shared.slice(1)).has('paint'), fields);
        assert.deepEqual(readDesign(shared), repainted);
    }
    const ordinary = new URL(editableLink(initial, address)).hash;
    assert.equal(readDesign(ordinary + '&paint2=0ff00ff'), undefined);
    assert.deepEqual(readDesign(ordinary + '&paint=0ff00ff')?.paint, [{ tile: 0, color: '#ff00ff' }]);
});

void test('reject unknown, oversized and invalid settings before rendering', () => {
    const hash = new URL(editableLink(full, address)).hash;
    for (const [key, value] of Object.entries({
        v: '3', name: 'x'.repeat(60), line: '<script>', style: '__proto__', palette: '5', wear: 'NaN',
        layout: 'unknown', art: 'constructor', sign: 'A'.repeat(25), arrow: 'up',
        outer: 'url(test)', grout: 'red', light: '2', gloss: '-1', overhead: '1.01', paint2: '00XYZ!',
    })) {
        const params = new URLSearchParams(hash.slice(1));
        params.set(key, value);
        assert.equal(readDesign('#' + params.toString()), undefined, key);
    }
    assert.equal(readDesign(hash + '&overhead=.8'), undefined);
    assert.equal(readDesign(hash + '&paint2=0ff00ff'), undefined);
    assert.equal(readDesign(hash + '&paint=0ff00ff'), undefined);
    assert.equal(readDesign(hash + '&sign=EXIT&arrow=both'), undefined);
    assert.equal(readDesign(hash + '&x=' + 'a'.repeat(2048)), undefined);
});
