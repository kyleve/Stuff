import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { InstancedMesh, Mesh, MeshDepthMaterial, MeshLambertMaterial, Raycaster, Texture, Vector3 } from 'three';
import { rear } from '../src/car/dimensions.ts';
import { advance, parked, wheelPlane } from '../src/drive/car.ts';
import { buildings, inside, nearbyBuildings, onDriveway, yard } from '../src/world/buildings.ts';
import { thickets } from '../src/world/brush.ts';
import { bridges, deckAt, railOffset, railRange } from '../src/world/bridges.ts';
import { crops } from '../src/world/crops.ts';
import { localCanopies } from '../src/world/canopies.ts';
import outlines from '../src/world/data/limbs.json' with { type: 'json' };
import { creekStart, locationName } from '../src/world/locations.ts';
import { openWater, waterwayAt } from '../src/world/waterways.ts';
import { culverts, pipeInset } from '../src/world/drainage.ts';
import { terrain } from '../src/world/elevation.ts';
import { fieldRows, fields } from '../src/world/fields.ts';
import { landmarks } from '../src/world/footprints.ts';
import { gardens } from '../src/world/frontGardens.ts';
import { gardenStone } from '../src/world/gardenStone.ts';
import { guardrails, highways } from '../src/world/highways.ts';
import { crossSection } from '../src/world/laneProfile.ts';
import { sideStreets } from '../src/world/turns.ts';
import { alongCurb, margins, onHardSurface, onStreet } from '../src/world/margins.ts';
import { storageSign, trailers } from '../src/world/storageSite.ts';
import { stormDrains } from '../src/world/storm.ts';
import { blocked, cableSag, hydro, lamps, trees } from '../src/world/neighbourhood.ts';
import {
    fromPlaza, grocery, inParkingLot, parishSign, plazaLamp, plazaLot, stationFlag, stationLight, storeLot,
} from '../src/world/parking.ts';
import { ballLights, bleachers, boards, courtLights, courts, diamonds, fieldBenches, parkHuts, swings } from '../src/world/parkGrounds.ts';
import { fromHall, hallLot, parkSign } from '../src/world/recreationSite.ts';
import { keepRight } from '../src/world/refuges.ts';
import { bearing, distance, merges, mix, nearestRoad, nearPavement, offset, segments } from '../src/world/roads.ts';
import { home, laneStart } from '../src/world/starts.ts';
import { flagpole, fromSchool, schoolEquipment, schoolLot, schoolSign } from '../src/world/schoolSite.ts';
import { snowbanks } from '../src/world/snowbanks.ts';
import { tyreTracks } from '../src/world/tracks.ts';
import { skyline } from '../src/world/skyline.ts';
import { aerial, fromWorkshop, pumpSign, rails } from '../src/world/workshopSite.ts';
import { drivingHeight, onWalkway, slabs, walkways } from '../src/world/walkways.ts';

const bytes = await readFile(new URL('../public/elevation.bin', import.meta.url));
const { earth, surface: ground } = await terrain(new Response(bytes));
const elevation = drivingHeight(ground);

void test('the distant survey meets the road terrain on every side of the driving area', async () => {
    const bytes = await readFile(new URL('../public/skyline.bin', import.meta.url));
    const distant = await skyline(new Response(bytes));
    // The outermost complete row of 12 m squares in the metre grid.
    for (const edge of [-1782, 1782]) for (let along = -1782; along <= 1782; along += 12) {
        for (const p of [{ x: edge, z: along }, { x: along, z: edge }]) {
            assert.ok(Math.abs(earth(p) - distant.ground(p)) < 0.5, JSON.stringify(p));
        }
    }
    assert.ok(distant.woods.length > 0);
    for (const p of distant.woods) {
        assert.ok(p.height > 5 && p.coverage > 0 && p.coverage <= 1);
    }
});

void test('Prince of Wales keeps the west field open and the evergreens across the road', () => {
    // One bush on the field edge is visible in the KartaView approach to Russvern.
    // The row of peaks behind it in the surface model has no supporting canopy.
    const west = trees.filter(t => t.z > -265 && t.z < -110 && t.x < -302 && t.x > -339);
    assert.equal(west.length, 0);
    const edge = thickets.filter(p => p.z > -265 && p.z < -110 && p.x < -302 && p.x > -339);
    assert.equal(edge.length, 1);
    assert.ok(distance(edge[0], { x: -302, z: -238 }) < 1 && edge[0].height < 5);
    assert.ok(trees.some(t => t.evergreen && t.z > -165 && t.z < -80 && t.x > -290 && t.x < -235));
    assert.ok(trees.every(t => t.radius > 0 && t.radius <= t.height));
});

void test('the hedge north of Stratton follows the back of the ditch and breaks at the driveway', () => {
    const road = highways.prince;
    for (let s = 1880; s <= 1970; s += 10) {
        const hedge = road.at(s, -25);
        assert.ok(thickets.some(p => p.radius && distance(p, hedge) < 3));
        assert.ok(!thickets.some(p => distance(p, road.at(s, -13)) < 6));
    }
    const entrance = road.at(1855, -25);
    assert.ok(!thickets.some(p => distance(p, entrance) < 5));
});

