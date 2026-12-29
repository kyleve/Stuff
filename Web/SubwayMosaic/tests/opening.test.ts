import { test } from 'node:test';
import assert from 'node:assert/strict';
import { searchTerms } from '../src/archive/search.ts';
import { catalog, matches, series, previewLettering } from '../src/editor/catalog.ts';
import { openingStops } from '../src/mosaic/opening.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { render } from '../src/mosaic/render.ts';
import { balanceLines, typeset } from '../src/mosaic/lines.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { stations } from '../src/mosaic/stations.ts';
import { backgrounds, plaqueText } from '../src/mosaic/walls/catalog.ts';

void test('the opening route has 28 distinct editable stops including the original panel and elevated platform', () => {
    const route = series.find(s => s.name === 'Original 28')!;
    const members = catalog.filter(route.includes);
    assert.equal(members.length, 28);
    assert.deepEqual(new Set(members.map(s => s.name)), new Set(openingStops));
    assert.equal(openingStops[17], '72 St · Historic panel');
    assert.equal(openingStops[25], '125 St · Viaduct');
    const preview = previewLettering('Test 33rd St');
    const walls = new Set(members.map(entry => {
        const sample = preview(entry.design)!;
        assert.ok(!('kind' in sample) && sample.background && entry.source);
        assert.ok(backgrounds[sample.background].photo.startsWith('https://'));
        return sample.background;
    }));
    assert.equal(walls.size, 28);
});

void test('plaques reletter only the wall and remain independent of ordinals and brush strokes', () => {
    const original = stations.find(s => s.design.background === 'eagle')!.design;
    assert.equal(plaqueText(original.background!), '33');
    assert.deepEqual(balanceLines('33RD ST MTA', { style: 'irt', ordinals: true }), ['33RD ST', 'MTA']);
    assert.ok(typeset(original.text, 'irt', false, original.ordinals).width < typeset(original.text, 'irt').width);
    const edited = { ...original, badge: 'K7', paint: [{ tile: 15, color: '#00ffcc' }] };
    const hash = new URL(editableLink(edited, 'https://example.org')).hash;
    assert.deepEqual(readDesign(hash), edited);
    for (const invalid of ['LONG5', 'A+B', 'x', 'A&badge=B']) assert.equal(readDesign(hash.replace('K7', invalid)), undefined);
    assert.equal(readDesign(hash.replace('eagle', 'plain')), undefined);
    assert.equal(readDesign(hash + '&ordinals=1'), undefined);
    const after = compose(edited);
    const before = compose({ ...edited, badge: undefined });
    assert.deepEqual(framing(after, true), framing(before, true));
    assert.deepEqual(after.tiles.filter(t => t.material !== 'wall'), before.tiles.filter(t => t.material !== 'wall'));
    assert.notDeepEqual(after.tiles.filter(t => t.material === 'wall').map(t => t.shape),
        before.tiles.filter(t => t.material === 'wall').map(t => t.shape));
});

void test('a shared Columbus Circle plaque opens on the numbered pier', () => {
    const hash = '#v=1&name=HALF+MOON&style=irt&palette=0&wear=0.3&background=columbus&badge=AB';
    const wall = stations.find(s => s.name === 'Columbus Circle · Number pier')!.design.background!;
    assert.equal(plaqueText(wall), '59');
    assert.deepEqual(readDesign(hash), { text: 'HALF MOON', style: 'irt', palette: 0, wear: .3, background: wall, badge: 'AB' });
});

void test('a station number and a numbered collection have separate search results', () => {
    const search = (text: string) => catalog.filter(entry => matches(entry, searchTerms(text).split(' ')));
    assert.equal(search('Original 28').length, 28);
    assert.ok(search('59').some(item => item.name === 'Columbus Circle'));
    for (const query of ['28', '28th']) {
        const results = search(query);
        assert.ok(results.some(item => item.name === '28 St · Lexington Av'));
        assert.ok(!results.some(item => item.name === 'Old City Hall'));
    }
});

void test('the stepped casting shows the platform through its corners and leaves those corners clear in isolation', () => {
    const tablet = compose(stations.find(s => s.design.background === 'irt28')!.design);
    for (const x of [3, tablet.width - 3]) {
        for (const y of [3, tablet.height - 3]) {
            const view = { x, y, width: 1, height: 1 };
            assert.ok(render(tablet, view, 10, false).pixels.every((v, i) => i % 4 !== 3 || v === 0));
            assert.ok(render(tablet, view, 10, true).ids.some(id => tablet.tiles[id]?.material === 'wall'));
        }
    }
});

void test('the viaduct sky keeps the same courses in a taller export and honors the wall glaze', () => {
    const design = stations.find(s => s.design.background === 'viaduct')!.design;
    const original = compose(design);
    const taller = compose(design, { wallpaper: { width: 9, height: 20 } });
    const tinted = compose({ ...design, colors: { ...design.colors, wall: '#3399dd' } });
    const sky = original.tiles.find(t => t.elevation === .1)!;
    assert.ok(sky);
    assert.deepEqual(taller.tiles.find(t => t.x === sky.x && t.y === sky.y), sky);
    assert.notDeepEqual(tinted.tiles.find(t => t.x === sky.x && t.y === sky.y)?.rgb, sky.rgb);
});
