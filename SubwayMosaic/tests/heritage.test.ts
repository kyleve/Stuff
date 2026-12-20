import assert from 'node:assert/strict';
import { test } from 'node:test';
import { initial, tablets, type Design } from '../src/mosaic/design.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { render, tileRelief } from '../src/mosaic/render.ts';
import { stations } from '../src/mosaic/stations.ts';
import { svg } from '../src/mosaic/svg.ts';

void test('historic frames fit long and short inscriptions, with a separate unlettered Broadway panel', () => {
    for (const [key, label] of Object.entries(tablets)) {
        const template = stations.find(s => s.design.tablet === key)!.design;
        for (const text of ['I', 'BROADWAY', 'W'.repeat(24)]) {
            const design: Design = { ...template, text, line2: text === 'I' ? undefined : 'SECOND LINE' };
            const sign = compose(design);
            const letters = sign.tiles.filter(tile => tile.material === 'letter');
            assert.equal(letters.length > 0, key !== 'panel', label);
            for (const tile of letters) {
                for (const [x, y] of tile.shape) {
                    assert.ok(x > 0 && x < sign.width && y > 0 && y < sign.height, label);
                }
            }
            assert.ok(sign.tiles.every(tile => tile.shape.length >= 3 && Number.isFinite(tile.x + tile.y)), label);
        }
    }
});

void test('raised letters and plaques keep the same painted pieces in a new crop and in SVG', () => {
    const examples = stations.filter(s => s.design.tablet);
    // These plaques also appear in the new walls. Exercise their separate,
    // paintable Artwork versions even if a library template omits them.
    for (const motif of ['beaver', 'stockade'] as const) {
        examples.push({ name: motif, design: { ...initial, motif } });
    }
    for (const { name, design } of examples) {
        const original = compose(design);
        const tiles = original.tiles.filter(t => t.material !== 'wall');
        const index = tiles.findIndex(t => t.elevation > 0);
        assert.ok(index >= 0, name);
        const painted = compose({ ...design, paint: [{ tile: index, color: '#ac3211' }] }, { margin: 6 });
        const piece = painted.tiles.filter(t => t.material !== 'wall')[index];
        assert.deepEqual(piece.shape, tiles[index].shape);
        assert.deepEqual(piece.rgb, [172, 50, 17]);
        const view = framing(painted, false);
        const vector = svg(painted, view, false);
        assert.equal(vector.match(/<polygon /g)?.length, tiles.length);
        const height = Math.round(384 * view.height / view.width);
        const relief = tileRelief(painted, view, 384, height);
        render(painted, view, 384, false, height, relief);
        assert.ok(relief.data.some((v, i) => i % 2 === 0 && v > 200));
    }
});

void test('only early IRT links accept a known historic frame', () => {
    const design = stations.find(s => s.design.tablet === 'bleecker')!.design;
    const hash = new URL(editableLink(design, 'https://example.org/')).hash;
    assert.equal(readDesign(hash.replace('irt', 'dual')), undefined);
    assert.equal(readDesign(hash.replace('tablet=bleecker', 'tablet=unknown')), undefined);
    assert.equal(readDesign(hash + '&tablet=panel'), undefined);
});

void test('the raised ampersand has a solid crossing in the raster and vector outlines', () => {
    const sample = stations.find(s => s.design.tablet === 'city')!.design;
    const mosaic = compose({ ...sample, text: '&' });
    const view = { x: mosaic.width / 2 - 2.2, y: mosaic.height / 2 - 1, width: 0.4, height: 0.4 };
    const { ids } = render(mosaic, view, 20, false);
    assert.ok(ids.every(id => mosaic.tiles[id]?.material === 'letter'));
    const faces = mosaic.tiles.filter(tile => tile.material === 'letter');
    assert.equal(faces.length, 3, 'two non-crossing courses plus the terminal bar');
});