void test('the detailed canopy replaces the same mapped trees as the camera travels', () => {
    const material = new MeshLambertMaterial();
    const leaf = { material, depth: new MeshDepthMaterial() };
    const canopy = localCanopies(ground, material, leaf, leaf);
    const sites = new Set(outlines.map(([x, z]) => x + ',' + z));
    const detailed = trees.filter(t => sites.has(t.x + ',' + t.z));
    assert.equal(detailed.length, outlines.length);
    assert.ok(detailed.some(t => distance(t, home) < 30));
    let instances = 0, retired = 0, shared = 0;
    assert.equal(canopy.group.children.length, 0);
    for (const p of [home, schoolSign, home]) {
        canopy.follow(p, false);
        assert.equal(retired, instances);
        canopy.group.traverse(mesh => {
            if (!(mesh instanceof InstancedMesh)) return;
            const instance = mesh as InstancedMesh;
            instance.computeBoundingSphere();
            assert.ok(instance.boundingSphere && Number.isFinite(instance.boundingSphere.radius));
            instances++;
            instance.addEventListener('dispose', () => retired++);
            instance.geometry.addEventListener('dispose', () => shared++);
        });
        assert.ok(instances > retired && shared === 0);
        const live = retired;
        canopy.follow(p, false);
        assert.equal(retired, live, 'a stationary car keeps its tree meshes');
        canopy.follow(p, true);
        assert.equal(retired, live, 'bare branches reuse the fitted crown placements');
        canopy.follow(p, false);
        assert.ok(detailed.some(tree => canopy.covers(tree)));
        for (const tree of detailed) {
            if (distance(tree, p) < 100) assert.ok(canopy.covers(tree));
            if (distance(tree, p) > 250) assert.ok(!canopy.covers(tree));
        }
    }
});

void test('plough banks leave access to home, the school and the supermarket', () => {
    const banks = snowbanks(() => 0, new Texture());
    for (const site of [home, schoolSign, grocery]) {
        banks.follow(site);
        let ridge = false;
        banks.group.traverse(object => {
            if (!(object instanceof Mesh)) return;
            const positions = (object as Mesh).geometry.getAttribute('position');
            for (let i = 0; i < positions.count; i++) {
                if (positions.getY(i) <= 0) continue;
                const p = { x: positions.getX(i), z: positions.getZ(i) };
                if (distance(p, site) > 87) continue;
                if (positions.getY(i) > 0.22) ridge = true;
                assert.ok(!onStreet(p, 0) && !onDriveway(p) && !onWalkway(p) && !inParkingLot(p));
            }
        });
        assert.ok(ridge, 'the road still has a ploughed edge near ' + JSON.stringify(site));
    }
});

void test('the wide rear tyres leave separate tracks on the grade with no line across a map jump or thaw', () => {
    const tracks = tyreTracks(elevation);
    const car = parked(home, 'opel');
    tracks.follow(car, true);
    assert.ok(!tracks.mesh.visible);
    Object.assign(car, offset(car, car.heading, 0, 0.38));
    tracks.follow(car, true);
    assert.ok(tracks.mesh.visible);
    const geometry = tracks.mesh.geometry;
    const pos = geometry.getAttribute('position');
    const extent = rear.track / 2 + rear.halfWidth;
    for (const [i, side] of [[0, -extent], [5, extent]]) {
        const p = offset(home, home.heading, side, -rear.z);
        assert.ok(distance(p, { x: pos.getX(i), z: pos.getZ(i) }) < 0.001);
        assert.ok(pos.getY(i) > elevation(p) && pos.getY(i) < elevation(p) + 0.03);
    }
    const next = parked(creekStart.pose, 'opel');
    tracks.follow(next, true);
    assert.equal(geometry.drawRange.count, 0);
    for (let i = 0; i < 800; i++) {
        Object.assign(next, offset(next, next.heading, 0, 0.4));
        tracks.follow(next, true);
    }
    assert.equal(geometry.drawRange.count, geometry.index!.count);
    tracks.follow(next, false);
    assert.ok(!tracks.mesh.visible);
    tracks.follow(next, true);
    assert.equal(geometry.drawRange.count, 0);
});

void test('low brush leaves room for the car at driveways and along the street', () => {
    assert.ok(thickets.some(t => distance(t, home) < 70));
    for (const p of thickets) {
        assert.ok(!nearPavement(p, 1.2));
        assert.ok(!onDriveway(p, 1) && !onWalkway(p) && !inParkingLot(p));
    }
});

void test('the west fields on Prince of Wales change from corn to soy and stop before the shoulder', () => {
    for (const [point, expected] of [[{ x: -361, z: 0 }, 'corn'], [{ x: -339, z: -176 }, 'soy']] as const) {
        const crops = new Set<string>();
        for (const field of fields) {
            for (const { a, b } of fieldRows(field)) {
                if (a.z > point.z || b.z < point.z) continue;
                const p = mix(a, b, (point.z - a.z) / (b.z - a.z));
                if (Math.abs(p.x - point.x) < 1) crops.add(field.crop);
                if (p.x > -383 && p.x < -245) assert.ok(!nearPavement(p, 4));
            }
        }
        assert.deepEqual([...crops], [expected]);
    }
});

void test('harvest replaces the corn west of Prince of Wales with cut stalks and summer restores it', () => {
    const season = { autumn: { value: false }, spring: { value: false } };
    const field = crops({ maize: new Texture(), soy: new Texture() }, () => 0, season);
    function height() {
        field.follow({ x: -361, z: 0 });
        let highest = 0;
        field.group.traverseVisible(object => {
            if (!(object instanceof Mesh)) return;
            const geometry = (object as Mesh).geometry;
            geometry.computeBoundingBox();
            highest = Math.max(highest, geometry.boundingBox!.max.y);
        });
        return highest;
    }
    assert.ok(height() > 2);
    season.autumn.value = true;
    const stubble = height();
    assert.ok(stubble > 0.1 && stubble < 0.5);
    season.autumn.value = false;
    assert.ok(height() > 2);
});

void test('corn rows stop and resume around a clearing', () => {
    const rows = fieldRows({ ...fields[0], crop: 'corn', dx: 1, dz: 0, rings: [
        [[0, -2], [28, -2], [28, 2], [0, 2]],
        [[8, -1], [8, 1], [20, 1], [20, -1]],
    ] });
    const middle = rows.filter(r => r.a.z === 0).map(({ a, b }) => [a.x, b.x]);
    assert.deepEqual(middle, [[0, 8], [20, 28]]);
    assert.ok(rows.some(r => r.a.x === 0 && r.b.x === 28));
});

