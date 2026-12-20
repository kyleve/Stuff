import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readStreet, scott, streetLink, validateStreet } from '../src/streets/street.ts';
import { streetImage } from '../src/streets/render.ts';

const base = 'https://example.org/Stuff/subway-tile/';

void test('street links keep the city, both plates and the arrow and reject ambiguous edits', () => {
    const design = { ...scott, name: 'O’Farrell', block: '0200', arrow: 'left' as const };
    const url = new URL(streetLink(design, base + '#old'));
    assert.equal(url.pathname, '/Stuff/subway-tile/');
    assert.deepEqual(readStreet(url.hash), design);
    for (const bad of ['&arrow=right', '&wear=oops', '&city=sf', '&v=1', '&unknown=value']) {
        assert.equal(readStreet(url.hash + bad), undefined);
    }
    for (const [key, value] of Object.entries({ name: ' ', block: '-1', city: 'ny', arrow: 'up', era: 'future', view: '3d' })) {
        const fields = new URLSearchParams(url.hash.slice(1));
        fields.set(key, value);
        assert.equal(readStreet('#' + fields.toString()), undefined);
    }
    assert.ok(validateStreet({ ...scott, name: '<b>' }));
});

void test('street plates retain their proportions with and without the block number', () => {
    const draw = (block: string) => streetImage({ design: { ...scott, block }, wall: false, format: 'svg', width: 3300 })!;
    const pair = draw('1400');
    assert.equal(pair.height, 1170);
    assert.equal(pair.plates[1].width, 12);
    assert.equal(pair.plates[1].x, 10.5);
    assert.doesNotMatch(pair.svg, /<text|<image/);
    assert.equal(draw('').height, 700);
    assert.equal(draw('').plates.length, 1);
});
