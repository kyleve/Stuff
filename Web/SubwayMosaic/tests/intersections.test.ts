import assert from 'node:assert/strict';
import { test } from 'node:test';
import { intersectionFaces, renameStreet, validateStreets, type Intersection } from '../src/streets/corner.ts';
import { platesFor } from '../src/streets/plates.ts';
import { streetImage } from '../src/streets/render.ts';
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
    const [first, second] = intersectionFaces(corner).map((sign, i) => platesFor(sign, i === 1));
    assert.equal(first[0].width, 24);
    assert.equal(second[0].width, 42);
    const left = projection({ ...corner, angle: 'second' }, first, second);
    const right = projection({ ...corner, angle: 'first' }, first, second);
    assert.ok(left.box.x < right.box.x);
    assert.ok(left.box.x + left.box.width < right.box.x + right.box.width);
    assert.equal(left.poses[0].yaw - left.poses[1].yaw, Math.PI / 2);
});

void test('printable intersections keep both faces upright and use the same sheet for SVG and its proof', () => {
    const first = { name: 'Scott', era: 'embossed', block: '1400', arrow: 'right' } as const;
    const second = { name: 'O’Farrell', era: 'same', block: '2000', arrow: 'left' } as const;
    const design = { ...early, city: 'sf', mount: 'cap', first, second } satisfies Intersection;
    const request = { design, width: 1024, wall: false, format: 'raster' } as const;
    const model = streetImage(request)!;
    const proof = streetImage({ ...request, vectorProof: true })!;
    const svg = streetImage({ ...request, format: 'svg' })!;
    assert.ok(model.corner);
    assert.deepEqual(svg.view, proof.view);
    assert.equal(proof.plates.length, 4);
    const [a, blockA, b, blockB] = proof.plates;
    assert.ok(blockA.y < a.y && a.y + a.height < blockB.y && blockB.y < b.y);
    const turned = streetImage({ ...request, design: { ...design, flat: true, angle: 'second' } })!;
    assert.equal(turned.toSvg(), svg.toSvg());
});