void test('the high bend, low bend and roadside ditch keep their surveyed elevations', () => {
    // Independent metre samples of the ungraded federal bare-earth model.
    for (const [x, z, metres] of [[5, -9, 90.17], [-59, 167, 92.83], [-18, -185, 89.26], [-14, 74, 90.6], [-7, 75, 89.73]]) {
        assert.ok(Math.abs(elevation({ x, z }) - metres) < 0.1);
    }
    assert.ok(Math.abs(elevation(home) - 90.29) < 0.12);
});

void test('both lanes have a continuous driving surface even where the ground survey drops to a creek bed', () => {
    for (const { a, b, length, heading, road } of segments) {
        for (const side of [-1, 1]) {
            for (let d = 0; d < length; d++) {
                const p = offset(mix(a, b, d / length), heading, side * road.width / 4);
                const plane = wheelPlane({ ...p, heading, vehicle: 'opel' }, elevation);
                assert.ok(plane.y > 85 && plane.y < 106);
                assert.ok(Math.abs(plane.pitch) < 0.09 && Math.abs(plane.roll) < 0.09,
                    road.name + ' near ' + JSON.stringify(p));
            }
        }
    }
});

void test('campers block the car up to the hitch and leave room to drive between the rows', () => {
    assert.ok(blocked(storageSign));
    for (const trailer of trailers) {
        assert.ok(inParkingLot(trailer) && blocked(trailer));
        assert.ok(blocked(yard(trailer, 0, trailer.depth / 2 + 1.12)));
    }
    for (const [x, z] of [[-108, -1245], [-109, -1264], [-110, -1278], [-115, -1293], [-121, -1308]]) {
        assert.ok(inParkingLot({ x, z }) && !blocked({ x, z }));
    }
});

void test('the gravel lane opposite Stratton leads past the bins to the lower arch and the west loop', () => {
    const lanes = [
        [[-62, -1242], [-74, -1243], [-89, -1244.8], [-108, -1245.4], [-132, -1246.1], [-154, -1249.6],
            [-168, -1250.8], [-182, -1251.4], [-198, -1253.8], [-208, -1256.5], [-216, -1260.4], [-227, -1265.9],
            [-235, -1277], [-239, -1295], [-242, -1308], [-251, -1310], [-262, -1306], [-256, -1296], [-235, -1277]],
        [[-227, -1265.9], [-220, -1260], [-216, -1256], [-215, -1250.1], [-217.2, -1245.5], [-216, -1240],
            [-211.7, -1237], [-206.1, -1235.5], [-202, -1231]],
    ];
    for (const path of lanes) {
        const points = path.map(([x, z]) => ({ x, z }));
        for (const [i, b] of points.slice(1).entries()) {
            const a = points[i], length = distance(a, b);
            for (let d = 0; d < length; d += 0.25) {
                const p = mix(a, b, d / length);
                assert.ok(onHardSurface(p) && !blocked(p), 'gravel lane at ' + JSON.stringify(p));
            }
        }
    }
    assert.ok(!onHardSurface({ x: -188, z: -1242 }));
    const { echoSpan, echoEast, echoNorthBin, echoSouthBin } = landmarks;
    assert.ok(ground(echoEast) - ground(echoSpan) > 6);
    assert.ok(blocked(echoNorthBin) && blocked(echoSouthBin) && blocked(echoSpan));
});

void test('both entrances join the gravel yard below Stratton without crossing the bank or a tree', () => {
    const barn = landmarks.strattonBarn;
    const loop = [
        [34, 44.5], [34.9, 34.9], [33, 28], [28, 22], [20, 21], [10, 21],
        [1.5, 24], [-5.45, 30], [-5.4, 40], [-2, 56.5],
    ].map(([x, z]) => yard(barn, x, z));
    for (const end of [loop[0], loop.at(-1)!]) assert.ok(nearPavement(end));
    for (const [i, b] of loop.slice(1).entries()) {
        const a = loop[i], length = distance(a, b);
        for (let s = 0; s < length; s += 0.25) {
            const point = mix(a, b, s / length);
            assert.ok(onHardSurface(point) && !blocked(point));
            const car = wheelPlane({ ...point, heading: bearing(a, b), vehicle: 'opel' }, elevation);
            assert.ok(Math.abs(car.roll) < 0.09 && Math.abs(car.pitch) < 0.13);
        }
    }
    assert.ok(!onHardSurface(yard(barn, 12.5, 36)));
    assert.ok(blocked(barn) && blocked(landmarks.strattonByre));
});

void test('Prince of Wales guardrails close the edge of the embankment and leave both field entrances clear', () => {
    for (const bay of guardrails) {
        for (const p of [bay.a, bay, bay.b]) {
            assert.ok(blocked(p));
            assert.ok(!onStreet(p, 0.75));
        }
    }
    for (const [s, d] of [[1560, -6.32], [1650, -6.32], [2160, 7.6], [2200, -6.12]]) {
        assert.ok(blocked(highways.prince.at(s, d)));
        assert.ok(!blocked(highways.prince.at(s, Math.sign(d) * 4.5)));
    }
    for (const s of [1734, 2076]) assert.ok(!blocked(highways.prince.at(s, -6.3)));
});

