import assert from 'node:assert/strict';
import { test } from 'node:test';
import { initial } from '../src/mosaic/design.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { stations } from '../src/mosaic/stations.ts';
import { devices } from '../src/rendering/size.ts';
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

void test('paint above the grilles has one color in SVG and the ironwork keeps its fine edges', () => {
    const { design } = stations.find(s => s.name === '155 St · Ventilation grilles')!;
    const scene = compose({ ...design, wear: 1, gloss: 1 }, { wallpaper: devices.phone });
    const polygons = svg(scene, framing(scene, true), true).match(/<polygon [^>]+>/g)!;
    const panels = scene.tiles.flatMap((tile, i) => tile.wallSurface === 'plaster' ? [polygons[i]] : []);
    assert.ok(panels.length > 1);
    assert.equal(new Set(panels.map(p => p.match(/fill="([^"]+)"/)?.[1])).size, 1);
    assert.ok(panels.every(p => p.includes('shape-rendering="crispEdges"')));
    const grille = scene.tiles.flatMap((tile, i) => tile.wallSurface === 'bronze' ? [polygons[i]] : []);
    assert.ok(grille.length && grille.every(p => !p.includes('crispEdges')));
});

void test('a painted arch or track wall keeps one tone across the straight and shaped sections', () => {
    for (const [background, depth] of [['overlookArch', 1], ['bedfordRecess', .04], ['nostrandRecess', .04]] as const) {
        const { design } = stations.find(s => s.design.background === background)!;
        const scene = compose({ ...design, wear: 1, gloss: 1 }, { wallpaper: devices.phone });
        const polygons = svg(scene, framing(scene, true), true).match(/<polygon [^>]+>/g)!;
        // Find the actual face of the pier or the black base. A
        // second expanse of painted vault can sit high above it.
        const layer = (tile: typeof scene.tiles[number]) => tile.wallSurface === 'plaster' && tile.elevation === depth;
        const face = scene.tiles.find(tile => layer(tile) && tile.shape.length > 4);
        assert.ok(face, background);
        const coat = scene.tiles.flatMap((tile, i) =>
            layer(tile) && tile.rgb.every((value, c) => value === face.rgb[c]) ? [polygons[i]] : []);
        assert.ok(coat.some(p => p.includes('crispEdges')), background);
        assert.equal(coat.some(p => !p.includes('crispEdges')), background === 'overlookArch', background);
        assert.equal(new Set(coat.map(p => p.match(/fill="([^"]+)"/)?.[1])).size, 1, background);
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
