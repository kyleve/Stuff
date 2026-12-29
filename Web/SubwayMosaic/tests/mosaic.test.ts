import assert from 'node:assert/strict';
import { test } from 'node:test';
import { alphabet, initial, lettering, maxLength, type Style } from '../src/mosaic/design.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { pixelGrid } from '../src/mosaic/raster.ts';
import { render, renderProof } from '../src/mosaic/render.ts';
import { irtFrame, irtInset } from '../src/mosaic/irt-frame.ts';
import { indGlyph, indPitch } from '../src/mosaic/ind.ts';
import { cutSquares } from '../src/mosaic/ind/grid.ts';
import { classicGlyph } from '../src/mosaic/classic.ts';

void test('typing normalizes case and punctuation without silently dropping unsupported characters', () => {
    assert.equal(lettering('  St.  John’s – Ave  ').text, "ST. JOHN'S - AVE");
    for (const input of [' ', 'NY🗽', 'CAFÉ', 'A'.repeat(maxLength + 1)]) {
        assert.ok(lettering(input).error);
        assert.equal(lettering(input).text, '');
    }
});

void test('two strokes that separate inside one square can be painted independently', () => {
    // A single contour turns around above the joint and crosses it four times.
    const pieces: number[][] = [];
    cutSquares([[0, 0], [1, 0], [1, 2], [.75, 2], [.75, .5], [.25, .5], [.25, 2], [0, 2]], tile => {
        if (tile.every(([, y]) => y >= 1)) {
            const xs = tile.map(([x]) => x);
            pieces.push([Math.min(...xs), Math.max(...xs)]);
        }
    });
    assert.deepEqual(pieces.sort(([a], [b]) => a - b), [[0, .25], [.75, 1]]);
});

void test('the brush reaches every letter piece at platform joins and crossings', () => {
    // The loops of Penn's 3 and 8 and the waist of Broadway's B
    // used to hide whole pieces. Check the actual IDs the brush can hit.
    const examples = [
        { tablet: 'indPenn', text: '38 STREET', line2: '8 AV & BWAY', layout: 'subtitle' },
        { tablet: 'indBroadway', text: 'BROADWAY' },
        { tablet: 'indCanal', text: 'CANAL ST.', line2: 'PARK ROW', layout: 'subtitle' },
        { tablet: 'indSpringNorth', text: 'SPRING ST.', line2: '2ND & CANAL', layout: 'subtitle' },
        { tablet: 'indMetropolitan', text: 'GREENPOINT', line2: 'BY 89TH & X', layout: 'subtitle' },
    ] as const;
    for (const example of examples) {
        const sign = compose({ ...initial, style: 'ind', ...example });
        const view = framing(sign, false);
        const { ids } = renderProof(sign, pixelGrid(view, Math.ceil(view.width * 6), Math.ceil(view.height * 6)), false);
        const visible = new Set(ids);
        for (const [id, tile] of sign.tiles.entries()) {
            if (tile.material === 'letter') assert.ok(visible.has(id), example.tablet + ' hidden piece ' + id);
        }
    }
});

for (const style of ['irt', 'dual', 'ind'] satisfies Style[]) {
    void test(style + ' covers every supported character and fits the longest sign', () => {
        for (const ch of alphabet) {
            const glyph = style === 'ind' ? indGlyph(ch, 1) : classicGlyph(ch, style === 'irt', 1);
            assert.ok(glyph.width > 0 && Number.isFinite(glyph.width), ch);
            if (ch !== ' ') assert.ok(glyph.face.length, ch);
            for (const tile of [...glyph.face, ...glyph.outline]) {
                assert.ok(tile.length >= 3 && tile.flat().every(Number.isFinite), ch);
            }
        }
        const longest = compose({ ...initial, style, text: 'W'.repeat(maxLength) });
        assert.ok(longest.tiles.length < 65536, 'tile IDs fit in the renderer');
        for (const tile of longest.tiles.filter((t) => t.material === 'letter')) {
            for (const [x, y] of tile.shape) {
                assert.ok(x > -longest.inset && x < longest.width + longest.inset);
                assert.ok(y > -longest.inset && y < longest.height + longest.inset);
            }
        }
    });

    void test(style + ' has deterministic cuts and finish, with independent palette and patina', () => {
        const design = { ...initial, style, text: 'A&B, 23RD ST.' };
        const mosaic = compose(design);
        const view = framing(mosaic, true);
        const first = render(mosaic, view, 640);
        assert.deepEqual(first, render(compose(design), view, 640));
        assert.ok(first.pixels.some((channel) => channel < 65));
        for (const change of [{ wear: 1 }, { palette: 2 }]) {
            const changed = compose({ ...design, ...change });
            assert.deepEqual(
                mosaic.tiles.map((t) => t.shape),
                changed.tiles.map((t) => t.shape),
            );
            assert.notDeepEqual(first.pixels, render(changed, view, 640).pixels);
        }
    });
}

void test('the IND ordinal suffix is compact and does not replace a separate ST', () => {
    const street = compose({ ...initial, style: 'ind', text: '23 ST' });
    const ordinal = compose({ ...initial, style: 'ind', text: '23ST' });
    assert.ok(ordinal.width < street.width - 5 * indPitch);
    assert.ok(indGlyph('RD', 1).face.some((p) => p.some(([, y]) => y > 10)));
});

void test('IRT motifs fit the entire frame even between repeat lengths', () => {
    for (const width of [18, 37, 83, 124, 283]) {
        let area = 0;
        irtFrame(width, 22, (points) => {
            let doubleArea = 0;
            let [u, v] = points[points.length - 1];
            for (const [x, y] of points) {
                doubleArea += u * y - v * x;
                [u, v] = [x, y];
            }
            area += Math.abs(doubleArea) / 2;
        });
        const expected = (width + 2 * irtInset) * (22 + 2 * irtInset) - width * 22;
        assert.ok(Math.abs(expected - area) < 1e-6);
    }
});

void test('gaps between hand-cut pieces expose grout independently of offscreen tile colors', () => {
    const mosaic = compose(initial);
    const view = framing(mosaic, false);
    const image = render(mosaic, view, 1024);
    mosaic.tiles[0].rgb = [255, 0, 0];
    assert.deepEqual(render(mosaic, view, 1024), image);
});