void test('both turn lanes at Danbury carry the tyres and a map reset lands in the northbound through lane', () => {
    const road = highways.prince;
    for (const [start, end, right] of [[1090, 1175, 0.2], [1200, 1218, -6.4], [1070, 1252, 3.75]]) {
        for (let s = start; s <= end; s++) {
            const p = road.at(s, right);
            const plane = wheelPlane({ ...p, vehicle: 'opel' }, elevation);
            assert.ok(Math.abs(plane.pitch) < 0.08 && Math.abs(plane.roll) < 0.08);
            assert.ok(!blocked(p));
            for (const edge of [-0.69, 0.69]) assert.ok(onStreet(road.at(s, right + edge), 0));
        }
    }
    for (const s of [992, 1080, 1160, 1212, 1230]) {
        const car = laneStart(nearestRoad(road.at(s)));
        const lane = crossSection(road, s);
        const inner = Math.max(lane.yellowRight, lane.divider);
        assert.ok(distance(car, road.at(s)) > inner + 1.45);
        assert.ok(distance(car, road.at(s)) < lane.whiteRight - 1.45);
    }
    for (const { post, stop } of sideStreets) {
        assert.ok(!onStreet(post, 0.35));
        assert.ok(stop.every(onHardSurface));
    }
});

void test('all seven spans carry the car over a channel that continues on either side', () => {
    const { pose } = creekStart;
    assert.equal(locationName(pose), 'Stevens Creek');
    assert.equal(nearestRoad(pose).road.name, 'Roger Stevens Drive');
    assert.ok(!blocked(pose) && !openWater(pose));
    assert.equal(bridges.filter(b => waterwayAt(b) === 'Stevens Creek').length, 4);
    assert.equal(bridges.filter(b => waterwayAt(b) === 'Taylor Creek').length, 3);
    for (const bridge of bridges) {
        assert.ok(!blocked(bridge));
        assert.equal(deckAt(bridge), ground(bridge));
        assert.ok(ground(bridge) - earth(bridge) > 2);
        for (const side of [-1, 1]) {
            const { start, end } = railRange(bridge, side);
            for (const z of [start - bridge.approach, 0, end + bridge.exit]) {
                assert.ok(blocked(offset(bridge, bridge.heading, railOffset(bridge, side, z), z)));
            }
            const across = side < 0 ? -bridge.left - 2 : bridge.right + 2;
            let width = 0;
            for (let d = -bridge.length / 2; d < bridge.length / 2; d++) {
                const p = offset(bridge, bridge.heading, across, d);
                if (!openWater(p)) continue;
                assert.equal(waterwayAt(p), locationName(bridge));
                assert.ok(blocked(p) && deckAt(p) === undefined);
                width++;
            }
            assert.ok(width >= 4, JSON.stringify(bridge));
        }
    }
});

void test('the paved shoulder keeps its grip across the Roger Stevens bridge', () => {
    const bridge = bridges.find(b => nearestRoad(b).road.name === 'Roger Stevens Drive')!;
    for (let s = -20; s <= 20; s++) {
        const p = offset(bridge, bridge.heading, 5.5, s);
        assert.ok(!blocked(p) && !onWalkway(p));
        assert.ok(deckAt(p) !== undefined && onHardSurface(p));
    }
});

void test('the driveway through the open rail on Fourth Line meets the deck without a step', () => {
    const bridge = bridges.find(b => b.leftInset)!;
    const gate = offset(bridge, bridge.heading, -bridge.left, -13.2);
    const { kerb, front } = buildings.find(h => h.drive && distance(h.drive.kerb, gate) < 6)!.drive!;
    const heading = bearing(kerb, front);
    const at = (s: number) => wheelPlane({ ...offset(kerb, heading, 0, s), heading, vehicle: 'opel' }, elevation);
    let previous = at(0);
    for (let s = 0.02; s < distance(kerb, front) - 2; s += 0.02) {
        const plane = at(s);
        assert.ok(Math.abs(plane.y - previous.y) < 0.01);
        assert.ok(Math.abs(plane.roll - previous.roll) < Math.PI / 180);
        previous = plane;
    }
});

void test('the merging lane over Taylor Creek stays paved and clear to the taper', () => {
    const { points } = merges.find(lane => lane.name === 'Prince of Wales Drive')!;
    for (let i = 1; i < points.length; i++) {
        const a = points[i - 1], b = points[i], heading = bearing(a, b);
        for (let s = 0; s < distance(a, b); s += 0.5) {
            const p = offset(a, heading, 0, s);
            for (const x of [-1.35, 0, 1.35]) {
                const q = offset(p, heading, x);
                assert.ok(nearPavement(q) && !blocked(q) && !onWalkway(q), JSON.stringify(q));
            }
            const plane = wheelPlane({ ...p, heading, vehicle: 'opel' }, elevation);
            assert.ok(Math.abs(plane.pitch) < 0.09 && Math.abs(plane.roll) < 0.09, JSON.stringify(p));
        }
    }
});

void test('open water stays clear of houses, driveway routes, trees and poles', () => {
    for (const p of [...buildings, ...trees, ...hydro, ...lamps]) assert.ok(!openWater(p));
    for (const { drive } of buildings) {
        for (const path of drive?.paths ?? []) {
            for (let i = 1; i < path.length; i++) {
                const a = path[i - 1], b = path[i];
                const length = distance(a, b);
                for (let d = 0; d < length; d++) assert.ok(!openWater(mix(a, b, d / length)));
            }
        }
    }
});

void test('both triangles of every walkway and refuge face the sky', () => {
    for (const { corners, x, z } of slabs) {
        const [a, b, c, d] = corners;
        for (const [p, q] of [[b, c], [c, d]]) {
            const up = (p.z - a.z) * (q.x - a.x) - (p.x - a.x) * (q.z - a.z);
            assert.ok(up > 0, `Inverted or empty slab at ${x}, ${z}`);
        }
    }
});

