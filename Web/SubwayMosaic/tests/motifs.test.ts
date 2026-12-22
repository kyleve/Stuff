import assert from 'node:assert/strict';
import { test } from 'node:test';
import { alphabet, motifs, type Motif } from '../src/mosaic/design.ts';
import type { Material, Polygon } from '../src/rendering/geometry.ts';
import { placeMotif } from '../src/mosaic/motifs.ts';

function pieces(motif: Motif, text: string) {
    const tiles: { shape: Polygon; material: Material }[] = [];
    placeMotif(motif, 71, -12, 28, (shape, material) => tiles.push({ shape, material }), text);
    return tiles;
}

void test('every wall ornament fits its assigned box without degenerate or background tiles', () => {
    for (const motif of Object.keys(motifs) as Motif[]) {
        const tiles = pieces(motif, 'CONEY ISLAND');
        assert.ok(tiles.length > 0, motif);
        assert.deepEqual(tiles, pieces(motif, 'CONEY ISLAND'));
        for (const { shape, material } of tiles) {
            assert.notEqual(material, 'wall');
            let area = 0;
            let [a, b] = shape[shape.length - 1];
            for (const [x, y] of shape) {
                assert.ok(Math.abs(x - 71) <= 14 && Math.abs(y + 12) <= 14, motif);
                area += a * y - b * x;
                [a, b] = [x, y];
            }
            assert.ok(Math.abs(area) > 0.001, motif);
        }
    }
});

void test('initials respond to the first two words and keep the same ceramic border', () => {
    const initial = pieces('monogram', 'Coney Island');
    assert.deepEqual(initial, pieces('monogram', 'COURT · ISLAND AV'));
    const renamed = pieces('monogram', 'Canal Street');
    assert.notDeepEqual(initial, renamed);
    assert.deepEqual(initial.filter(t => t.material === 'gold'), renamed.filter(t => t.material === 'gold'));
    assert.deepEqual(initial, pieces('monogram', 'CI'));
    assert.deepEqual(pieces('monogram', '81'), pieces('monogram', '81ST ST.·MUSEUM OF NATURAL HISTORY.'));
    assert.deepEqual(pieces('monogram', '116'), pieces('monogram', '116TH ST'));
    for (const character of alphabet.trim()) {
        assert.ok(pieces('monogram', character).some(t => t.material === 'letter'), character);
    }
});
