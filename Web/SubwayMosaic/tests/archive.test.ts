import assert from 'node:assert/strict';
import { test } from 'node:test';
import { catalog, series } from '../src/editor/catalog.ts';
import { inventory } from '../src/archive/inventory.ts';
import { lines } from '../src/archive/paths.ts';
import { atStop, coverage, featured, platforms, stationIndex, stops, works } from '../src/archive/index.ts';
import { comparisonPhoto } from '../src/archive/photos.ts';
import { selectDesigns } from '../src/archive/designs.ts';
import { openingStops } from '../src/mosaic/opening.ts';

const findStops = stationIndex(stops);

void test('the gallery combines the platform’s current name and service with features of each design', () => {
    function matches(query: string, route: string, feature = '') {
        const { choices } = selectDesigns({ family: 'mosaic', query, route, feature, mode: '3d', lettering: '' });
        return choices.map(({ entry }) => entry.name);
    }
    assert.deepEqual(matches('59th Street Columbus', '1', 'paired'), ['Columbus Circle · Faience']);
    assert.deepEqual(matches('High St', 'A', 'paired'), []);
    assert.deepEqual(matches('59 St Faience', ''), ['Columbus Circle · Faience']);
    assert.ok(!matches('Avenue M', '').includes('7 Av'));
    assert.deepEqual(matches('Columbus Circle', 'D'), ['Columbus Circle · Original 59', 'Columbus Circle · Inlaid 59']);
    assert.deepEqual(matches('Canal St', 'R'), ['Canal St']);
    assert.deepEqual(matches('Canal St', 'N'), ['Canal St · Manhattan Bridge']);
    assert.ok(matches('Prince', 'W', 'wide').includes('Prince St · Bench'));
    assert.ok(matches('Prince', 'R', 'plaque').includes('Prince St'));
    const arrows = matches('Steinway', 'M', 'arrows');
    assert.ok(arrows.includes('Steinway St · Broadway right'));
    assert.ok(!arrows.includes('Steinway St · Name tablet'));
    assert.ok(matches('DeKalb', 'L', 'arrows').includes('DeKalb Av · Stanhope St exit'));
    const artwork = matches('Museum', 'C', 'art');
    assert.ok(artwork.includes('81 St – Museum of Natural History'));
    assert.ok(artwork.includes('81 St · Lizard'));
    assert.deepEqual(matches('Prince St', 'R', 'art'), ['Prince St · Bench']);
});

void test('the map reaches all active platform groups and counts multi-level stations only once', () => {
    assert.equal(inventory.length, 475);
    assert.equal(new Set(inventory.map(s => s.complex)).size, 424);
    assert.equal(new Set(inventory.map(s => s.id)).size, 472);
    assert.equal(new Set(stops.map(s => s.gtfs)).size, stops.length);
    assert.deepEqual(new Set(lines.flatMap(line => line.stops)), new Set(inventory.map(s => s.gtfs)));
    for (const s of inventory) {
        assert.ok(s.year >= 1885 && s.year <= 2017, s.name);
        assert.ok(s.routes.every(route => lines.some(line => line.routes.includes(route) && line.stops.includes(s.gtfs))), s.gtfs);
    }
    const missing = findStops({ status: 'Still to model' });
    assert.equal(new Set(missing.map(s => s.id)).size + coverage.modeled, coverage.total);
    assert.ok(missing.every(s => !s.closed && !atStop(s, {}).length));
});

void test('Canal Street keeps separate complexes and a single station type limits both stops and designs', () => {
    const canal = findStops({ query: 'Canal St' });
    assert.equal(canal.length, 6);
    const broadway = canal.find(s => s.gtfs === 'R23')!;
    assert.deepEqual(new Set(platforms(broadway).map(s => s.gtfs)), new Set(['R23', 'Q01', '639', 'M20']));
    for (const status of ['Mosaics', 'Modern signs']) {
        const rows = findStops({ status });
        const expected = works.filter(work => (work.entry.family === 'mosaic') === (status === 'Mosaics'));
        assert.deepEqual(new Set(rows.map(s => s.gtfs)), new Set(expected.map(work => work.code)));
        const entries = rows.flatMap(stop => atStop(stop, { status }));
        assert.deepEqual(new Set(entries), new Set(expected));
    }
});