void test('sidewalks follow the town blocks and the footpath meets the bend on Michelangelo Court', () => {
    const andrew = { x: -425, z: 594 };
    const crossing = { x: -463, z: 587 };
    const path = { x: -201, z: 262 };
    assert.equal(nearestRoad(andrew).road.name, 'Andrew Street');
    assert.ok(onWalkway(andrew) && elevation(andrew) - ground(andrew) > 0.08);
    assert.ok(inParkingLot(crossing) && onWalkway(crossing));
    assert.ok(elevation(crossing) - ground(crossing) < 0.04);
    assert.ok(onWalkway(path) && onWalkway({ x: -117.7, z: 175.4 }));
    assert.ok(!onWalkway(offset(home, home.heading, 3.5)));

    for (const panel of walkways) {
        assert.ok(elevation(panel) > ground(panel));
        for (const p of panel.corners) {
            assert.ok(onWalkway(p) && !nearPavement(p));
            assert.ok(!nearbyBuildings(p).some(h => inside(p, h, 0)));
        }
    }
    for (const p of [...trees, ...hydro, ...lamps]) assert.ok(!onWalkway(p));
});

void test('the curb paving meets the street, but grass separates the school approach from the east walk', () => {
    for (const { edge: [a, b, c, d] } of margins) {
        assert.ok(onWalkway(a) && onWalkway(b));
        assert.ok(nearPavement(c) && nearPavement(d));
        const shoulder = mix(mix(a, b, 0.5), mix(c, d, 0.5), 0.38);
        assert.ok(onHardSurface(shoulder));
    }
    // This was a strip of grass between the pizza shop and the lane.
    const gutter = { x: -417.86, z: 642.08 };
    assert.ok(!nearPavement(gutter) && onHardSurface(gutter));
    assert.ok(!onHardSurface({ x: -542, z: 1209 }));
    for (const p of [...trees, ...hydro, ...lamps, ...thickets]) assert.ok(!alongCurb(p));
});

void test('the street grates and separate covers sit in the pavement and clear of the walk', () => {
    for (const p of stormDrains) {
        assert.ok(onStreet(p, 0) && !blocked(p) && !onWalkway(p));
        if (p.grate) {
            assert.ok(!onWalkway(offset(p, p.heading, 0.31)));
            assert.ok(onWalkway(offset(p, p.heading, 0.47)));
        }
    }
});

void test('the Church Street crown follows the painted centre past the west walk to the school', () => {
    // Samples along the yellow line in the 2024 aerials, in local metres.
    for (const [x, z] of [
        [-380.96, 900.11], [-438.84, 1007.63], [-490.55, 1102.38], [-512.09, 1141.89],
        [-576.3, 1259.05], [-602.23, 1306.41],
    ]) {
        const centre = nearestRoad({ x, z });
        assert.equal(centre.road.name, 'Church Street');
        assert.ok(centre.distance < 0.4);
        for (const across of [-3, 3]) {
            const lane = offset(centre, centre.heading, across);
            assert.ok(!blocked(lane) && !onWalkway(lane));
            const fall = ground(centre) - ground(lane);
            assert.ok(fall > 0.01 && fall < 0.09);
        }
        if (z < 1200) assert.ok(onWalkway(offset(centre, centre.heading, -5)));
    }
});

void test('the short and tall rows on Roger Stevens stay apart and every span clears the road below it', () => {
    const road = highways.roger;
    const rows = hydro.filter(p => distance(p, road.at(300)) < 224);
    const near = (right: number) => rows.filter(p => distance(p, road.at(road.metres(p), right)) < 1.5);
    assert.ok(near(-11).length >= 5 && near(7).length >= 7);
    assert.ok(near(-11).every(p => p.height > 10) && near(7).every(p => p.height < 10));
    for (const post of hydro) {
        assert.ok(!onStreet(post, 0.35) && !lamps.some(l => distance(l, post) < 2));
        const last = post.previous;
        if (!last) continue;
        const span = distance(post, last);
        const sag = cableSag(post, last);
        const lower = post.style === 'distribution' ? 4.2 : 2;
        for (let i = 0; i <= span; i++) {
            const t = i / span;
            const p = mix(last, post, t);
            if (!onStreet(p, 0)) continue;
            const wire = (ground(last) + last.height) * (1 - t) + (ground(post) + post.height) * t;
            assert.ok(wire - lower - 4 * t * (1 - t) * sag > elevation(p) + 4.9);
        }
    }
});

void test('the overhead line on Church Street stays behind the walk and clear of the school entrances', () => {
    const post = hydro.find(p => distance(p, { x: -575, z: 1244 }) < 1);
    assert.ok(post?.light);
    const spans = hydro.filter(p => p.light && nearestRoad(p).road.name === 'Church Street' && p.z > 900 && p.z < 1260);
    assert.equal(spans.length, 7);
    for (const [i, p] of spans.entries()) {
        const road = nearestRoad(p);
        assert.ok(p.x < road.x && road.distance > 5.9);
        assert.ok(!onDriveway(p, 1.2) && !inParkingLot(p));
        assert.ok(!lamps.some(l => distance(p, l) < 2));
        if (i) assert.ok(p.previous && distance(p.previous, spans[i - 1]) < 0.01);
    }
});

void test('the two church spires have solid towers and the parish drive reaches the rear court', () => {
    for (const [x, z, peak] of [[-442.42, 1090.08, 25.82], [-340.71, 764.71, 26.95]]) {
        const tower = buildings.flatMap(h => h.parts ?? []).find(p => distance(p, { x, z }) < 0.5);
        assert.equal(tower?.height, peak);
        assert.ok(blocked({ x, z }));
    }
    const path = [[16, 54], [16, 36], [13, 23], [12, 6], [12, -10], [7, -18]];
    const points = path.map(([x, z]) => yard(landmarks.trinity, x, z));
    for (const [i, end] of points.slice(1).entries()) {
        for (let k = 0; k <= 30; k++) {
            const p = mix(points[i], end, k / 30);
            assert.ok(!blocked(p) && (inParkingLot(p) || nearPavement(p)));
        }
    }
    assert.ok(blocked(parishSign) && !inParkingLot(parishSign));
});

