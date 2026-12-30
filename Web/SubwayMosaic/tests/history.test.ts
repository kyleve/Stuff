import assert from 'node:assert/strict';
import { test } from 'node:test';
import { covered, stops, works } from '../src/archive/index.ts';
import { network, type Network } from '../src/archive/network.ts';
import { retired } from '../src/archive/history/places.ts';
import { nearestYear, railway } from '../src/archive/history/railway.ts';
import { today } from '../src/archive/history/sections.ts';
import { transition } from '../src/archive/history/transition.ts';
import { openingStops } from '../src/mosaic/opening.ts';

const present = network(stops, covered);
const at = railway(present);

// Follow the drawn line past bends and platforms that trains now skip.
function neighbors(map: Network, a: string, b: string) {
    const start = map.platforms.get(a), end = map.platforms.get(b);
    if (!start || !end) return false;
    const markers = new Set<object>(map.platforms.values());
    return map.tracks.some(({ path }) => {
        const stops = path.filter(p => markers.has(p));
        return stops.includes(start) && stops.includes(end) && Math.abs(stops.indexOf(end) - stops.indexOf(start)) === 1;
    });
}

void test('the first ride follows the original collection before Lenox and the Bronx join the subway', () => {
    const day = at('opening');
    const route = openingStops.map(name => works.find(w => w.entry.name === name)!.code);
    assert.deepEqual(new Set(day.platforms.keys()), new Set(route));
    for (let i = 1; i < route.length; i++) assert.ok(neighbors(day, route[i - 1], route[i]), route[i]);
    assert.ok(at(1904).platforms.has('302'));
    assert.ok(!at(1904).platforms.has('220'));
    assert.ok(at(1905).platforms.has('220'));
});

void test('the two legs of the H replace the original curves, keeping the 42 St shuttle', () => {
    for (const year of [1917, 1918, 1917]) {
        const map = at(year);
        assert.ok(neighbors(map, '127', '128'));
        assert.ok(neighbors(map, '901', '902'));
        assert.equal(neighbors(map, '632', '901'), year === 1917);
        assert.equal(neighbors(map, '902', '126'), year === 1917);
        assert.equal(neighbors(map, '632', '631'), year === 1918);
        assert.equal(neighbors(map, '126', '127'), year === 1918);
    }
});

void test('a station can close without the line closing, and two open lines can gain a connection', () => {
    assert.ok(!at(1913).platforms.has('M08'));
    assert.ok(at(1914).platforms.has('M08'));
    assert.ok(at(1944).platforms.has('Old City Hall'));
    assert.ok(!at(1945).platforms.has('Old City Hall'));
    assert.ok(neighbors(at(1947), '634', '18 St'));
    assert.ok(neighbors(at(1948), '634', '635'));
    assert.ok(neighbors(at(1953), 'F29', '13Av'));
    assert.ok(at(1953).platforms.has('F27'));
    assert.ok(!neighbors(at(1953), 'F27', 'F29'));
    assert.ok(neighbors(at(1954), 'F27', 'F29'));
    assert.ok(neighbors(at(1958), 'A61', 'H02'));
    assert.ok(neighbors(at(1959), 'A61', 'H01'));
    assert.ok(!at(1975).platforms.has('13Av'));
    assert.ok(neighbors(at(1975), 'F27', 'F29'));
    assert.ok(!neighbors(at(2000), 'B04', 'G20'));
    assert.ok(neighbors(at(2001), 'B04', 'G20'));
    const shuttle = at(2023);
    assert.ok(!neighbors(shuttle, 'B10', 'B08'));
    assert.ok(neighbors(shuttle, 'B08', 'B06'));
    assert.ok(!neighbors(shuttle, 'B04', 'G20'));
    assert.ok(neighbors(at(2024), 'B04', 'G20'));
});

void test('West End still reaches Coney Island while the three other approaches reopen in stages', () => {
    for (const year of [2000, 2001, 2002, 2003, 2004, 2005]) {
        const map = at(year);
        assert.ok(neighbors(map, 'B23', 'D43'));
        assert.equal(neighbors(map, 'N10', 'D43'), year < 2001 || year >= 2005);
        assert.equal(neighbors(map, 'D42', 'D43'), year < 2002 || year >= 2004);
        assert.equal(map.platforms.has('F39'), year < 2002 || year >= 2004);
    }
});

