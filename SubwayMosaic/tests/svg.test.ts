import assert from 'node:assert/strict';
import { test } from 'node:test';
import { initial } from '../src/mosaic/design.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { svg } from '../src/mosaic/svg.ts';

void test('each tile has an editable polygon in layout order, with optional wall tiles', () => {
    for (const style of ['irt', 'dual', 'ind'] as const) {
        const mosaic = compose({ ...initial, text: 'A', style });
        for (const wall of [true, false]) {
            const output = svg(mosaic, framing(mosaic, wall), wall);
            const pieces = mosaic.tiles.filter((tile) => wall || tile.material !== 'wall');
            const polygons = Array.from(output.matchAll(/<polygon points="([^"]+)"/g));
            assert.equal(polygons.length, pieces.length);
            polygons.forEach((match, i) => {
                const points = match[1].split(/[ ,]/).map(Number);
                const expected = pieces[i].shape.flat();
                assert.equal(points.length, expected.length);
                assert.ok(points.every((p, j) => Math.abs(p - expected[j]) < 0.00051));
            });
            assert.doesNotMatch(output, /<image|<foreignObject|<text|NaN|Infinity/);
        }
    }
});

void test('export treats the station name as XML text and preserves the selected finish', () => {
    const mosaic = compose({ ...initial, text: 'A&B', wear: 0 });
    const view = framing(mosaic, false);
    const clean = svg(mosaic, view, false);
    assert.match(clean, /<title>A&amp;B<\/title>/);
    assert.equal(clean, svg(mosaic, view, false));
    assert.notEqual(clean, svg({ ...mosaic, design: { ...mosaic.design, wear: 1 } }, view, false));
    const unsafe = { ...mosaic, design: { ...mosaic.design, text: '</title><script>' } };
    assert.match(svg(unsafe, view, false), /&lt;\/title&gt;&lt;script&gt;/);
});