void test('the two workshop gates cross lowered slabs on either side of the fenced grass', () => {
    for (const x of [-9.48, 4.84]) {
        for (let z = 7.91; z < 34; z += 0.5) {
            const p = fromWorkshop(x, z);
            assert.ok(!blocked(p) && (inParkingLot(p) || nearPavement(p)));
            if (onWalkway(p)) assert.ok(elevation(p) - ground(p) < 0.05);
        }
    }
    for (const item of [pumpSign, aerial, ...rails]) {
        assert.ok(blocked(item) && !inParkingLot(item) && !onWalkway(item));
    }
    for (const [x, z] of [[-10.3, 3.95], [-16, 0], [-17.5, -5]]) {
        const p = fromWorkshop(x, z);
        assert.ok(!blocked(p) && inParkingLot(p));
    }
});

void test('each visible culvert crosses a drive and disappears under both banks', () => {
    const pairs = culverts(ground);
    const totals = new Map<string, number>();
    for (const ends of pairs) {
        const [a, b] = ends;
        const middle = mix(a, b, 0.5);
        const street = nearestRoad(middle).road.name;
        totals.set(street, (totals.get(street) ?? 0) + 1);
        assert.ok(onDriveway(middle));
        assert.ok(distance(offset(a, a.heading, 0, distance(a, b)), b) < 0.001);
        assert.ok(Math.abs(a.y - b.y) < distance(a, b) * 0.04);
        for (const p of ends) {
            assert.ok(!onDriveway(p, 0.4) && !nearPavement(p, 1));
            assert.ok(!onWalkway(p) && trees.every(tree => distance(tree, p) > 0.65));
            assert.ok(ground(p) < p.y && ground(p) > p.y - p.radius);
            for (let i = 0; i < 24; i++) {
                const angle = i * Math.PI / 12;
                const back = offset(p, p.heading, p.radius * Math.cos(angle), pipeInset);
                const height = p.y + p.radius * Math.sin(angle);
                assert.ok(ground(back) > height + 0.025, JSON.stringify(back));
            }
        }
    }
    assert.equal(totals.get('Russvern Drive'), 10);
    assert.equal(totals.get('Michelangelo Court'), 35);
});

void test('the court retaining walls stop the car without blocking a garage entrance or covering a pipe', () => {
    const terraces = gardens.find(site => site.walls.length);
    assert.ok(terraces);
    const stone = gardenStone({ rock: new Texture(), rockNormal: new Texture(), concrete: new Texture() }, ground);
    stone.follow(terraces);
    stone.group.updateMatrixWorld();
    for (const site of gardens) {
        for (const wall of site.walls) assert.ok(blocked(wall) && !onDriveway(wall));
        for (let s = 0.5; s < site.length - 2; s += 0.5) {
            for (const side of [-1, 0, 1]) assert.ok(!blocked(offset(site, site.heading, side, s)));
        }
    }
    const mouths = culverts(ground).flat().filter(p => distance(p, terraces) < 8);
    assert.equal(mouths.length, 2);
    for (const p of mouths) {
        for (const side of [-0.9, 0, 0.9]) {
            const eye = offset(p, p.heading, p.radius * side, -2);
            const direction = new Vector3(Math.sin(p.heading), 0, -Math.cos(p.heading));
            const ray = new Raycaster(new Vector3(eye.x, p.y, eye.z), direction, 0, 2);
            assert.equal(ray.intersectObject(stone.group).length, 0);
        }
    }
});

void test('driveway crossings bridge the ditches without tipping the car', () => {
    for (const { drive } of buildings) {
        if (!drive) continue;
        for (const path of drive.paths) {
            for (let i = 1; i < path.length; i++) {
                const a = path[i - 1], b = path[i];
                const length = distance(a, b);
                for (let s = 0; s < length; s += 0.5) {
                    const p = mix(a, b, s / length);
                    if (distance(p, drive.front) < 2) continue;
                    const plane = wheelPlane({ ...p, heading: bearing(a, b), vehicle: 'opel' }, elevation);
                    assert.ok(Math.abs(plane.pitch) < 0.13 && Math.abs(plane.roll) < 0.09, JSON.stringify(p));
                }
            }
        }
    }
});

const surface = { blocked, elevation };
const input = { throttle: true, brake: false, left: false, right: false, handbrake: false };

void test('both entrances at the recreation centre and the ball lot take the GT from Community Way', () => {
    assert.equal(locationName(hallLot.pose), hallLot.name);
    assert.ok(!blocked(hallLot.pose) && inParkingLot(hallLot.pose));
    assert.ok(blocked(parkSign) && !inParkingLot(parkSign));
    for (const path of [
        [[-65, 37.8], [-65, 11.7], [-31, 11.7], [-31, 37]],
        [[-30, 37], [-30, -104]],
        [[103, 47], [120, 48], [120, -36]],
        [[118, 48], [118, 77], [130, 77], [130, 56]],
    ]) {
        const route = path.map(([x, z]) => fromHall(x, z));
        assert.equal(nearestRoad(route[0]).road.name, 'Community Way');
        for (let i = 1; i < route.length; i++) {
            const a = route[i - 1], b = route[i], heading = bearing(a, b);
            for (let s = 0; s < distance(a, b); s += 0.5) {
                const car = parked({ ...offset(a, heading, 0, s), heading }, 'opel');
                advance(car, input, 1 / 60, surface);
                assert.ok(!car.offRoad && car.speed > 0, JSON.stringify(car));
            }
        }
    }
});

