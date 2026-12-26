import assert from 'node:assert/strict';
import { test } from 'node:test';
import { initial, styles, type Design } from '../src/mosaic/design.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { render } from '../src/mosaic/render.ts';
import { devices, dimensions, validSize } from '../src/rendering/size.ts';
import { stations } from '../src/mosaic/stations.ts';
import { svg } from '../src/mosaic/svg.ts';

void test('editable station examples cover all eras and restore the same design', () => {
    for (const style of Object.keys(styles)) {
        assert.ok(stations.some(s => s.design.style === style && s.source?.startsWith('https://')));
    }
    for (const { name, design } of stations) {
        const shared = editableLink(design, 'https://example.com/Stuff/subway-tile/');
        assert.deepEqual(readDesign(new URL(shared).hash), design, name);
        const mosaic = compose(design);
        const view = framing(mosaic, true);
        const image = render(mosaic, view, 256);
        assert.ok(image.pixels.some((v) => v < 100), name);
    }
});

void test('glass, lighting and custom colors change the painted and vector finish', () => {
    const mosaic = compose(initial);
    const view = framing(mosaic, true);
    const before = render(mosaic, view, 480);
    const original = svg(mosaic, view, true);
    for (const finish of [{ colors: { letter: '#cc9900' } }, { grout: '#88ddff' }, { gloss: 0 }, { light: 0.8 }]) {
        const after = compose({ ...initial, ...finish });
        assert.notDeepEqual(render(after, view, 480).pixels, before.pixels);
        assert.notEqual(svg(after, view, true), original);
    }
});

void test('transparent exports retain separate sign backing and leave the wall around ornaments clear', () => {
    const design: Design = { ...initial, directions: [{ text: 'EXIT', arrow: 'both' }], motif: 'bridge' };
    const mosaic = compose(design);
    const view = framing(mosaic, false);
    const xml = svg(mosaic, view, false);
    const beds = Array.from(xml.matchAll(/<rect x="([^"]+)" y="([^"]+)" width="([^"]+)" height="([^"]+)"/g),
        ([, x, y, width, height]) => ({ x: Number(x), y: Number(y), width: Number(width), height: Number(height) }));
    assert.equal(beds.length, 2);
    const [tablet, strip] = beds;
    assert.ok(tablet.y + tablet.height < strip.y);
    assert.ok(strip.x + strip.width < view.x + view.width - 20);
    assert.match(xml, /PRINCE ST \/ EXIT/);
    const { pixels } = render(mosaic, view, 640, false);
    const alpha = pixels.filter((_, i) => i % 4 === 3);
    assert.ok(alpha.includes(0));
    assert.ok(alpha.includes(255));
});

void test('custom export sizes preserve the requested long edge in both orientations', () => {
    const mosaic = compose(initial, { wallpaper: devices.phone });
    const wallpaper = framing(mosaic, true);
    assert.deepEqual(dimensions(wallpaper, 2532), { width: 1169, height: 2532 });
    const view = framing(mosaic, false);
    assert.equal(dimensions(view, 2049).width, 2049);
    assert.ok(validSize({ ...view, width: 4, height: 1 }, 8192));
    for (const value of [127, NaN, 129.9, 8193]) assert.ok(!validSize(view, value));
    assert.ok(!validSize(wallpaper, 8192));
});

void test('the same painted piece survives wallpaper framing and transparent SVG export', () => {
    const design: Design = { ...initial, paint: [{ tile: 0, color: '#ee2309' }] };
    for (const wallpaper of [false, true]) {
        const mosaic = compose(design, wallpaper ? { wallpaper: devices.phone } : {});
        assert.deepEqual(mosaic.tiles.find(t => t.material !== 'wall')!.rgb, [238, 35, 9]);
        const vector = svg(mosaic, framing(mosaic, false), false);
        expectRedPiece(vector);
    }

    function expectRedPiece(vector: string) {
        assert.match(vector, /<polygon [^>]+fill="#[de][0-9a-f][12][0-9a-f]0[0-9a-f]"/);
    }
});
