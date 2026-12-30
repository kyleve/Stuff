import assert from 'node:assert/strict';
import { test } from 'node:test';
import { intersectionFaces, renameStreet, validateStreets, type Intersection } from '../src/streets/corner.ts';
import { platesFor } from '../src/streets/plates.ts';
import { projection } from '../src/streets/projection.ts';

const early = {
    kind: 'street', city: 'nyc', wear: .4, mount: 'lamp', angle: 'balanced',
    first: { name: 'E. 3rd St', era: 'humpback' }, second: { name: '1st Ave', era: 'same' },
} satisfies Intersection;

void test('each crest follows the opposite name, including a library lettering substitution', () => {
    const edited = renameStreet(early, 'Garden St');
    assert.ok('second' in edited);
    const [first, second] = intersectionFaces(edited);
    assert.ok(first.era === 'humpback' && second.era === 'humpback');
    assert.equal(first.cross, '1st Ave');
    assert.equal(second.cross, 'Garden St');
    assert.equal(early.first.name, 'E. 3rd St');
    assert.ok(validateStreets({ ...early, second: { ...early.second, name: '  ' } }));
});

void test('the same two physical blanks can face either way without losing the longer street at the edge', () => {
    const corner = { ...early, second: { name: 'Frederick Douglass Blvd', era: 'modern' } } satisfies Intersection;
    const [first, second] = intersectionFaces(corner).map(platesFor);
    assert.equal(first[0].width, 24);
    assert.equal(second[0].width, 42);
    const left = projection({ ...corner, angle: 'second' }, first, second);
    const right = projection({ ...corner, angle: 'first' }, first, second);
    assert.ok(left.box.x < right.box.x);
    assert.ok(left.box.x + left.box.width < right.box.x + right.box.width);
    assert.equal(left.poses[0].yaw - left.poses[1].yaw, Math.PI / 2);
});