void test('park barriers follow each fence and the seats stay clear of floodlights', () => {
    const sites = [schoolEquipment, courts, diamonds];
    for (const line of [...boards, ...sites.flatMap(site => site.fencing)]) {
        for (const t of [0.1, 0.47, 0.91]) assert.ok(blocked(mix(line.a, line.b, t)));
    }
    for (const post of [...courtLights, ...ballLights]) {
        assert.ok(blocked(post));
        for (const seat of [...bleachers, ...fieldBenches]) assert.ok(!inside(post, seat, 0.19));
    }
    for (const body of [...swings, ...parkHuts]) assert.ok(blocked(body));
    for (const site of sites) {
        for (const fixture of [...site.climbers, ...site.hoops]) assert.ok(blocked(fixture));
        for (const goal of site.goals) {
            const at = (z: number) => offset(goal.front, -goal.yaw, 0, -z);
            assert.ok(!blocked(at(1)) && blocked(at(0.65)));
            assert.ok(blocked(at(-goal.depth - 0.65)) && !blocked(at(-goal.depth - 1)));
        }
    }
    assert.ok(!blocked(fromHall(141.1, -30.8)), 'opening between diamonds');
    assert.ok(!blocked(landmarks.picnicShelter), 'aisle between picnic tables');
    assert.ok(blocked(yard(landmarks.picnicShelter, 2.35, 0)));
    assert.ok(!blocked(yard(landmarks.ballStore, -4.2, 3)), 'open bay under the same roof');
});

void test('the north corner lot connects to both roads and lets the GT back out of a space', () => {
    const corner = { x: -453.3, z: 611.4 };
    assert.ok(storeLot.pose.z < corner.z && inParkingLot(storeLot.pose) && !blocked(storeLot.pose));
    for (const [name, from, to] of [
        ['Fourth Line Road', { x: -468.8, z: 593.6 }, { x: -440, z: 568.5 }],
        ['Andrew Street', { x: -429, z: 591.3 }, { x: -445, z: 572.8 }],
    ] as const) {
        assert.equal(nearestRoad(from).road.name, name);
        for (const [a, b] of [[from, to], [to, from]]) {
            const car = parked({ ...a, heading: bearing(a, b) }, 'opel');
            for (let frame = 0; frame < 300 && car.trip < distance(a, b); frame++) {
                advance(car, input, 1 / 60, surface);
                assert.ok(!car.offRoad && !car.impact, name);
            }
            assert.ok(distance(car, b) < 0.35, name);
            assert.equal(inParkingLot(car), b === to);
        }
    }
    const car = parked({ ...storeLot.pose, heading: bearing(storeLot.pose, grocery.pad) }, 'opel');
    for (let frame = 0; frame < 300 && !car.impact; frame++) advance(car, input, 1 / 60, surface);
    assert.ok(car.impact && car.speed === 0);
    const parkedDistance = distance(car, grocery.pad);
    assert.ok(parkedDistance > 1.9 && parkedDistance < 2.6);
    for (let frame = 0; frame < 90; frame++) {
        advance(car, { ...input, throttle: false, brake: true }, 1 / 60, surface);
    }
    assert.ok(car.speed < 0 && distance(car, grocery.pad) > parkedDistance + 2 && !car.offRoad);
});

void test('the apron opposite Andrew connects both surfaces to Fourth Line beside the storefront', () => {
    const site = landmarks.cornerInn;
    assert.ok(blocked(yard(site, 6.7, 4.35)));
    for (const x of [18.3, 36.7]) {
        const kerb = yard(site, x, 14.5), space = yard(site, x, -6.5);
        assert.ok(onWalkway(kerb) && elevation(kerb) - ground(kerb) < 0.05);
        assert.ok(inParkingLot(space));
        const street = yard(site, x, 19.8);
        const car = parked({ ...street, heading: bearing(street, space) }, 'opel');
        for (let i = 0; i < 300 && car.trip < distance(street, space); i++) {
            advance(car, input, 1 / 60, surface);
            assert.ok(!car.offRoad && !car.impact);
        }
        assert.ok(distance(car, space) < 0.45);
    }
});

void test('the raised median separates Roger Stevens traffic and the right turn joins the westbound lane', () => {
    assert.ok(blocked(keepRight));
    const westbound = { x: -459, z: 671.6 };
    const divider = { x: -461, z: 675.44 };
    const refuge = { x: -423.9, z: 658.8 };
    for (const p of [keepRight, divider, refuge]) {
        assert.ok(!onWalkway(p));
        assert.ok(elevation(p) - ground(p) > 0.068);
    }
    const end = nearestRoad(westbound);
    assert.equal(end.road.name, 'Turn Lane');
    assert.ok(distance(end.road.points.at(-1)!, westbound) < 0.1);
    for (const { road, a, b, heading, length } of segments) {
        if (distance(a, divider) > 65 && distance(b, divider) > 65) continue;
        for (let d = 0; d < length; d += 0.4) {
            for (const side of [-1, 1]) for (const tyre of [-0.74, 0.74]) {
                const contact = offset(a, heading, side * road.width / 4 + tyre, d);
                assert.ok(!blocked(contact));
                assert.ok(elevation(contact) - ground(contact) < 0.046);
            }
        }
    }
});

void test('the lumber yard wraps behind the entrance without blocking the lane beside the barn', () => {
    const site = landmarks.lumber;
    for (const z of [-11, -3, 5]) {
        assert.ok(blocked(yard(site, 6, z)));
        assert.ok(!blocked(yard(site, -4, z)));
    }
    const exit = yard(site, 25, 33.6), yardEnd = yard(site, 25, -11);
    assert.equal(nearestRoad(exit).road.name, 'Roger Stevens Drive');
    assert.equal(locationName(yardEnd), 'Perkins Lumber');
    const car = parked({ ...exit, heading: bearing(exit, yardEnd) }, 'opel');
    for (let i = 0; i < 360 && car.trip < distance(exit, yardEnd); i++) {
        advance(car, input, 1 / 60, surface);
        assert.ok(!car.offRoad && !car.impact);
    }
    assert.ok(distance(car, yardEnd) < 0.48);
});

