import assert from 'node:assert/strict';
import { test } from 'node:test';
import { compose } from '../src/mosaic/layout.ts';
import { vintageExamples } from '../src/mosaic/vintage-stations.ts';
import type { VintageWall } from '../src/mosaic/walls/vintage-catalog.ts';

function example(id: VintageWall) {
    return vintageExamples.find(({ design }) => design.background === id)!.design;
}

void test('the painted 2 and 3 follow their own blocks when reversed and repeated', () => {
    const design = example('pier23');
    for (const text of ['23', '32', '33', '22']) {
        const { tiles, width, height } = compose({ ...design, text });
        assert.equal(tiles.filter(t => t.material === 'field').length, text.length);
        const pitch = width / text.length;
        assert.ok(pitch / height > .72 && pitch / height < .8);
        for (const [i, digit] of Array.from(text).entries()) {
            const strokes = tiles.filter(t => t.material === 'letter' && Math.floor(t.x / pitch) === i);
            const points = strokes.flatMap(t => t.shape);
            assert.ok(points.every(([x]) => x > pitch * i + .75 && x < pitch * (i + 1) - .75));
            if (digit === '2') {
                const foot = strokes[1].shape;
                assert.ok(foot[1][0] - foot[2][0] > .6, 'the right end of the foot slopes inward');
                assert.ok(foot[2][1] - foot[1][1] > 3, 'the foot carries a heavy brush stroke');
            } else {
                const upper = Math.max(...points.filter(([, y]) => y < height * .4).map(([x]) => x));
                const lower = Math.max(...points.filter(([, y]) => y > height * .5).map(([x]) => x));
                assert.ok(lower > upper + 1, 'the lower bowl extends farther than the upper one');
            }
        }
    }
});

void test('a longer numeric name keeps the two original blocks ahead of the painted strokes', () => {
    const design = { ...example('pier23'), text: '323', paint: [{ tile: 2, color: '#ac3211' }] };
    const pieces = compose(design).tiles.filter(t => t.material !== 'wall');
    assert.equal(pieces.findIndex(t => t.material === 'letter'), 2);
    assert.deepEqual(pieces[2].rgb, [172, 50, 17]);
});

void test('existing brush indices still select the hook, diagonal and initial C across wall changes', () => {
    for (const [id, index, count] of [['pier23', 2, 11], ['westFourth', 23, 26], ['continental', 40, 112]] as const) {
        const design = example(id);
        const foreground = compose(design).tiles.filter(t => t.material !== 'wall');
        assert.equal(foreground.length, count);
        assert.equal(foreground.findIndex(t => t.material === 'letter'), index);
        const edited = compose({ ...design, background: 'plain', paint: [{ tile: index, color: '#713831' }] });
        const stroke = edited.tiles.filter(t => t.material !== 'wall')[index];
        assert.deepEqual(stroke.shape, foreground[index].shape);
        assert.deepEqual(stroke.rgb, [113, 56, 49]);
    }
});

void test('the split pillar name hangs left then right beneath the two upper bolts', () => {
    const { tiles, width } = compose(example('continental'));
    const bolts = tiles.filter(t => t.material === 'trim' && t.y < 6 && t.shape.some(([, y]) => y > 6));
    assert.equal(bolts.length, 2);
    assert.ok(bolts.every(t => Math.abs(t.x - width / 2) < width / 4));
    const left = (y: number) => Math.min(...tiles.filter(t => t.material === 'letter' && t.y > y && t.y < y + 22)
        .flatMap(t => t.shape.map(([x]) => x)));
    assert.ok(left(6) < 5);
    assert.ok(left(28) > 12 && left(28) < 14);
});

void test('paired directions keep the original paint positions after the pier blocks change width', () => {
    const mosaic = compose({
        ...example('pier23'), text: '4444',
        directions: [{ text: 'A', arrow: 'none' }, { text: 'B', arrow: 'none' }],
        paint: [{ tile: 1320, color: '#713831' }],
    });
    const strokes = mosaic.tiles.filter(t => t.material !== 'wall');
    assert.equal(strokes.findIndex(t => t.material === 'letter' && t.y > mosaic.height), 1320);
    assert.deepEqual(strokes[1320].rgb, [113, 56, 49]);
});
