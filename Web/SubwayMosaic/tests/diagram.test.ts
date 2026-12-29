import assert from 'node:assert/strict';
import { test } from 'node:test';
import { corners, diagram, lane, type Point } from '../src/archive/diagram.ts';
import { covered, stops } from '../src/archive/index.ts';
import { coast, positionAt } from '../src/archive/landscape.ts';
import { distance } from '../src/archive/geometry.ts';
import { blend, fitViews, follow, toScreen } from '../src/archive/projection.ts';
import { network, pitch } from '../src/archive/network.ts';
import { lines } from '../src/archive/paths.ts';
import { traces } from '../src/archive/traces.ts';
import { accessMark, platformAccess } from '../src/archive/access.ts';

const { platforms, tracks, groups, bullets } = network(stops, covered);

void test('access on a shared map caption distinguishes the accessible platform from its neighbors', () => {
    assert.equal(platformAccess('Q01'), '');
    assert.equal(platformAccess('639'), 'Accessible');
    assert.deepEqual(accessMark('Q01'), { platform: '639', note: '6 only' });
    assert.equal(accessMark('635')!.note, 'L N Q R W');
    assert.equal(accessMark('R15')!.note, 'Uptown only');
});

void test('each service stays on its own ribbon through both projections, including express skips', () => {
    const edges = new Set<string>();
    assert.deepEqual(new Set(diagram.keys()), new Set(stops.map(s => s.gtfs)));
    for (const { routes, stops } of lines) {
        for (let i = 1; i < stops.length; i++) {
            const from = stops[i - 1], to = stops[i];
            edges.add(from + '-' + to);
            for (const route of routes) {
                const a = lane(diagram.get(from)!, route), b = lane(diagram.get(to)!, route);
                const points = [a, ...corners(from, to, route), b];
                for (let j = 1; j < points.length; j++) {
                    const dx = Math.abs(points[j].x - points[j - 1].x), dy = Math.abs(points[j].y - points[j - 1].y);
                    assert.ok(Math.min(dx, dy, Math.abs(dx - dy)) < .001, from + ' to ' + to);
                }
            }
        }
    }
    for (const id of Object.keys(traces)) assert.ok(edges.has(id), id);
    for (const { path, route } of tracks) {
        for (const { diagram, geographic } of path) {
            assert.ok([diagram.x, diagram.y, geographic.x, geographic.y].every(Number.isFinite), route);
        }
    }
    for (const { route, stop } of bullets) {
        const point = lane(stop.tracks, route);
        const ends = tracks.filter(t => t.route[0] === route[0] && (t.path[0] === point || t.path.at(-1) === point));
        assert.equal(ends.length, 1, stop.station.name + ' · ' + route);
    }
    const canal = groups.find(({ group }) => group.includes(platforms.get('639')!))!;
    const symbols = new Set(canal.links.flatMap(({ a, b }) => [a, b]));
    const lexington = platforms.get('639')!.tracks;
    assert.ok(tracks.some(t => t.route === '4' && t.path.includes(lexington['4'])));
    assert.ok(symbols.has(lexington['6']) && !symbols.has(lexington['4']) && !symbols.has(lexington['5']));
    assert.ok(symbols.has(platforms.get('Q01')!.tracks.N));
    assert.ok(!symbols.has(platforms.get('A34')!.tracks.A));
});

function inside(p: Point, ring: Point[]) {
    let crosses = false;
    for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
        const a = ring[i], b = ring[j];
        if ((a.y > p.y) !== (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) {
            crosses = !crosses;
        }
    }
    return crosses;
}

void test('the paired shorelines keep stations on land as the boroughs change shape', () => {
    for (const mix of [0, .25, .5, .75, 1]) {
        const islands = coast.map(ring => ring.map(p => positionAt(p, mix)));
        for (const stop of platforms.values()) {
            const p = positionAt(stop, mix);
            assert.equal(islands.filter(r => inside(p, r)).length % 2, 1, stop.station.gtfs + ' at ' + mix);
        }
    }
});

void test('stacked platforms have distinct service symbols, with the camera centered on stopping trains', () => {
    const markers = [...platforms.values()].flatMap(p => p.stopping.map(route => p.tracks[route]));
    for (const layout of ['diagram', 'geographic'] as const) {
        let closest = Infinity;
        for (let i = 0; i < markers.length; i++) {
            const a = markers[i][layout];
            for (let j = i + 1; j < markers.length; j++) {
                const b = markers[j][layout];
                if (Math.abs(a.x - b.x) < closest) closest = Math.min(closest, distance(a, b));
            }
        }
        assert.ok(closest >= pitch[layout] - .002, layout);
    }
    const canal = platforms.get('639')!;
    for (const mix of [0, .5, 1]) {
        assert.deepEqual(positionAt(canal, mix), positionAt(canal.tracks['6'], mix));
    }
});

void test('switching layouts holds the station under the same pixel even after a gesture partway through', () => {
    const size = { width: 390, height: 240 };
    const city = fitViews([...platforms.values()], size.width, size.height);
    const anchor = platforms.get('125')!;
    const point = positionAt(anchor, .32);
    const view = { center: { x: point.x - 5, y: point.y + 2 }, scale: 9 };
    const target = toScreen(point, { ...size, ...view });
    const views = follow(view, anchor, .32, city);
    assert.ok(views !== 'city');
    for (const mix of [.32, .8, 1, .4, 0]) {
        const p = toScreen(positionAt(anchor, mix), { ...size, ...blend(views, mix) });
        assert.ok(distance(p, target) < .001, String(mix));
    }
});

void test('a drag at minimum zoom keeps the whole city in both layouts', () => {
    const city = fitViews([...platforms.values()], 390, 240);
    const terminus = platforms.get('H11')!;
    for (const mix of [0, .32, 1]) {
        const { center, scale } = blend(city, mix);
        const moved = { center: { x: center.x - 14, y: center.y + 20 }, scale };
        assert.equal(follow(moved, terminus, mix, city), 'city');
    }
});