void test('both entrances beside Station 83 are clear of the flag, streetlight and overhead wire supports', () => {
    assert.ok(blocked(stationFlag) && blocked(stationLight) && !inParkingLot(stationLight));
    for (const x of [-15, -9, -3.4, 3.25, 8.8, 35]) {
        const door = yard(landmarks.fireHall, x, 11);
        const road = yard(landmarks.fireHall, x, 27);
        assert.equal(nearestRoad(road).road.name, 'Roger Stevens Drive');
        assert.equal(locationName(door), 'Fire Station 83');
        for (let i = 0; i < 64; i++) {
            const p = mix(door, road, i / 64);
            assert.ok(!blocked(p) && (inParkingLot(p) || nearPavement(p)));
        }
    }
});

void test('the lane across from the library leaves room beside the shop sign and both sets of steps', () => {
    const shop = landmarks.oldGarage;
    assert.ok(blocked(yard(shop, 7.12, 13.61)));
    for (const x of [9.6, 12.5]) {
        const entrance = yard(shop, x, 24.2);
        const end = yard(shop, x, -9.12);
        assert.equal(nearestRoad(entrance).road.name, 'Fourth Line Road');
        for (let i = 0; i <= 80; i++) {
            const p = mix(entrance, end, i / 80);
            assert.ok(!blocked(p) && (inParkingLot(p) || nearPavement(p)));
        }
    }
});

void test('the library forecourt runs from Fourth Line Road to the recessed entrance', () => {
    const site = landmarks.library;
    const entrance = yard(site, -4, 8);
    assert.ok(!blocked(entrance) && inParkingLot(entrance));
    const road = yard(site, 2, 23.5), bay = yard(site, 2, 12.9);
    assert.equal(nearestRoad(road).road.name, 'Fourth Line Road');
    assert.equal(locationName(bay), 'North Gower Library');
    const car = parked({ ...road, heading: bearing(road, bay) }, 'opel');
    for (let frame = 0; frame < 180 && car.trip < distance(road, bay); frame++) {
        advance(car, input, 1 / 60, surface);
        assert.ok(!car.offRoad && !car.impact);
    }
    assert.ok(distance(car, bay) < 0.3);
});

void test('the plaza entrance crosses a lowered sidewalk and passes between the planted islands', () => {
    const entrance = fromPlaza(-16.6, 44);
    assert.equal(nearestRoad(entrance).road.name, 'Church Street');
    assert.equal(locationName(plazaLot.pose), plazaLot.location);
    assert.ok(!inParkingLot(plazaLamp) && blocked(plazaLamp));
    assert.ok(!inParkingLot(fromPlaza(15.9, 25.9)));
    let crossed = false;
    const route = [entrance, plazaLot.pose, fromPlaza(-9.1, 17.2), fromPlaza(5.4, 17.2), fromPlaza(5.4, 28)];
    for (let i = 1; i < route.length; i++) {
        const a = route[i - 1], b = route[i], heading = bearing(a, b);
        for (let d = 0; d < distance(a, b); d += 0.3) {
            const p = offset(a, heading, 0, d);
            if (onWalkway(p)) {
                crossed = true;
                assert.ok(elevation(p) - ground(p) < 0.05);
            }
            for (const side of [-0.93, 0.93]) {
                const tyre = offset(p, heading, side);
                assert.ok(inParkingLot(tyre) || nearPavement(tyre));
                assert.ok(!blocked(tyre));
            }
        }
    }
    assert.ok(crossed);
});

void test('the school loop reaches both Church Street entrances and keeps the grass island clear', () => {
    const north = fromSchool(93, 10), south = fromSchool(17, 56);
    assert.equal(nearestRoad(north).road.name, 'Church Street');
    assert.equal(nearestRoad(south).road.name, 'Church Street');
    assert.ok(inParkingLot(schoolLot.pose) && !blocked(schoolLot.pose));
    assert.ok(!inParkingLot(fromSchool(31, 32)));
    for (const fixture of [schoolSign, flagpole]) assert.ok(blocked(fixture));
    assert.ok(blocked(fromSchool(9.7, 10))); // entrance column
    assert.ok(blocked(fromSchool(49, -0.28))); // fence in front of the play area
    assert.ok(elevation(fromSchool(-18, 28)) > elevation(schoolLot.pose) + 3);

    // The turn passes inside the old rectangular wall of the school.
    const route = [north, schoolLot.pose, fromSchool(24, 10), fromSchool(19, 12), fromSchool(17, 17), south];
    for (let i = 1; i < route.length; i++) {
        const a = route[i - 1], b = route[i], heading = bearing(a, b);
        for (let d = 0; d < distance(a, b); d += 0.4) {
            const p = offset(a, heading, 0, d);
            const plane = wheelPlane({ ...p, heading, vehicle: 'opel' }, elevation);
            assert.ok(Math.abs(plane.pitch) < 0.1 && Math.abs(plane.roll) < 0.07);
            assert.ok(inParkingLot(p) || nearPavement(p));
            for (const reach of [-1.25, 0, 1.25]) assert.ok(!blocked(offset(p, heading, 0, reach)));
        }
    }
});

void test('reversing the heading swaps uphill and downhill without moving a parked GT', () => {
    const input = { throttle: false, brake: false, left: false, right: false, handbrake: false };
    const slope = { blocked, elevation: ({ z }: { z: number }) => 90 - z * 0.065 };
    for (const heading of [0, Math.PI]) {
        const car = parked({ ...home, heading }, 'opel');
        const facing = heading === 0 ? 1 : -1;
        const plane = wheelPlane(car, slope.elevation);
        assert.ok(Math.abs(Math.tan(plane.pitch) - facing * 0.065) < 1e-6);
        assert.ok(Math.abs(plane.roll) < 1e-6);
        advance(car, input, 0.1, slope);
        assert.equal(car.travel, 0);
        car.speed = 10;
        advance(car, input, 0.1, slope);
        const level = parked({ ...home, heading }, 'opel');
        level.speed = 10;
        advance(level, input, 0.1, { ...slope, elevation: () => 90 });
        assert.ok((level.speed - car.speed) * facing > 0.05);
    }
});