void test('reopenings work in reverse, including South Ferry and Cortlandt', () => {
    for (const year of [2018, 2017, 2016, 2013, 2012, 2011, 2008, 2002, 2001, 2000]) {
        const map = at(year);
        assert.equal(map.platforms.has('138'), year === 2000 || year === 2018);
        assert.equal(map.platforms.has('139'), year !== 2001);
        assert.equal(map.platforms.has('E01'), year !== 2001);
        assert.ok(neighbors(map, 'A34', 'A36'));
        assert.equal(map.platforms.has('142'), year === 2011 || year >= 2017);
        assert.equal(map.platforms.has('South Ferry (loop)'), [2000, 2002, 2008, 2013, 2016].includes(year));
    }
});

void test('a search can jump to a matching subway year on either side of an interruption', () => {
    const all = stops.concat(retired);
    const station = (code: string) => all.filter(s => s.gtfs === code);
    assert.equal(nearestYear(station('Fair'), today), 1939);
    assert.equal(nearestYear(station('BronxPark'), 1904), 1905);
    assert.equal(nearestYear(station('138'), 2002), 2000);
    assert.equal(nearestYear(station('138'), 2016), 2018);
    assert.equal(nearestYear([], 1950), undefined);
});

void test('Myrtle reconstruction breaks the connection but keeps the outer shuttle', () => {
    for (const year of [2016, 2017, 2018, 2017, 2016]) {
        const map = at(year);
        assert.equal(map.platforms.has('M09'), year !== 2017);
        assert.equal(neighbors(map, 'M11', 'M10'), year !== 2017);
        assert.ok(neighbors(map, 'M08', 'M06'));
    }
});

void test('skipping a shutdown leaves the reopened tunnel at full opacity', () => {
    const before = at(2012), after = at(2014);
    const court = before.platforms.get('R28')!, whitehall = before.platforms.get('R27')!;
    const tunnel = before.tracks.find(t => t.path.includes(court) && t.path.includes(whitehall))!;
    assert.ok(tunnel);
    assert.ok(!neighbors(at(2013), 'R27', 'R28'));
    assert.ok(neighbors(after, 'R27', 'R28'));
    assert.ok(!transition(before, after, 0)(90)!.tracks.has(tunnel));
});

void test('every indexed platform is reachable in some year and the latest map restores current service', () => {
    const seen = new Set<Network['tracks'][number]>();
    const reached = new Set<string>();
    for (let year = 1904; year < today; year++) {
        const { platforms, tracks } = at(year);
        for (const code of platforms.keys()) reached.add(code);
        const served = new Set<object>(platforms.values());
        for (const track of tracks) {
            // A track may end at a junction after its platform closes
            // (Myrtle Av in 1956). A passenger dead end needs a live stop.
            for (const tip of [track.path[0], track.path.at(-1)!]) {
                assert.ok(served.has(tip) || tracks.some(t => t !== track && t.path.includes(tip)),
                    `${year} · ${track.route} ends without a stop`);
            }
            if (seen.has(track)) continue;
            seen.add(track);
            for (const { diagram, geographic } of track.path) {
                assert.ok([diagram.x, diagram.y, geographic.x, geographic.y].every(Number.isFinite), String(year));
            }
        }
    }
    assert.deepEqual(reached, new Set(stops.concat(retired).map(s => s.gtfs)));
    const active = new Set(stops.filter(s => !s.closed).map(s => s.gtfs));
    assert.deepEqual(new Set(at(today - 1).platforms.keys()), active);
    assert.strictEqual(at(today), present);
});

void test('reversing while a branch appears preserves the opacity of its rails and stop', () => {
    const before = at(1938), fair = at(1939);
    const station = fair.platforms.get('Fair')!;
    const branch = fair.tracks.find(t => t.path.includes(station))!;
    const forward = transition(before, fair, 0);
    const part = forward(95)!;
    const alpha = part.tracks.get(branch)!;
    assert.ok(alpha > 0 && alpha < 1);
    assert.equal(part.platforms.get(station), alpha);
    const reverse = transition(fair, before, 95, part);
    assert.equal(reverse(95)!.tracks.get(branch), alpha);
    assert.ok(reverse(150)!.platforms.get(station)! < alpha);
    assert.equal(reverse(1000), undefined);
});