void test('every real subway example has a place and its own photo when sourced', () => {
    const subway = catalog.filter(e => ['mosaic', 'station', 'wayfinding'].includes(e.family) && e.name !== 'Coney Island (concept)');
    assert.deepEqual(works.map(w => w.entry.id), subway.map(e => e.id));
    for (const { entry, code } of works) {
        assert.ok(stops.some(stop => stop.gtfs === code), entry.name);
        if (entry.source) assert.match(comparisonPhoto(entry) ?? '', /^https:\/\//, entry.name);
    }
    const original = works.filter(w => w.entry.family === 'mosaic' && openingStops.includes(w.entry.name));
    assert.equal(new Set(original.map(w => w.code)).size, 28);
    for (const work of original) assert.equal(stops.find(s => s.gtfs === work.code)?.year, 1904, work.entry.name);
});

void test('route collections reach the same examples in the library and the archive, including alternate installations', () => {
    for (const group of series) {
        if (!group.sequence) continue;
        assert.ok(featured.includes(group.name));
        const filters = { status: group.name };
        const works = findStops(filters).flatMap(stop => atStop(stop, filters));
        assert.deepEqual(works.map(work => work.entry.name).sort(), [...group.sequence].sort(), group.name);
    }
    // The G also runs on the Culver Line. This collection covers
    // the original Crosstown platforms from Court Square to Fulton.
    assert.deepEqual(findStops({ status: 'Crosstown Line' }), findStops({ line: 'Crosstown' }));
    const filters = { status: 'Canarsie Line', query: 'Lorimer' };
    const [lorimer] = findStops(filters);
    assert.equal(lorimer.gtfs, 'L10');
    assert.deepEqual(atStop(lorimer, filters).map(work => work.entry.name), ['Lorimer St', 'Lorimer St · Crosstown transfer']);
});

void test('station names precede descriptive hits and open a modeled platform when available', () => {
    const high = findStops({ query: 'High Street' });
    assert.equal(high[0].gtfs, 'A40');
    assert.ok(high.some(stop => stop.gtfs === 'A27')); // 42 St · High inlay
    const wall = findStops({ query: 'Wall St' });
    assert.deepEqual(wall.slice(0, 2).map(stop => stop.gtfs), ['419', '230']);
    assert.ok(wall.some(stop => stop.gtfs === 'A31')); // 14 St · White wall
    assert.equal(findStops({ query: 'Wall St', route: '2' })[0].gtfs, '230');
    assert.deepEqual(findStops({ query: 'Jay Street' }).map(stop => stop.gtfs), ['A41', 'R29']);
    assert.deepEqual(findStops({ query: 'Woodhaven Boulevard' }), findStops({ query: 'Woodhaven Blvd' }));
});

void test('filters use stop service, platform dates and the same design for both era and designer', () => {
    assert.equal(findStops({ status: 'Closed' }).length, 5);
    const result = findStops({ query: '72nd Street', borough: 'Manhattan', route: '3', year: '1904', designer: 'Heins & LaFarge' });
    assert.deepEqual(result.map(s => s.gtfs), ['123']);
    assert.equal(atStop(result[0], { era: 'Early IRT' }).length, 2);
    // Both 7 Av and 179 St use a small track marker. Only the latter
    // belongs to the later installation.
    const later = findStops({ status: 'Queens Boulevard', era: 'Later tilework', designer: 'Unattributed' });
    assert.deepEqual(later.map(stop => stop.gtfs).sort(), ['F01', 'F12']);
    assert.ok(findStops({ era: 'Independent Subway', designer: 'Squire Vickers' }).some(stop => stop.gtfs === 'D14'));
    assert.deepEqual(findStops({ query: '72', era: 'Modern signs', designer: 'Heins & LaFarge' }), []);
    assert.deepEqual(findStops({ query: '79 St', route: '3' }), []);
    assert.deepEqual(findStops({ query: 'Times Square', era: 'Early IRT' }).map(s => s.gtfs), ['902']);
    assert.deepEqual(findStops({ query: '137th Street' }).map(s => s.name), ['137 St-City College']);
    assert.ok(!findStops({ query: '92nd Street' }).some(s => s.gtfs === 'G11'));
    assert.ok(!findStops({ query: 'Brooklyn' }).some(s => s.gtfs === 'G15'));
    assert.ok(catalog.some(card => card.stop === 'G15' && card.terms.includes('brooklyn')));
    assert.ok(findStops({ query: '200th Street' }).some(s => s.name === 'Dyckman St'));
    assert.ok(findStops({ query: '7 Av 53 St' }).some(s => s.gtfs === 'D14'));
    assert.ok(findStops({ query: 'Jackson Heigh' }).some(s => s.gtfs === 'G14'));
    assert.ok(findStops({ query: 'Jackson Heights' }).some(s => s.gtfs === 'G14'));
    assert.ok(findStops({ query: '5th Avenue' }).some(s => s.gtfs === 'F12'));
    assert.equal(findStops({ query: 'Columbus Circle', line: 'Broadway - 7Av' }).length, 1);
});
