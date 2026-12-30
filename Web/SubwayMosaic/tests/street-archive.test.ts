import assert from 'node:assert/strict';
import { readdirSync } from 'node:fs';
import { test } from 'node:test';
import { imageFor, observation, places } from '../src/streets/archive/places.ts';
import { findPlaces } from '../src/streets/archive/search.ts';
import { intersectionFaces } from '../src/streets/corner.ts';
import { readStreet, streetLink } from '../src/streets/links.ts';
import { streetImage } from '../src/streets/render.ts';

const base = 'https://example.org/Stuff/subway-tile/';

void test('a dated observation has one home, a source and an independently printable design', () => {
    const images = [];
    const ids = new Set<string>();
    for (const city of ['nyc', 'sf'] as const) {
        const corners = new Set<string>();
        for (const place of places[city]) {
            const key = [place.longitude, place.latitude].join(',');
            assert.ok(!corners.has(key), place.name);
            corners.add(key);
            for (const [i, photo] of place.photos.entries()) {
                const { design, id } = photo;
                assert.ok(!ids.has(id), id);
                ids.add(id);
                assert.equal(observation(city, id)?.place, place);
                assert.equal(design.city, city);
                if (i > 0) assert.ok(Number(place.photos[i - 1].date) < Number(photo.date), id);
                assert.equal(new URL(photo.source).protocol, 'https:');
                if ('license' in photo) images.push(imageFor(photo));
                else assert.equal(new URL(imageFor(photo)).protocol, 'https:');
                assert.deepEqual(readStreet(new URL(streetLink(design, base)).hash), design, id);
                const print = streetImage({ design, wall: false, format: 'svg', width: 1200 })!;
                assert.ok(print.svg, id);
                assert.doesNotMatch(print.svg, /<image|NaN|https:/, id);
            }
        }
    }
    const directory = 'streets/photos/';
    assert.deepEqual(images.sort(), readdirSync(new URL('../public/' + directory, import.meta.url)).map(file => directory + file).sort());
});

void test('former names find the right ends of an alley and distinct blocks stay distinct', () => {
    assert.deepEqual(findPlaces('sf', 'Adler Place'), findPlaces('sf', 'Jack Kerouac'));
    assert.equal(findPlaces('sf', 'Adler Grant')[0].name, 'Jack Kerouac Alley & Grant');
    assert.equal(findPlaces('sf', 'Russian Hill Lombard').length, 2);
    assert.equal(findPlaces('sf', 'Ofarrell and Scott St')[0].photos[0].date, '1952');
    assert.equal(findPlaces('nyc', '61st street 2nd avenue')[0].photos[0].date, 'Summer 1938');
    assert.equal(findPlaces('nyc', 'Cornelia')[0].photos[0].date, 'Undated');
    assert.equal(findPlaces('nyc', 'Adler').length, 0);
});

void test('the two Haight dates preserve the arrows seen from different sides of the corner', () => {
    const [early, late] = findPlaces('sf', 'Haight and Ashbury')[0].photos;
    function plates({ design }: typeof early) {
        assert.ok('second' in design && design.city === 'sf');
        return [design.mount, ...intersectionFaces(design).map(sign => {
            assert.ok(sign.city === 'sf');
            return [sign.name, sign.block, sign.arrow];
        })];
    }
    assert.deepEqual(plates(early), ['cap', ['Ashbury', '600', 'right'], ['Haight', '1500', 'right']]);
    assert.deepEqual(plates(late), ['bands', ['Haight', '1500', 'left'], ['Ashbury', '600', 'right']]);
});
