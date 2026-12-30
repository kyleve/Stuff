import assert from 'node:assert/strict';
import { test } from 'node:test';
import { atStop, stationIndex, stops } from '../src/archive/index.ts';
import { catalog, series, previewLettering } from '../src/editor/catalog.ts';
import { histories, lostCollections } from '../src/mosaic/history.ts';
import { compose } from '../src/mosaic/layout.ts';
import { stations } from '../src/mosaic/stations.ts';
import { typeset } from '../src/mosaic/lines.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';

const findStops = stationIndex(stops);

void test('historic names and period signs lead to the same examples in the library and archive', () => {
    for (const { name, names } of lostCollections) {
        const filter = { status: name };
        const group = series.find(s => s.name === name)!;
        const choices = catalog.filter(group.includes);
        const mapped = findStops(filter).flatMap(stop => atStop(stop, filter));
        assert.deepEqual(new Set(mapped.map(w => w.entry.name)), new Set(names));
        assert.deepEqual(new Set(choices.map(e => e.name)), new Set(names));
    }
    assert.equal(Object.keys(histories).length, 20);
    assert.ok(findStops({ query: 'Mott Avenue' }).some(s => s.gtfs === 'H11'));
    const mott = findStops({ query: 'Mott Avenue', status: 'Vanished names' });
    assert.deepEqual(mott.map(s => s.gtfs), ['222']);
    assert.equal(atStop(mott[0], { status: 'Vanished names' }).length, 2);
    assert.equal(findStops({ status: 'Before Helvetica', era: 'Painted signs' }).length, 2);
});

void test('the period examples preserve relettered plates, arrows and walls in editable links', () => {
    const group = series.find(s => s.name === 'Lost New York')!;
    const preview = previewLettering('Broad St');
    for (const entry of catalog.filter(group.includes)) {
        const sample = preview(entry.design)!;
        assert.ok(!('kind' in sample) && sample.background && entry.source, entry.name);
        const hash = new URL(editableLink(sample, 'https://example.org/Stuff/subway-tile/')).hash;
        const restored = readDesign(hash);
        assert.equal([restored?.text, restored?.line2].filter(Boolean).join(' '), 'BROAD ST', entry.name);
        assert.equal(restored?.tablet, sample.tablet);
        assert.equal(restored?.background, sample.background);
    }
});

void test('West End lifts the period after TH without lifting ordinary punctuation', () => {
    const line = typeset('50TH. ST.', 'dual', true, 'enamel');
    const dots = line.letters.filter(letter => letter.key === '.');
    const [raised, ordinary] = dots.map(dot => Math.max(...dot.glyph.face.flat().map(p => p[1])));
    assert.equal(ordinary - raised, 8);
});

void test('the Forest Hills plate wraps each inscription and the Lexington plaque clears directions', () => {
    const forest = stations.find(s => s.design.tablet === 'pillar')!.design;
    const { width, height, tiles } = compose(forest);
    assert.ok(Math.abs(width / height - .56) < .02);
    const divider = tiles.find(t => t.material === 'letter' && Math.round(t.shape[1][0] - t.shape[0][0]) === width - 20);
    assert.ok(divider);
    const lexington = stations.find(s => s.design.tablet === 'stencil')!.design;
    const plaque = compose({
        ...lexington, text: '0123456789', badge: 'PARK',
        directions: [{ text: 'UPTOWN', arrow: 'left' }], motif: 'monarch',
    });
    const plate = plaque.tiles.find(t => t.material === 'wall' && t.shape.length === 4 &&
        Math.round(t.shape[1][0] - t.shape[0][0]) === 34 && Math.round(t.shape[2][1] - t.shape[1][1]) === 29);
    assert.ok(plate);
    assert.ok(plate.shape[0][1] > plaque.bounds.y + plaque.bounds.height);
    assert.ok(plate.shape[2][1] < plaque.wallArea.y + plaque.wallArea.height);
});
