import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readStreet, streetLink } from '../src/streets/links.ts';
import { streetDraft, visibleStreet } from '../src/streets/draft.ts';
import { newYorkCorners, sanFranciscoCorners } from '../src/streets/examples.ts';
import { scott } from '../src/streets/street.ts';
import { intersectionFaces, renameStreet, scottCorner, validateStreets, villageCorner, type Intersection } from '../src/streets/corner.ts';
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
    assert.ok(svg.svg);
    assert.equal(turned.svg, svg.svg);
    assert.equal(proof.svg, svg.svg);
});

function share(design: Intersection) {
    return new URL(streetLink(design, 'https://example.org/Stuff/subway-tile/')).hash;
}

void test('a shared corner distinguishes following the first era from choosing that same era independently', () => {
    const independent = {
        ...villageCorner, angle: 'first', lighting: 'sunset',
        second: { ...villageCorner.second, era: 'modern', district: villageCorner.first.district },
    } satisfies Intersection;
    const boroughs = {
        ...villageCorner, angle: 'second', mount: 'lamp',
        first: { name: 'Webb Av', era: 'borough', borough: 'bronx' },
        second: { name: 'Fordham Rd', era: 'borough', borough: 'bronx' },
    } satisfies Intersection;
    const examples = [...newYorkCorners, ...sanFranciscoCorners].map(item => item.design);
    for (const corner of [independent, boroughs, ...examples]) {
        for (const view of [{ flat: true }, { view: 'model' }] as const) {
            const original = { ...corner, ...view };
            const fields = new URLSearchParams(share(original).slice(1));
            fields.sort();
            const result = readStreet(fields.toString());
            assert.deepEqual(result, original);
            assert.deepEqual(visibleStreet(streetDraft(result)), original);
        }
    }
    const draft = streetDraft(independent);
    assert.equal(draft.city, 'nyc');
    draft.first.treatment = 'green';
    const edited = visibleStreet(draft);
    assert.ok('second' in edited);
    const [first, other] = intersectionFaces(edited);
    assert.ok(!('district' in first));
    assert.ok('district' in other && other.district === villageCorner.first.district);
});

void test('a blue street drops only its own number, even in catalog links that skip the controls', () => {
    const first = { ...scottCorner.first, era: 'blue' as const };
    const second = { ...scottCorner.second, era: 'blue' as const };
    const unnumbered = { block: '', arrow: 'right' };
    assert.deepEqual(readStreet(share({ ...scottCorner, first })), {
        ...scottCorner, first: { ...first, ...unnumbered }, second: { ...scottCorner.second, ...unnumbered },
    });
    assert.deepEqual(readStreet(share({ ...scottCorner, second })), {
        ...scottCorner, second: { ...second, ...unnumbered },
    });
    const draft = streetDraft(scottCorner);
    assert.equal(draft.city, 'sf');
    draft.first.name = 'Market';
    draft.second.block = '0250';
    draft.second.arrow = 'left';
    const single = visibleStreet({ ...draft, layout: 'single' });
    assert.deepEqual(single, { ...scott, name: 'Market' });
    assert.equal(scottCorner.first.name, 'Scott');
    assert.equal(scottCorner.second.block, '2000');
    const paired = visibleStreet(draft);
    assert.ok('second' in paired);
    assert.deepEqual(readStreet(share(paired)), paired);
});

void test('incomplete, conflicting or mixed-city corner links cannot silently change a design', () => {
    for (const original of [scottCorner, villageCorner]) {
        const hash = share(original);
        for (const key of ['cross', 'crossEra', 'angle', 'corner', 'wear']) {
            const fields = new URLSearchParams(hash.slice(1));
            fields.delete(key);
            assert.equal(readStreet(fields.toString()), undefined, key);
            assert.equal(readStreet(hash + '&' + key + '=x'), undefined, key);
        }
        const invalid = {
            cross: ' ', angle: 'constructor', corner: original.city === 'nyc' ? 'cap' : 'lamp',
            crossEra: original.city === 'nyc' ? 'embossed' : 'borough',
            crossBorough: 'brooklyn', crossArrow: 'up', crossDistrict: 'North',
        };
        for (const [key, value] of Object.entries(invalid)) {
            const fields = new URLSearchParams(hash.slice(1));
            fields.set(key, value);
            assert.equal(readStreet(fields.toString()), undefined, key);
        }
    }
});
