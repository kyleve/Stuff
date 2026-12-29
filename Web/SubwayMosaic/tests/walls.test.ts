import assert from 'node:assert/strict';
import { test } from 'node:test';
import { captionStrip } from '../src/mosaic/caption.ts';
import { colorsFor, initial, type Design } from '../src/mosaic/design.ts';
import { compose, framing, type Tile, type View } from '../src/mosaic/layout.ts';
import { editableLink, readDesign } from '../src/mosaic/links.ts';
import { grout } from '../src/mosaic/raster.ts';
import { render } from '../src/mosaic/render.ts';
import { stations } from '../src/mosaic/stations.ts';
import { svg } from '../src/mosaic/svg.ts';
import { backgroundFor, backgrounds, hasFullPlatform, type Background } from '../src/mosaic/walls/catalog.ts';
import { wooden } from '../src/mosaic/walls/geometry.ts';
import { overheadShade } from '../src/mosaic/walls/platform-depth.ts';
import { indWalls } from '../src/mosaic/walls/ind-catalog.ts';
import { rectangle } from '../src/rendering/geometry.ts';
import { devices } from '../src/rendering/size.ts';

const choices = Object.keys(backgrounds) as Background[];
const url = 'https://example.test/Stuff/subway-tile/';

function surrounds(outer: View, inner: View) {
    return outer.x <= inner.x && outer.y <= inner.y &&
        outer.x + outer.width >= inner.x + inner.width - 1e-6 &&
        outer.y + outer.height >= inner.y + inner.height - 1e-6;
}

void test('every photo-based mosaic opens with a matching wall', () => {
    for (const { design, name, source } of stations) {
        if (source) assert.notEqual(backgroundFor(design), 'plain', name);
    }
});

void test('station examples cover every wall and keep the full composition in every preview and wallpaper', () => {
    for (const id of choices) {
        const preset = stations.find(({ design }) => backgroundFor(design) === id && design.tablet !== 'panel');
        assert.ok(preset, id);
        if (id !== 'plain') assert.match(backgrounds[id].photo, /^https:\/\//);
        const mosaic = compose(preset.design, { wallpaper: devices.phone });
        assert.ok(surrounds(mosaic.wallArea, mosaic.bounds), id);
        for (const mode of ['wide', 'studio', 'compact', undefined] as const) {
            assert.ok(surrounds(framing(mosaic, true, mode), mosaic.wallArea), id);
        }
        const wall = mosaic.tiles.filter(t => t.material === 'wall');
        // Several Eighth Avenue walls consist entirely of neutral glazes.
        assert.ok(wall.length, id);
        assert.ok(wall.every(t => t.shape.length >= 3 && Number.isFinite(t.x + t.y + t.elevation) && t.rgb.every(Number.isFinite)), id);
    }
});

void test('cropping out a stairway leaves its shadow in place on the glass', () => {
    const station = stations.find(({ design }) => design.background === 'woodhavenLanding')!;
    const mosaic = compose(station.design);
    const whole = overheadShade(mosaic, { x: -20, y: 1, columns: 440, pitch: 2 });
    const detail = overheadShade(mosaic, { x: 0, y: 1, columns: 180, pitch: 2 });
    assert.ok(whole && detail);
    // Compare the same wall coordinates, including beneath the
    // support where the sloping edge of the stairs changes height.
    for (let col = 0; col < 180; col++) assert.equal(detail(col, 1), whole(col + 40, 1));
    assert.ok(detail(1, 1) < detail(1, mosaic.height));
});

void test('a beam outside a narrow column still shades the top of a tall crop', () => {
    const scene = { overhangs: [{
        shape: rectangle(0, -1, 1, 6), shadow: { kind: 'soffit' as const, reach: 3 },
    }] };
    const full = overheadShade(scene, { x: -1, y: -6, columns: 44, pitch: 2 })!;
    const column = overheadShade(scene, { x: 10, y: -6, columns: 10, pitch: 2 })!;
    assert.ok(full(22, -6) < 1);
    for (let i = 0; i < 10; i++) assert.equal(column(i, -6), full(i + 22, -6));
});

void test('a tilted upright casts its shadow from the near edge at each height', () => {
    // The left edge moves from x = 2 at the top to x = 8 at the foot.
    // At y = 6 the first shaded half unit belongs beside x = 6.5.
    const shade = overheadShade({ overhangs: [{
        shape: [[2, 0], [3, 0], [9, 8], [8, 8]], shadow: { kind: 'upright', reach: 1 },
    }] }, { x: 0, y: 0, columns: 20, pitch: 2 })!;
    assert.ok(shade(12, 6) < 1);
    assert.equal(shade(3, 6), 1);
    assert.equal(shade(6, 2), shade(12, 6));
});

void test('the channel and vaulted ceiling can both shade the top of a tablet', () => {
    const { design } = stations.find(station => station.design.background === 'willoughbyShadow')!;
    const mosaic = compose(design);
    const across = Math.round(mosaic.width);
    const top = -mosaic.inset;
    const view = { x: 0, y: top, columns: 2 * across, pitch: 2 };
    const shade = overheadShade(mosaic, view)!;
    for (const kind of ['rail', 'soffit']) {
        const overhangs = mosaic.overhangs.filter(o => o.shadow.kind === kind);
        const alone = overheadShade({ ...mosaic, overhangs }, view)!;
        assert.ok(shade(across, top) < alone(across, top));
    }
    // The edges of a rendered section need the same penumbra as
    // the full image, even with both obstructions outside that section.
    const wide = compose(design, { exact: { width: 4096, height: 512 } });
    const detail = overheadShade(wide, { ...view, x: across / 2, columns: 80 })!;
    for (let i = 0; i < 80; i++) {
        assert.equal(shade(across + i, top), detail(i, top));
    }
});

void test('zero wall margin keeps the exit frame and nearby fittings in view', () => {
    for (const id of ['woodhavenLanding', 'courtAvenue', 'courtRoad', 'courtRoadRight']) {
        const { design } = stations.find(station => station.design.background === id)!;
        const mosaic = compose(design, { margin: 0 });
        const frame = framing(mosaic, true);
        const rim = (id === 'woodhavenLanding' ? .5 : .155) * mosaic.wallTile.width;
        assert.ok(frame.x <= -rim && frame.x + frame.width >= mosaic.width + rim, id);
    }
    for (const background of ['woodhavenLanding', 'steinwayManhattan'] as const) {
        const narrow = compose({ ...initial, style: 'ind', tablet: 'indCaption', text: 'I', background }, { margin: 0 });
        const frame = framing(narrow, true);
        const fittings = narrow.tiles.filter(tile => tile.wallSurface === 'plaster' && tile.y > narrow.height);
        assert.ok(fittings.length, background);
        for (const tile of fittings) {
            assert.ok(tile.shape.every(([x, y]) => x >= frame.x && x <= frame.x + frame.width &&
                y >= frame.y && y <= frame.y + frame.height), background);
        }
    }
});

void test('the two Jamaica views frame the same flight after a caption edit', () => {
    const close = stations.find(s => s.design.background === 'steinwayJamaica')!.design;
    const wide = stations.find(s => s.design.background === 'steinwayStairwell')!.design;
    const edit = { text: 'I', motif: 'monarch', directions: [{ text: 'QUEENS PLAZA', arrow: 'left' }] } satisfies Partial<Design>;
    const narrow = compose({ ...close, ...edit }, { margin: 0 });
    const room = compose({ ...wide, ...edit }, { margin: 0 });
    const frame = framing(room, true);
    assert.ok(surrounds(frame, framing(narrow, true)));
    assert.equal(svg(narrow, framing(narrow, false), false), svg(room, framing(room, false), false));
    const rails = (m: typeof room) => m.overhangs.filter(o => o.shadow.kind === 'rail');
    const bars = rails(room);
    assert.ok(bars.length);
    const head = Math.min(...bars.flatMap(o => o.shape.map(([, y]) => y)));
    assert.ok(head > narrow.wallArea.y + narrow.wallArea.height && head < frame.y + frame.height);
    // Opening up the close view should reveal the very same handrail.
    const expanded = compose({ ...close, ...edit }, { margin: 24 });
    assert.deepEqual(rails(expanded), bars);
    const firstBeam = (m: typeof room) => m.overhangs.find(o => o.shadow.kind === 'soffit' &&
        o.shape.some(([x]) => x > 0 && x < room.width));
    const beam = firstBeam(room);
    assert.ok(beam);
    assert.deepEqual(firstBeam(expanded), beam);
});

void test('the wide ramp keeps the handrail and its shadow below added artwork at zero margin', () => {
    for (const id of ['courtRamp', 'courtRampAcross']) {
        const { design } = stations.find(station => station.design.background === id)!;
        const mosaic = compose({
            ...design, text: 'I', motif: 'monarch', directions: [{ text: 'QUEENS PLAZA', arrow: 'left' }],
        }, { margin: 0 });
        const view = framing(mosaic, true);
        const rails = mosaic.overhangs.filter(item => item.shadow.kind === 'rail');
        assert.ok(rails.length);
        for (const { shape, shadow } of rails) {
            assert.ok(shadow.kind === 'rail');
            for (const [, y] of shape) {
                assert.ok(y > mosaic.bounds.y + mosaic.bounds.height);
                assert.ok(y + shadow.drop < view.y + view.height);
            }
        }
    }
});

void test('changing the export width never makes a continuing rail cast an end shadow', () => {
    const { design } = stations.find(station => station.design.background === 'courtRamp')!;
    // These crops have the same vertical scale. One ends just before
    // a socket and the other includes the next section of the railing.
    function profile(width: number) {
        const mosaic = compose(design, { margin: 1, exact: { width, height: 1000 } });
        const view = framing(mosaic, true);
        const shade = overheadShade(mosaic, { ...view, columns: width, pitch: width / view.width });
        assert.ok(shade);
        const col = (width - 2470) / 2;
        return Array.from({ length: 1000 }, (_, row) => shade(col, view.y + (row + .5) * view.height / 1000));
    }
    assert.deepEqual(profile(2470), profile(2900));
});

void test('the pillar and steelwork stay fixed when the wallpaper reveals more platform', () => {
    const design = stations.find(s => s.design.background === 'bushwickPier')!.design;
    const original = compose(design);
    const steel = (mosaic: typeof original) => mosaic.tiles.filter(tile =>
        tile.material === 'wall' && tile.elevation > 1 && tile.shape.some(([, y]) => Math.abs(y) <= original.height));
    const pieces = steel(original);
    assert.ok(pieces.length);
    for (const frame of [{ wallpaper: devices.phone }, { margin: 6 }]) {
        assert.deepEqual(steel(compose(design, frame)), pieces);
    }
});

void test('a short sign leaves room for the bench and directory below an edited exit', () => {
    const design: Design = { ...initial, style: 'ind', tablet: 'indCrosstownCaption', text: 'I', background: 'greenpointBench' };
    const extras: Design = { ...design, motif: 'monarch', directions: [
        { text: 'QUEENS PLAZA', arrow: 'left' }, { text: 'NEW YORK', arrow: 'right' },
    ] };
    const directory: Design = { ...design, background: 'clintonDirectory' };
    const nearby: Design = { ...extras, tablet: 'indTightBrick', line2: 'UPTOWN', background: 'concourseBench' };
    for (const edit of [design, extras, directory, { ...extras, background: directory.background }, nearby]) {
        const sign = compose(edit, { margin: 0 });
        const frame = framing(sign, true);
        // Include the feet, which project past the curb in a close view.
        const boards = (mosaic: typeof sign) => mosaic.tiles.filter(t => wooden(t.wallSurface));
        const furniture = (mosaic: typeof sign) => [
            ...boards(mosaic),
            ...mosaic.overhangs.filter(o => o.shadow.kind === 'ledge'),
        ];
        const bench = furniture(sign);
        assert.ok(bench.length);
        for (const board of bench) {
            assert.ok(board.shape.every(([x, y]) => x >= frame.x && x <= frame.x + frame.width &&
                y > sign.bounds.y + sign.bounds.height && y <= frame.y + frame.height));
        }
        const wallpaper = compose(edit, { wallpaper: devices.phone });
        assert.deepEqual(furniture(wallpaper), bench);
        for (const { shadow } of sign.overhangs) {
            if (shadow.kind === 'ledge' && shadow.floor !== undefined) {
                assert.ok(shadow.floor + shadow.reach <= frame.y + frame.height);
            }
        }
        if (edit.background === 'clintonDirectory') {
            const panel = (mosaic: typeof sign) => mosaic.tiles.filter(t => t.wallSurface === 'ink');
            const top = Math.min(...boards(sign).flatMap(board => board.shape.map(([, y]) => y)));
            const letters = panel(sign);
            // Include the red arrows as well as the black text.
            assert.equal(new Set(letters.map(t => t.rgb.join(','))).size, 2);
            assert.ok(letters.every(t => t.shape.every(([x, y]) => x >= frame.x && x <= frame.x + frame.width &&
                y > sign.bounds.y + sign.bounds.height && y < top)));
            assert.deepEqual(panel(wallpaper), letters);
        }
    }
});

void test('full platforms keep the wall in view and preserve isolated artwork and saved paint', () => {
    for (const background of choices.filter(hasFullPlatform)) {
        const { design } = stations.find(s => s.design.background === background)!;
        const painted = { ...design, paint: [{ tile: 0, color: '#bb2288' }] };
        const normal = compose({ ...painted, fullPlatform: undefined }, { margin: 0 });
        const hash = new URL(editableLink({ ...painted, fullPlatform: true }, url)).hash;
        const saved = readDesign(hash);
        assert.ok(saved?.fullPlatform, background);
        assert.equal(readDesign(hash + '&platform=1'), undefined);
        assert.equal(readDesign(hash.replace(background, 'plain')), undefined);
        const full = compose(saved, { margin: 0 });
        const frame = framing(full, true);
        assert.ok(surrounds(frame, normal.wallArea) && frame.height > normal.wallArea.height, background);
        for (const mode of ['wide', 'studio', 'compact'] as const) assert.ok(surrounds(framing(full, true, mode), frame), background);
        const isolated = compose(saved, { margin: 0 }, false);
        assert.deepEqual(isolated.tiles, full.tiles.filter(t => t.material !== 'wall'), background);
        assert.equal(svg(normal, framing(normal, false), false), svg(isolated, framing(isolated, false), false), background);
    }
});

void test('the Canal St mezzanine has seven courses below UPTOWN before the granite curb', () => {
    const { design } = stations.find(s => s.design.background === 'canalUptown')!;
    const wall = compose({ ...design, fullPlatform: true });
    const curb = wall.tiles.find(t => t.wallSurface === 'curb')!;
    const courses = (curb.shape[0][1] - wall.height - wall.inset) / wall.wallTile.height;
    assert.equal(Math.round(courses), 7);
});

void test('the Canal St partition widens around added directions and keeps the board below them in each crop', () => {
    for (const background of ['canalExpress', 'canalStriped']) {
        const { design } = stations.find(s => s.design.background === background)!;
        const edit: Design = {
            ...design, text: 'I', motif: 'monarch',
            directions: [{ text: 'WASHINGTON SQUARE', arrow: 'left' }, { text: 'BROOKLYN', arrow: 'right' }],
        };
        const close = compose(edit, { margin: 0 });
        const full = compose({ ...edit, fullPlatform: true }, { margin: 0 });
        const board = (scene: typeof full) => scene.overhangs.find(o =>
            o.shadow.kind === 'ledge' && o.shape[0][1] > scene.bounds.y)!.shape;
        const { bounds } = full;
        const stripe = board(full);
        assert.ok(stripe.every(([, y]) => y > bounds.y + bounds.height));
        assert.ok(stripe[0][0] < bounds.x && stripe[1][0] > bounds.x + bounds.width);
        assert.deepEqual(board(close), stripe);
        assert.deepEqual(board(compose(edit, { wallpaper: devices.phone })), stripe);
        assert.ok(framing(full, true).y < framing(close, true).y);
    }
});

void test('the Spring St name and underpass follow the wall without covering an edited destination', () => {
    const { design } = stations.find(s => s.design.background === 'springUptown')!;
    const custom: Design = {
        ...design, text: 'I', motif: 'monarch', paint: [{ tile: 0, color: '#bb2288' }],
        directions: [{ text: 'WASHINGTON SQUARE', arrow: 'left' }, { text: 'BROOKLYN', arrow: 'right' }],
    };
    const scene = compose(custom, { margin: 24 });
    const renamed = compose({ ...custom, badge: 'HALE' }, { margin: 30 });
    const neighbor = (m: typeof scene) => m.tiles.filter(t => t.wallSurface === 'smalti');
    const original = neighbor(scene);
    assert.ok(original.length && original.every(t => t.shape.every(([x]) => x < scene.bounds.x)));
    assert.notEqual(neighbor(renamed).length, original.length);
    const stair = (m: typeof scene) => m.overhangs.filter(o => o.shadow.kind === 'rail' || o.shadow.kind === 'ledge');
    const rails = stair(scene);
    assert.ok(rails.length && rails.every(t => t.shape.every(([, y]) => y > scene.bounds.y + scene.bounds.height)));
    assert.deepEqual(stair(renamed), rails);
    const isolated = (m: typeof scene) => svg(m, framing(m, false), false);
    assert.equal(isolated(renamed), isolated(scene));
});

void test('underpass joints continue across the curb when the destination spans an odd number of squares', () => {
    for (const background of ['springUptown', 'springDowntown']) {
        const { design } = stations.find(s => s.design.background === background)!;
        const sign = compose({ ...design, text: 'QUEENS', fullPlatform: true });
        const pitch = sign.wallTile.width;
        const top = sign.tiles.find(t => t.wallSurface === 'curb')!.shape[0][1];
        const row = sign.tiles.filter(t => t.material === 'wall' && !t.wallSurface &&
            Math.abs(t.y - top - .5 * pitch) < .1 * pitch);
        assert.ok(row.length);
        for (const { shape } of row) {
            const column = (shape[0][0] + sign.inset) / pitch;
            assert.ok(Math.abs(column - Math.round(column)) < .03, background);
        }
    }
});

void test('a tall pillar fits the projecting base of the stair guard at zero margin', () => {
    const pillar = stations.find(s => s.design.tablet === 'pillar')!.design;
    const text = 'W 4 ST 6 AV A C E B D F';
    const m = compose({ ...pillar, text, line2: text, background: 'springDowntown', fullPlatform: true }, { margin: 0 });
    const frame = framing(m, true);
    const guard = m.overhangs.find(o => o.shadow.kind === 'ledge')!;
    assert.ok(guard.shape.every(([x, y]) => x >= frame.x && x <= frame.x + frame.width && y <= frame.y + frame.height));
});

void test('a tall tablet can reveal the rear handrail before the front guard enters the crop', () => {
    const panel = stations.find(s => s.design.tablet === 'panel')!.design;
    const design = { ...panel, background: 'springUptown' } as const;
    const crop = compose(design, { margin: 6 });
    const tall = compose(design, { margin: 6, exact: { width: 500, height: 1000 } });
    const rails = (m: typeof crop) => m.overhangs.filter(o => o.shadow.kind === 'rail');
    const frame = framing(crop, true);
    assert.ok(rails(tall).some(o => o.shape.some(([, y]) => y < frame.y + frame.height)));
    assert.deepEqual(rails(crop), rails(tall));
});

void test('a single caption on the Canal St mezzanine leaves the poster above the curb', () => {
    const { design } = stations.find(s => s.design.background === 'canalStep')!;
    const wall = compose({ ...design, background: 'canalUptown', fullPlatform: true });
    const poster = wall.overhangs.find(o => o.shadow.kind === 'upright')!;
    const curb = wall.tiles.find(t => t.wallSurface === 'curb')!;
    assert.ok(poster.shape.every(([, y]) => y < curb.shape[0][1]));
});

void test('the paving reaches both edges when the mezzanine vanishing point falls outside a portrait crop', () => {
    const { design } = stations.find(s => s.design.background === 'canalUptown')!;
    for (const fullPlatform of [undefined, true] as const) {
        const m = compose({ ...design, text: 'I', fullPlatform }, { margin: 0, exact: { width: 512, height: 2048 } });
        const frame = framing(m, true);
        const height = frame.width / 48;
        const bottom = { ...frame, y: frame.y + frame.height - height, height };
        const { ids } = render(m, bottom, 48, true);
        assert.ok(ids.every(id => m.tiles[id]?.wallSurface === 'paving'));
    }
});

void test('a taller portrait keeps the same paving slabs in front of the bench', () => {
    const station = stations.find(s => s.design.background === 'concourseBench')!;
    const design = { ...station.design, text: 'W'.repeat(24) };
    // Both crops reach the slab that would pass under the viewer.
    // Clipping it to each crop before placing the stone moves its center.
    function floor(height: number) {
        return compose(design, { exact: { width: 512, height } }).tiles.filter(t => t.wallSurface === 'paving');
    }
    const shorter = floor(1536);
    assert.ok(shorter.length);
    assert.deepEqual(floor(2048), shorter);
});

void test('the small numbers on adjacent arches belong to the wall, even after a plaque edit', () => {
    const design = stations.find(s => s.design.background === 'overlookArch')!.design;
    const original = compose(design);
    const edited = compose({ ...design, badge: '14' });
    const artwork = (m: typeof original) => svg(m, framing(m, false), false);
    assert.notEqual(svg(edited, edited.wallArea, true), svg(original, original.wallArea, true));
    assert.equal(artwork(edited), artwork(original));
});

void test('both plaque edits at 167 St follow the stripe past a shortened tablet', () => {
    // A single row leaves less space below the stripe than a name
    // tablet. The lower plaque still belongs inside the wall crop.
    const original = stations.find(s => s.design.background === 'grandConcourse' && s.design.tablet === 'indNumber')!.design;
    const shortened = { ...original, background: 'east167' as const, text: 'I' };
    const edited = { ...shortened, badge: '2026' };
    const saved = readDesign(new URL(editableLink(edited, url)).hash)!;
    assert.equal(saved.badge, edited.badge);
    const sign = compose(saved, { margin: 0 });
    const frame = framing(sign, true);
    const ink = sign.tiles.filter(t => t.wallSurface === 'ink');
    const left = ink.filter(t => t.x < 0);
    const right = ink.filter(t => t.x > sign.width);
    assert.ok(left.length && right.length === left.length);
    assert.ok(ink.every(t => t.shape.every(([x, y]) => x >= frame.x && x <= frame.x + frame.width &&
        y >= frame.y && y <= frame.y + frame.height)));
    // The right plaque drops one band square. Both sit in two
    // courses of brick, a different height from the stripe tiles.
    const pitch = indWalls.east167.pitch;
    assert.ok(Math.abs(right[0].y - left[0].y - pitch) < .1);
    const before = compose(shortened, { margin: 0 }).tiles.filter(t => t.wallSurface === 'ink');
    assert.notDeepEqual(left, before.filter(t => t.x < 0));
    assert.notDeepEqual(right, before.filter(t => t.x > sign.width));
});

void test('a short custom caption keeps both ends of the side band at zero margin', () => {
    for (const background of ['penn', 'pennEarly', 'pennLights'] as const) {
        const sign = compose({
            ...initial, text: '34', style: 'ind', tablet: 'indPennNumber', background,
        }, { margin: 0 });
        const { pitch, beside, rows, edgeHeight } = indWalls[background];
        const view = framing(sign, true);
        const bottom = -sign.inset + (beside! + rows + 2 * edgeHeight) * pitch;
        assert.ok(view.y + view.height >= bottom, background);
    }
});

void test('wall repeats follow the edited caption and palette at each platform’s spacing', () => {
    const design: Design = {
        ...initial, style: 'ind', tablet: 'indPennNumber', text: '14TH ST', colors: { letter: '#ffaa55' },
    };
    for (const [background, step] of [['pennClaret', 14], ['fourteenBand', 12], ['fiftyTrack', 12]] as const) {
        const sign = compose({ ...design, background });
        const marks = (wall: boolean) => sign.tiles
            .filter(tile => wall ? tile.wallSurface === 'ink' : tile.material === 'print')
            .map(tile => ({ col: Math.floor(tile.x / sign.wallTile.width), points: tile.shape.length, rgb: tile.rgb }));
        // TH shares one square. The following space takes no tile.
        const center = marks(false);
        assert.deepEqual([...new Set(center.map(m => m.col))], [0, 1, 2, 3, 4]);
        const right = marks(true).filter(m => m.col >= step && m.col < 2 * step);
        assert.deepEqual(right, center.map(m => ({ ...m, col: m.col + step })), background);
    }
    const long = compose({ ...design, background: 'pennClaret', text: 'GRAND CENTRAL TERMINAL' });
    assert.ok(!long.tiles.some(tile => tile.wallSurface === 'ink'));
});

void test('the first repeat past the Jay Street shutter stays on the 14-column grid after an edit', () => {
    const preset = stations.find(({ design }) => design.background === 'jayDoor')!.design;
    for (const [text, next] of [['JAY', 56], ['BROADWAY', 70]] as const) {
        const wall = compose({ ...preset, text, fullPlatform: true });
        const pitch = wall.wallTile.width;
        const columns = wall.tiles.filter(t => t.wallSurface === 'ink' && t.y > 0 && t.y < pitch)
            .map(t => Math.floor(t.x / pitch));
        assert.equal(Math.max(...columns.filter(x => x < 0)), -14 + text.length - 1);
        assert.equal(Math.min(...columns.filter(x => x > 0)), next);
    }
});

void test('a zero-margin Jay Street crop follows the F notice below the edited artwork', () => {
    const preset = stations.find(({ design }) => design.background === 'jaySelector')!.design;
    const edits: Partial<Design>[] = [
        { motif: 'beaver' }, { motif: 'monarch' }, { directions: [{ text: 'EXIT', arrow: 'left' }] },
    ];
    for (const edit of edits) {
        const mosaic = compose({ ...preset, ...edit }, { margin: 0 });
        const view = framing(mosaic, true);
        const foot = mosaic.bounds.y + mosaic.bounds.height;
        const notice = mosaic.overhangs.find(o => o.shadow.kind === 'ledge' &&
            o.shape.every(([, y]) => y > foot) && o.shape.some(([, y]) => y < foot + mosaic.wallTile.height));
        assert.ok(notice);
        assert.ok(notice.shape.every(([, y]) => y <= view.y + view.height));
    }
});

void test('paired captions leave the wall exposed and keep right-hand paint when the wall changes', () => {
    const design: Design = {
        style: 'ind', text: '23RD', line2: '7 AV', layout: 'equal', tablet: 'indBroadwayNassau', palette: 1, wear: .1,
    };
    const pair = compose(design, {}, false);
    const pitch = pair.height;
    // RD takes one square. The 16-column gap has no backing, while
    // the space after 7 is a real black tile with a grout bed.
    const columns = pair.tiles.filter(t => t.material === 'caption').map(t => Math.floor(t.x / pitch));
    assert.deepEqual(columns, [0, 1, 2, 19, 20, 21, 22]);
    assert.equal(pair.backing.length, 2);
    assert.ok(pair.backing[0].x + pair.backing[0].width <= 3 * pitch && pair.backing[1].x >= 19 * pitch);
    const tile = pair.tiles.findIndex(t => t.material === 'print' && t.x > 19 * pitch);
    assert.ok(tile >= 0);
    const link = editableLink({ ...design, paint: [{ tile, color: '#14ab79' }] }, url);
    const saved = readDesign(new URL(link).hash)!;
    const painted = compose(saved, {}, false);
    assert.deepEqual(painted.tiles[tile].rgb, [20, 171, 121]);
    const other = compose({ ...saved, background: 'chambersLights' });
    assert.equal(svg(painted, framing(painted, false), false), svg(other, framing(other, false), false));
});

void test('High St exits keep independent glass panels and an open gap in transparent exports', () => {
    // A link saved with the first paired layout paints a piece
    // at the top of the first A in ADAMS. New cuts on the other
    // FULTON panels must not move that stroke.
    const design = readDesign('#v=1&name=FULTON+ST.&style=ind&palette=1&wear=0.16&background=highExits'
        + '&tablet=indHighExitLeft&line=ADAMS+ST.&layout=equal&field=%231e2040&letter=%23bbafa7'
        + '&grout=%23302629&gloss=0.51&light=0.29&paint=11ofa9100')!;
    const pair = compose(design, {}, false);
    const single = compose({ ...design, line2: undefined, layout: undefined, paint: undefined }, {}, false);
    const pitch = pair.height / 2;
    assert.equal(pair.backing.length, 2);
    const [left, right] = pair.backing;
    assert.ok(right.x - left.x - left.width >= pitch);
    assert.deepEqual(pair.tiles.slice(0, single.tiles.length), single.tiles);
    const stroke = pair.tiles[1356];
    assert.equal(stroke.material, 'letter');
    assert.ok(stroke.x > right.x && stroke.x < right.x + pitch && stroke.y < pitch / 3);
    assert.deepEqual(stroke.rgb, [250, 145, 0]);
    const full = compose({ ...design, fullPlatform: true });
    assert.equal(svg(pair, framing(pair, false), false), svg(full, framing(full, false), false));
});

void test('a one-row HIGH caption leaves both neighboring signs above the High St posters', () => {
    const { design } = stations.find(s => s.design.background === 'highClose')!;
    for (const background of ['highCranberry', 'highGeorge', 'highAdamsBench'] as const) {
        const wall = compose({ ...design, background, fullPlatform: true }, { margin: 0 });
        const pitch = wall.wallTile.height;
        const ledges = wall.overhangs.filter(o => o.shadow.kind === 'ledge');
        const posters = ledges.filter(o => o.shape[0][1] > wall.height);
        const bottom = 2 * pitch - wall.inset;
        assert.ok(posters.length && posters.every(o => o.shape[0][1] > bottom), background);
        const curb = wall.tiles.find(t => t.wallSurface === 'curb')!;
        assert.equal(Math.round((curb.shape[0][1] - bottom) / pitch), 15);
        if (background === 'highGeorge') {
            // The chips of paint sit on whole squares. Check the left
            // edge of the first painted tile against the white grid.
            const word = wall.tiles.findIndex(t => t.wallSurface === 'ink');
            const left = wall.tiles[word - 1].shape[0][0] + wall.inset;
            assert.ok(Math.abs(left / pitch - Math.round(left / pitch)) < .01);
        }
    }
});

void test('extending the wall leaves the shaded edges of arches and steelwork in place', () => {
    // A long beam crosses the whole picture. Cutting its ends at
    // the crop moves the highlights even in the middle of the wall.
    const walls = ['overlookArch', 'fiftyJunction', 'fiftyTrack', 'circleBeam', 'grandStep', 'sheridan'] as const;
    for (const background of walls) {
        const { design: preset } = stations.find(s => s.design.background === background)!;
        const design = hasFullPlatform(background) ? { ...preset, fullPlatform: true as const } : preset;
        const close = compose(design);
        const wide = compose(design, { wallpaper: { width: 2048, height: 384 } });
        const frame = framing(close, true, 'compact');
        const a = render(close, frame, 372);
        const b = render(wide, frame, 372);
        assert.deepEqual(a.pixels, b.pixels, background);
        assert.deepEqual(a.relief.data, b.relief.data, background);
    }
});

void test('a short name or added art keeps the High St fittings inside a zero-margin export', () => {
    for (const background of ['highTubes', 'highBracket', 'high818', 'high819', 'high820']) {
        const { design } = stations.find(s => s.design.background === background)!;
        for (const edit of [{ text: 'I' }, { motif: 'beaver' }] as const) {
            const wall = compose({ ...design, ...edit }, { margin: 0 });
            const frame = framing(wall, true);
            // The last fixing hole is beyond the edge of the red notice.
            // Elsewhere the uprights mark the ends of the metal brackets.
            const mounts = background === 'highTubes'
                ? wall.tiles.filter(t => t.wallSurface === 'plaster' && t.y > wall.height && t.elevation < 0)
                : wall.overhangs.filter(o => o.shadow.kind === 'upright');
            assert.ok(mounts.length, background);
            for (const { shape } of mounts) {
                assert.ok(shape.every(([x, y]) => x >= frame.x && x <= frame.x + frame.width
                    && y >= frame.y && y <= frame.y + frame.height), background);
            }
        }
    }
});

void test('enlarging the crop keeps the curve, ceiling and reflected lamp in place at Fulton St', () => {
    const design = stations.find(s => s.design.background === 'fultonTail')!.design;
    const close = compose(design, { margin: 0 });
    const wide = compose({ ...design, fullPlatform: true }, { margin: 0 });
    // Project the same wall coordinates twice. A change in the
    // dimensions of the steel lining can even move its reflection.
    const frame = framing(close, true);
    const a = render(close, frame, 320);
    const b = render(wide, frame, 320);
    assert.deepEqual(a.pixels, b.pixels);
    assert.deepEqual(a.relief.data, b.relief.data);
    assert.deepEqual(a.relief.reflection?.data, b.relief.reflection?.data);
});

void test('extending a Fulton St export preserves the pipe shadows at all three cut edges', () => {
    // The lower pipe is just outside the first crop. The other two
    // cuts fall close to a junction between lengths of the same pipe.
    for (const [background, width, height, row, margin] of [
        ['fultonBrace', 432, 175, 170, 2],
        ['nassauReturn', 1176, 400, 305, 1],
        ['fultonHook', 1092, 400, 384, 1],
    ] as const) {
        const { design } = stations.find(s => s.design.background === background)!;
        const exact = { width, height };
        const close = compose(design, { exact, margin: 0 });
        const wide = compose(design, { exact, margin });
        const view = framing(close, true);
        const y = view.y + (row + .5) * view.height / height;
        const profile = (wall: typeof close) => {
            const shade = overheadShade(wall, { ...view, columns: width, pitch: width / view.width })!;
            return Array.from({ length: width }, (_, col) => shade(col, y));
        };
        const shadow = profile(close);
        assert.ok(shadow.some(light => light < 1), background);
        assert.deepEqual(profile(wide), shadow, background);
    }
});

void test('a long Chambers edit moves the post beside the name and leaves space before the next copy', () => {
    const preset = stations.find(s => s.design.background === 'chambersStep')!.design;
    const text = 'STATEN ISLAND';
    const wall = compose({ ...preset, text, fullPlatform: true });
    const pitch = wall.wallTile.width;
    const posts = wall.tiles.filter(t => t.wallSurface === 'steel' && t.x > 0);
    const first = Math.min(...posts.flatMap(t => t.shape.map(([x]) => x)));
    const next = Math.min(...wall.tiles.filter(t => t.wallSurface === 'ink' && t.x > 0).map(t => t.x));
    assert.ok(first > wall.width && first < wall.width + 3 * pitch);
    assert.equal(Math.floor(next / pitch), 42);
});

void test('the old Canal St layer keeps the last three occupied squares together', () => {
    for (const background of ['canalLayers', 'canalSeam'] as const) {
        const preset = stations.find(s => s.design.background === background)!.design;
        const exposed = (text: string, fullPlatform?: true, tablet = preset.tablet) => {
            const mosaic = compose({ ...preset, text, fullPlatform, tablet }, { margin: 0 });
            const frame = framing(mosaic, true);
            const ink = mosaic.tiles.filter(t => t.wallSurface === 'ink' && t.y > mosaic.height);
            assert.ok(ink.length && ink.every(t => t.shape.every(([x, y]) =>
                x >= frame.x && x <= frame.x + frame.width && y >= frame.y && y <= frame.y + frame.height)), background);
            return ink;
        };
        // With RD on a single tile, 03RD stays visible. Changing
        // the hundreds digit is hidden and changing the tens is visible.
        assert.deepEqual(exposed('103RD'), exposed('203RD', true));
        assert.notDeepEqual(exposed('103RD'), exposed('123RD'));
        // The condensed AND needs its own ink even on the older alphabet.
        exposed('AND', true, 'indHudson');
        // With AND on one tile, the initial still reaches the exposed layer.
        assert.notDeepEqual(exposed('H AND M', true, 'indHudson'), exposed('X AND M', true, 'indHudson'));
    }
});

void test('shortening the editable Broadway caption keeps both full neighbors at zero margin', () => {
    const design = stations.find(s => s.design.background === 'broadwayFrames')!.design;
    const sign = compose({ ...design, text: 'I' }, { margin: 0 });
    const frame = framing(sign, true);
    const marks = sign.tiles.filter(t => t.wallSurface === 'ink');
    const columns = new Set(marks.map(t => Math.floor(t.x / sign.wallTile.width)));
    assert.equal(columns.size, 2 * 'BROADWAY'.length);
    assert.ok(marks.every(t => t.shape.every(([x]) => x >= frame.x && x <= frame.x + frame.width)));
});

void test('neighboring captions alternate across the tracks and fit in the export after an edit', () => {
    const design = stations.find(s => s.design.background === 'bedfordRecess')!.design;
    const wall = compose({ ...design, text: 'I' }, { exact: { width: 3000, height: 300 } });
    const p = wall.wallTile.width;
    const columns = new Set(wall.tiles.filter(t => t.wallSurface === 'ink').map(t => Math.floor(t.x / p)));
    // The next bay keeps NOSTRAND. Two bays away the edited I returns.
    for (const side of [-1, 1]) {
        const start = 27 * side;
        for (let i = 0; i < 8; i++) assert.ok(columns.has(start + i));
        assert.ok(columns.has(2 * start) && !columns.has(2 * start + 1));
    }

    const pair = compose({ ...design, text: 'FORT HAMILTON', background: 'fultonCovers' }, { margin: 0 });
    const frame = framing(pair, true);
    const lower = pair.tiles.filter(t => t.wallSurface === 'ink');
    assert.ok(lower.length && lower.every(t => t.shape.every(([x, y]) =>
        x > pair.width && x <= frame.x + frame.width && y >= pair.height && y < pair.height + p)));
});

void test('a name edit follows the West 4 rise and leaves a blank square in the shorter bay', () => {
    const design = stations.find(s => s.design.background === 'westLowerStep')!.design;
    const frame = { exact: { width: 3000, height: 300 } };
    const copy = compose({ ...design, text: 'I' }, frame);
    const p = copy.wallTile.width;
    const ink = copy.tiles.filter(t => t.wallSurface === 'ink');
    // The next pair starts 42 columns away. At the left, both
    // copies sit a square lower, under the old level of the band.
    assert.deepEqual(ink.map(t => [Math.floor(t.x / p), Math.floor(t.y / p)]), [
        [-42, 1], [-22, 1], [20, 0], [42, 0],
    ]);
    const full = compose({ ...design, text: 'I'.repeat(20) }, frame);
    assert.ok(!full.tiles.some(t => t.wallSurface === 'ink'));

    // Across the platform the two intervals are 21 and 20. The W
    // on the right falls exactly on the first raised white square.
    const across = compose(stations.find(s => s.design.background === 'westPlatform')!.design);
    const row = (col: number) => Math.floor(across.tiles.find(t =>
        t.wallSurface === 'ink' && Math.floor(t.x / p) === col)!.y / p);
    assert.deepEqual([row(-21), row(20)], [0, -1]);
});

void test('a wider name moves the break at West 4 and keeps the notice beside the original opening', () => {
    const design = stations.find(s => s.design.background === 'westUpperBay')!.design;
    function pieces(text: string, tablet = design.tablet) {
        const wall = compose({ ...design, text, tablet });
        const p = wall.wallTile.width;
        const damage = wall.tiles.filter(t => t.wallSurface === 'cement' && t.y < 0);
        const start = Math.round(Math.min(...damage.flatMap(t => t.shape.map(([x]) => x))) / p);
        const notice = wall.tiles.filter(t => t.wallSurface === 'plaster' && t.y > 7 * p && t.y < 9 * p);
        return { start, notice };
    }
    const original = pieces('WEST 4');
    assert.ok(original.notice.length);
    assert.deepEqual(pieces('I'), original);
    // The longer text reaches the next recess. The label stays
    // on the first pier even when the letters are spaced out.
    const long = pieces('METROPOLITAN AVENUE', 'indSpaced');
    assert.ok(long.start > 39);
    assert.deepEqual(long.notice, original.notice);
});

void test('a taller tablet preserves the depth of the platform and its distance from the bottom of the name', () => {
    const { design } = stations.find(s => s.design.background === 'westPlatform')!;
    const panel = stations.find(s => s.design.tablet === 'panel')!.design;
    function paving(d: Design) {
        const m = compose(d, { margin: 0 });
        const slab = m.tiles.find(t => t.wallSurface === 'paving')!;
        const bottom = m.bounds.y + m.bounds.height;
        return slab.shape.map(([, y]) => (y - bottom) / m.wallTile.height);
    }
    const standard = paving(design);
    const tall = paving({ ...panel, background: design.background, fullPlatform: true });
    for (const [i, y] of standard.entries()) assert.ok(Math.abs(tall[i] - y) < .05);
});

void test('the roof ribs and paving converge at the same height in a tall wallpaper', () => {
    const panel = stations.find(s => s.design.tablet === 'panel')!.design;
    const m = compose({ ...panel, background: 'westPlatform', fullPlatform: true }, { wallpaper: devices.phone });
    // Extend a side of each projected plane to the center line.
    // Pick a long diagonal so the irregular edges have little effect.
    function intersection(polygons: Tile['shape'][]) {
        const span = (p: Tile['shape']) => Math.abs(p[3][0] - p[0][0]);
        const face = polygons.reduce((a, b) => span(a) > span(b) ? a : b);
        const [x, y] = face[0], [u, v] = face[3];
        return y + (m.width / 2 - x) * (v - y) / (u - x);
    }
    const roof = m.overhangs.filter(o => o.shadow.kind === 'soffit' && o.shape.length === 4);
    const floor = m.tiles.filter(t => t.wallSurface === 'paving');
    const gap = intersection(roof.map(o => o.shape)) - intersection(floor.map(t => t.shape));
    assert.ok(Math.abs(gap) < .15 * m.wallTile.height);
});

void test('a shallow crop can show the yellow edge before any part of the track bed', () => {
    const { design } = stations.find(s => s.design.background === 'westPlatform')!;
    const close = compose({ ...design, fullPlatform: undefined }, { margin: 5 });
    const full = compose(design);
    const frame = framing(close, true);
    const visible = (m: typeof close) => m.tiles.filter(t => t.wallSurface === 'paving' &&
        t.shape.some(([x, y]) => x >= frame.x && x < frame.x + frame.width && y < frame.y + frame.height));
    assert.ok(visible(close).length);
    assert.deepEqual(visible(close), visible(full));
});

void test('the opening between the two columns widens around an edited tablet at zero margin', () => {
    const astor = stations.find(s => s.design.tablet === 'astor')!.design;
    const design = { ...astor, text: 'W'.repeat(24), badge: 'WEST', background: 'westPlatform', fullPlatform: true } as const;
    const saved = readDesign(new URL(editableLink(design, url)).hash)!;
    assert.equal(saved.badge, design.badge);
    const mosaic = compose(saved, { margin: 0 });
    const frame = framing(mosaic, true);
    const center = mosaic.width / 2;
    const { inner, outer } = mosaic.fixture!.mask!;
    assert.ok(center - inner < mosaic.bounds.x && center + inner > mosaic.bounds.x + mosaic.bounds.width);
    assert.ok(inner < outer && center - outer > frame.x && center + outer < frame.x + frame.width);
});

void test('extending the crop leaves the signal mounting, rails and ties in place', () => {
    const design = stations.find(s => s.design.background === 'westLowerBay')!.design;
    const tall = compose(design, { exact: { width: 512, height: 2048 } });
    // At 1:2 the next set of ties is visible just above the lower edge.
    for (const crop of [{ wallpaper: devices.phone }, { exact: { width: 512, height: 1024 } }]) {
        const original = compose(design, crop);
        const frame = framing(original, true);
        const bottom = frame.y + frame.height;
        // The previews can ask for additional bays on either side.
        // Compare only the parts intersecting the original export.
        const track = (mosaic: typeof original) => mosaic.tiles.filter(t => t.wallSurface === 'plaster'
            && t.shape.some(([x]) => x > frame.x) && t.shape.some(([x]) => x < frame.x + frame.width)
            && t.shape.some(([, y]) => y > 14 * original.wallTile.height) && t.shape.some(([, y]) => y < bottom));
        const seen = track(original);
        assert.ok(seen.some(t => t.y > 25 * original.wallTile.height));
        assert.deepEqual(track(tall), seen);
    }
    assert.equal(tall.overhangs.filter(o => o.shadow.kind === 'upright').length, 1);
});

void test('a one-letter edit keeps the full group of poster boards inside a tight export', () => {
    for (const background of ['flushingBoards', 'classonBoards']) {
        const design = stations.find(s => s.design.background === background)!.design;
        const sign = compose({ ...design, text: 'I' }, { margin: 0 });
        const frame = framing(sign, true);
        const boards = sign.overhangs.filter(o => o.shadow.kind === 'ledge');
        assert.equal(boards.length, 3);
        for (const { shape } of boards) {
            assert.ok(shape.every(([x, y]) => x >= frame.x && x <= frame.x + frame.width &&
                y >= frame.y && y <= frame.y + frame.height), background);
        }
    }
});

void test('a tile set back into a track recess keeps its glaze below the wall plane', () => {
    const scene = compose(stations.find(s => s.design.background === 'bridge175')!.design);
    const tile = scene.tiles.find(t => t.material === 'wall' && t.elevation < 0)!;
    const view = { x: tile.x - .5, y: tile.y - .5, width: 1, height: 1 };
    function surface(elevation: number) {
        const wall = { ...scene, tiles: [{ ...tile, elevation }] };
        const { relief } = render(wall, view, 1, true, 1);
        return { height: relief.data[0], roughness: relief.data[1] };
    }
    const front = surface(0), back = surface(tile.elevation);
    assert.ok(back.height < front.height);
    assert.equal(back.roughness, front.roughness);
});

void test('a fired caption has paintable strokes without changing the relief of its glazed squares', () => {
    const sample = stations.find(s => s.name === 'Myrtle–Wyckoff Avs · L')!.design;
    const sign = compose({ ...sample, directions: [{ text: 'TO CANARSIE TRAINS', arrow: 'right' }] });
    // Include both joints of the arrowhead at export resolution.
    const strip = sign.backing[1];
    const view = { ...strip, x: strip.x + strip.width - 24, width: 24 };
    const printed = render(sign, view, 420, false);
    const blank = render({ ...sign, tiles: sign.tiles.filter(t => t.material !== 'print') }, view, 420, false);
    assert.ok(printed.ids.some(id => sign.tiles[id]?.material === 'print'));
    assert.deepEqual(printed.relief.data, blank.relief.data);
    assert.notDeepEqual(printed.pixels, blank.pixels);
});

void test('a pixel mixes the visible parts of overlapping ink strokes and picks the stroke at its center', () => {
    const sign = compose({
        ...initial, style: 'ind', tablet: 'indCrosstownCaption', text: 'O', gloss: 0, wear: 0,
        paint: [{ tile: 1, color: '#b53245' }, { tile: 2, color: '#3147bd' }],
    });
    const [square, red, blue] = sign.tiles.filter(t => t.material !== 'wall');
    const view = { x: 2, y: 2, width: 1, height: 1 };
    const sample = (...tiles: Tile[]) => render({ ...sign, tiles }, view, 1, false);
    // Give the two halves of the O a known half-pixel overlap.
    // Blue covers three quarters and leaves the first quarter red.
    const a = { ...red, shape: rectangle(1, 1, 1.75, 3) };
    const b = { ...blue, shape: rectangle(2.25, 1, 2, 3) };
    const mixed = sample(square, a, b);
    const first = sample(square, { ...red, shape: square.shape });
    const last = sample(square, { ...blue, shape: square.shape });
    assert.equal(mixed.ids[0], 2);
    assert.ok(first.pixels[0] > last.pixels[0] + 80);
    for (const c of [0, 1, 2]) {
        const expected = .25 * first.pixels[c] + .75 * last.pixels[c];
        assert.ok(Math.abs(mixed.pixels[c] - expected) <= 1);
    }
    const clear = sample(square);
    assert.deepEqual(sample(square, a, b, square).pixels, clear.pixels);
    // A horizontal stroke can miss the center entirely and still be visible.
    const top = sample(square, { ...red, shape: rectangle(1, 2, 3, 1 / 3) });
    assert.equal(top.ids[0], 0);
    const third = (first.pixels[0] - clear.pixels[0]) / 3;
    assert.ok(Math.abs(top.pixels[0] - clear.pixels[0] - third) <= 1);
});

void test('the small names beside the 46 St bench clear an edited exit and stay on their wall joints', () => {
    const { design } = stations.find(s => s.design.background === 'fortySixBench')!;
    const short: Design = {
        ...design, text: 'I', directions: [{ text: 'BROADWAY JUNCTION', arrow: 'left' }], exitTiles: undefined,
    };
    const long: Design = { ...short, text: 'MUSEUM OF', line2: 'NATURAL HISTORY', layout: 'equal' };
    for (const edit of [short, long]) {
        const sign = compose(edit, { margin: 0 });
        // The poster below the two captions is also printed.
        const captions = (m: typeof sign) => m.tiles.filter(t =>
            t.wallSurface === 'ink' && t.y < 3 * m.wallTile.height - m.inset);
        const labels = captions(sign);
        assert.deepEqual(captions(compose(edit, { wallpaper: devices.phone })), labels);
        const first = labels.slice(0, labels.length / 2), next = labels.slice(first.length);
        assert.ok(first.length && next.length === first.length);
        const end = sign.bounds.x + sign.bounds.width;
        assert.ok(first.every(t => t.shape.every(([x]) => x > end && x < sign.wallArea.x + sign.wallArea.width)));
        const pipe = sign.overhangs.find(o => o.shadow.kind === 'upright');
        assert.ok(pipe && pipe.shape.every(([x]) => x > end));
        // The two lines of the long name share a single caption.
        // It needs two bays before the name can repeat.
        const bays = (next[0].x - first[0].x) / (14 * sign.wallTile.width);
        assert.ok(Math.abs(bays - (edit === short ? 1 : 2)) < .01);
    }
});

void test('artwork leaves the whole Queens exit on the wall grid, including any mortar patch', () => {
    for (const name of ['46 St · 46 St left', '46 St · 46 St in 2003', '46 St · Patched exit', 'Steinway St · 34 Av left', 'Steinway St · 2009 platform']) {
        const { design } = stations.find(s => s.name === name)!;
        for (const motif of ['beaver', 'monarch'] as const) {
            const sign = compose({ ...design, motif }, { margin: 0 });
            const exit = sign.tiles.filter(t => t.material === 'caption' || t.material === 'mortar');
            const joints = exit.flatMap(t => t.shape.flat()).map(p => (p + sign.inset) / sign.wallTile.width);
            assert.ok(joints.length && joints.every(n => Math.abs(n - Math.round(n)) < .03), name);
            const end = Math.max(...exit.flatMap(t => t.shape.map(([x]) => x)));
            const art = sign.tiles.slice(sign.tiles.findLastIndex(t => t.material === 'print') + 1);
            assert.ok(art.length && art.every(t => t.shape.every(([x]) => x > end)), name);
        }
    }
});

void test('the Vandam exit leaves both the point and its grout out of a wall-free export', () => {
    const { design } = stations.find(s => s.design.exitTiles === 'vandam')!;
    const hash = new URL(editableLink({ ...design, badge: 'SPRING' }, url)).hash;
    assert.deepEqual(readDesign(hash), { ...design, badge: 'SPRING' });
    for (const invalid of [hash.replace('badge=SPRING', 'badge=LONGER7'), hash.replace('VANDAM', 'SPRING'), hash.replace('right', 'left')]) {
        assert.equal(readDesign(invalid), undefined);
    }

    const restored = compose({ ...design, exitTiles: undefined });
    const repaired = compose(design);
    const caption = (tile: Tile) => tile.material === 'caption';
    const intact = restored.tiles.filter(caption);
    assert.equal(intact.length, 10);
    assert.deepEqual(repaired.tiles.filter(caption), intact.slice(0, -1));
    const bed = restored.backing.at(-1)!;
    const cut = repaired.backing.at(-1)!;
    assert.equal(cut.x, bed.x);
    assert.ok(Math.abs(bed.width - cut.width - repaired.wallTile.width) < 1e-6);
});

void test('Queens exit tiles keep their joint and their gaps when only the wall changes', () => {
    for (const [name, joint] of [
        ['Steinway St · 34 Av left', 8], ['Steinway St · 34 Av right', 9],
        ['Steinway St · 1998 vault', 8], ['Steinway St · 2009 platform', 9],
        ['46 St', 4], ['46 St · 48 St right', 4], ['46 St · 46 St right', 4],
        ['46 St · 46 St left', 3], ['46 St · Bench in 2007', 3], ['46 St · 46 St in 2003', 2], ['46 St · Patched exit', 4],
    ] as const) {
        const { design } = stations.find(s => s.name === name)!;
        const sign = compose(design);
        const pitch = sign.wallTile.width;
        const exit = sign.tiles.filter(t => t.material === 'caption' || t.material === 'mortar');
        const swapped = compose({ ...design, background: 'plain' });
        assert.deepEqual(swapped.tiles.filter(t => t.material === 'caption' || t.material === 'mortar'), exit);
        assert.ok(Math.abs(exit[0].x + sign.inset - (joint + .5) * pitch) < .1, name);
        assert.ok(Math.abs(exit.at(-1)!.x - exit[0].x - 8 * pitch) < .1, name);
        if (design.exitTiles === 'patch46') {
            assert.equal(exit.length, 8);
            const patch = exit[4];
            assert.equal(patch.material, 'mortar');
            const view = { x: patch.x - .9 * pitch, y: patch.y - .4 * pitch, width: 1.8 * pitch, height: .8 * pitch };
            const cutout = render(sign, view, 36, false);
            assert.ok(cutout.ids.every(id => id === grout));
            assert.ok(cutout.pixels.every((p, i) => i % 4 !== 3 || p === 255));
        } else assert.equal(exit.length, 9);
    }
});

void test('lower-level exits separate ordinary words but keep the compact 42nd Street tiles', () => {
    const sample = stations.find(s => s.design.tablet === 'indLower')!.design;
    const width = (text: string) => captionStrip(
        { ...sample, directions: [{ text, arrow: 'none' }] }, { width: 1, height: 1.5 },
    )!.width;
    assert.equal(width('42ND ST.'), 3);
    assert.equal(width('TO TRAINS'), width('TOTRAINS') + 1);
    const restored = colorsFor({ ...sample, colors: undefined });
    assert.equal(restored.print, restored.ink);
    assert.equal(colorsFor(sample).print, sample.colors!.letter);
});

void test('editing a glass exit keeps punctuation and descenders on its backing', () => {
    const exit = stations.find(s => s.design.tablet === 'indMuseumGlass')!.design;
    const strip = captionStrip({ ...exit, directions: [{ text: 'QUEENS, NY', arrow: 'left' }] }, { width: 1, height: 1 })!;
    const points: number[] = [];
    strip.draw(0, .5, (shape, material) => {
        if (material === 'letter') points.push(...shape.map(([, y]) => y));
    });
    assert.ok(points.length && Math.min(...points) >= 0 && Math.max(...points) <= 1);
});

void test('a comma in a miniature stays on the face used by the preview and SVG', () => {
    for (const background of ['mini14', 'mini23']) {
        const original = stations.find(s => s.design.background === background)!.design;
        const { tiles } = compose({ ...original, text: 'A,' }, { margin: 0 });
        let face: Tile | undefined;
        for (const tile of tiles) {
            if (tile.wallSurface !== 'ink') {
                face = tile;
                continue;
            }
            // The miniature is fired onto a slightly irregular quadrilateral.
            // Check each edge so no part of the comma needs clipping.
            assert.ok(face);
            for (const [i, [x, y]] of face.shape.entries()) {
                const [a, b] = face.shape[(i + 1) % 4];
                assert.ok(tile.shape.every(([u, v]) => (a - x) * (v - y) >= (b - y) * (u - x) - 1e-8), background);
            }
        }
        const without = compose({ ...original, text: 'A' }, { margin: 0 });
        const marks = (pieces: Tile[]) => pieces.filter(t => t.wallSurface === 'ink').length;
        assert.ok(marks(tiles) > marks(without.tiles), background);
    }
});

void test('SVG keeps wood and bronze free of grout while outlining surrounding squares', () => {
    for (const background of ['museumCast', 'greenpointBench', 'fultonBench', 'concourseBench']) {
        const design = stations.find(s => s.design.background === background)!.design;
        const mosaic = compose({ ...design, grout: '#ed147c' });
        const vector = svg(mosaic, framing(mosaic, true), true);
        assert.match(vector, /stroke="#ed147c"/);
        const polygons = vector.match(/<polygon [^>]+>/g)!;
        const parts = mosaic.tiles.flatMap(({ wallSurface }, i) =>
            wallSurface === 'bronze' || wooden(wallSurface) ? [polygons[i]] : []);
        assert.ok(parts.length && parts.every(piece => piece.includes('stroke="none"')));
    }
});

void test('the square tiles at Steinway meet the smaller bricks without holes in the ID map', () => {
    const wall = compose(stations.find(s => s.design.background === 'steinwayPatch')!.design);
    // The change of bond is five courses above the name. Center an
    // odd number of rows on that joint so a sample lands on the seam.
    const step = wall.wallTile.height;
    const view = { x: 0, y: -wall.inset - 5.05 * step, width: 10 * step, height: .1 * step };
    assert.ok(!render(wall, view, 500).ids.includes(grout));
});

void test('a stenciled wall retains the relief of the tiles under the lettering', () => {
    const sign = compose(stations.find(s => s.design.background === 'elmhurstHospital')!.design);
    const view = framing(sign, true);
    const plain = { ...sign, tiles: sign.tiles.filter(t => !t.stencil) };
    const ink = render(sign, view, 460, true);
    const blank = render(plain, view, 460, true);
    assert.deepEqual(ink.relief.data, blank.relief.data);
    assert.notDeepEqual(ink.pixels, blank.pixels);
    assert.equal(svg(sign, view, false), svg(plain, view, false));
    // In a vector file the wash must leave the underlying cuts visible.
    const pieces = svg(sign, view, true).match(/<polygon [^>]+>/g)!;
    const washes = pieces.filter((_, i) => sign.tiles[i].stencil);
    assert.ok(washes.length && washes.every(mark => Number(mark.match(/fill-opacity="([^"]+)"/)?.[1]) < 1));
    // A fixture drawn over a stenciled surface hides its pigment.
    // Cover all the marks with the wall to check the draw order.
    const covered = { ...sign, tiles: [...sign.tiles.filter(t => t.stencil), ...plain.tiles] };
    const behind = render(covered, view, 460, true);
    assert.ok(behind.pixels.every((value, i) => value === blank.pixels[i]));
});

void test('residue on installed glass leaves the painted pieces selectable and the cutout clean', () => {
    const mosaic = compose({ ...stations.find(s => s.design.background === 'blue')!.design, wear: 0 });
    const clean = { ...mosaic, tiles: mosaic.tiles.filter(t => typeof t.stencil !== 'object') };
    const view = framing(mosaic, true);
    assert.ok(clean.tiles.length < mosaic.tiles.length);
    assert.deepEqual(render(mosaic, view, 460).ids, render(clean, view, 460).ids);
    assert.equal(svg(mosaic, view, false), svg(clean, view, false));
    // With no wear the SVG must preserve the deposit's opacity.
    // Multiplying by a pale deposit would leave black lettering black.
    const installed = svg(mosaic, view, true);
    const mark = mosaic.tiles.find(tile => typeof tile.stencil === 'object')!.stencil;
    assert.ok(typeof mark === 'object');
    assert.ok(installed.includes(`fill-opacity="${mark.deposit}"`));
    assert.doesNotMatch(installed, /mix-blend-mode:multiply/);
});

void test('the Concourse exit stays in two complete courses when the main lettering wraps', () => {
    const design = stations.find(s => s.design.tablet === 'indBrick' && s.design.directions)!.design;
    for (const edit of [design, { ...design, line2: 'UPTOWN' }, { ...design, line2: 'UPTOWN', layout: 'subtitle' as const },
        { ...design, motif: 'beaver' as const }]) {
        const sign = compose(edit);
        const bed = sign.tiles.find(t => t.material === 'mortar')!;
        const courses = bed.shape.map(([, y]) => (y + sign.inset) / sign.wallTile.height);
        // Allow for the irregular hand-cut edge at each corner.
        assert.ok(courses.every(c => Math.abs(c - Math.round(c)) < .03));
        assert.equal(Math.round(Math.max(...courses) - Math.min(...courses)), 2);
    }
});

void test('wall lettering stays behind a low exit strip when the tablet and wall come from different stations', () => {
    // A Concourse Line exit leaves a shorter gap than the miniature at 14 St.
    const tablet = stations.find(s => s.design.tablet === 'indBrick' && s.design.directions)!.design;
    const sign = compose({ ...tablet, background: 'mini14' });
    const strip = sign.backing[1];
    const framed = render(sign, strip, 420, true);
    const cutout = render(sign, strip, 420, false);
    assert.ok(cutout.ids.some(id => sign.tiles[id]?.material === 'caption'));
    assert.ok(cutout.ids.every((id, i) => !sign.tiles[id] || id === framed.ids[i]));
});

void test('swapping walls preserves the painted foreground, transparent PNG pixels and SVG paths', () => {
    const design: Design = {
        ...initial, text: 'I', directions: [{ text: 'CENTRAL PARK', arrow: 'right' }],
        motif: 'monarch', paint: [{ tile: 42, color: '#be4131' }],
    };
    const plain = compose(design);
    const view = framing(plain, false);
    const pixels = render(plain, view, 256, false).pixels;
    const paths = svg(plain, view, false);
    for (const background of choices) {
        const result = compose({ ...design, background }, { margin: 5 });
        assert.ok(surrounds(result.wallArea, result.bounds), background);
        assert.deepEqual(framing(result, false), view, background);
        assert.deepEqual(render(result, view, 256, false).pixels, pixels, background);
        assert.equal(svg(result, view, false), paths, background);
        assert.deepEqual(result.tiles.filter(t => t.material !== 'wall')[42].rgb, [190, 65, 49], background);
    }
});

void test('old links keep their original tile and panel extensions, independently of wall paint', () => {
    const hash = '#v=1&name=PRINCE+ST&style=dual&palette=0&wear=0.4&wall=%23ddccbb';
    const original = readDesign(hash)!;
    assert.equal(backgroundFor(original), 'plain');
    const panel = readDesign('#v=1&name=72+ST&style=irt&palette=1&wear=0.4&tablet=panel')!;
    assert.equal(backgroundFor(panel), 'broadway');
    const plain: Design = { ...panel, background: 'plain' };
    assert.deepEqual(readDesign(new URL(editableLink(plain, url)).hash), plain);
    assert.ok(compose(panel).tiles.length > compose(plain).tiles.length);
    const selected = readDesign(hash + '&background=bleecker');
    assert.deepEqual(selected, { ...original, background: 'bleecker' });
    for (const invalid of ['', 'other', 'constructor', 'plain&background=prince']) {
        assert.equal(readDesign(hash + '&background=' + invalid), undefined);
    }
});

void test('Hudson Terminal fits the word AND on one square and keeps the letters independently paintable', () => {
    const preset = stations.find(s => s.design.background === 'hudsonTerminal')!.design;
    const squares = (design: Design) => compose(design, {}, false).tiles.filter(t => t.material === 'caption');
    assert.equal(squares(preset).length, 3);
    assert.equal(squares({ ...preset, text: 'SAND' }).length, 4);
    assert.equal(squares({ ...preset, tablet: 'indCaption' }).length, 7);

    // Square 4 follows the H and its three strokes. Paint the first stroke of the A.
    const link = editableLink({ ...preset, badge: 'WTC', paint: [{ tile: 5, color: '#dd9913' }] }, url);
    const saved = readDesign(new URL(link).hash)!;
    assert.equal(saved.badge, 'WTC');
    const sign = compose(saved, {}, false);
    assert.deepEqual(sign.tiles[5].rgb, [221, 153, 19]);
    assert.notDeepEqual(sign.tiles[6].rgb, sign.tiles[5].rgb);
    const retiled = compose({ ...saved, background: 'hudsonRetile' });
    assert.equal(svg(retiled, framing(retiled, false), false), svg(sign, framing(sign, false), false));
    assert.match(svg(retiled, framing(retiled, true), true), /stroke="#cdc7d6"/);
});

void test('a custom wall color reaches both sides of the Hudson Terminal repair', () => {
    const preset = stations.find(s => s.design.background === 'hudsonRetile')!.design;
    const { tiles, width } = compose({ ...preset, colors: { wall: '#00ff00' } });
    const replacements = tiles.filter(t => t.wallSurface === 'satin');
    assert.ok(replacements.some(t => t.x < 0) && replacements.some(t => t.x > width));
    assert.ok(replacements.every(t => t.rgb[1] > 240));
});

void test('the wire in the church passage keeps its position and finish in taller exports', () => {
    const preset = stations.find(s => s.design.background === 'churchWire')!.design;
    const wire = (height: number) => {
        const mosaic = compose(preset, { margin: 0, exact: { width: 2048, height } });
        // A wire drops from the sixth joint to the curb. Frame the
        // same small area below the letters in both compositions.
        const pitch = mosaic.wallTile.width;
        const view = { x: 5 * pitch, y: 5 * pitch, width: pitch, height: pitch };
        return render(mosaic, view, 192, true).pixels;
    };
    assert.deepEqual(wire(745), wire(915));
});

void test('unequal caption lines cover their full backing with aligned printable squares', () => {
    const sample = stations.find(s => s.name === 'Elmhurst Av · Tile caption')!.design;
    const mosaic = compose({ ...sample, line2: 'AVE' });
    const squares = mosaic.tiles.filter(t => t.material === 'caption');
    const columns = squares.filter(t => t.y < mosaic.height / 2);
    const lower = squares.filter(t => t.y >= mosaic.height / 2);
    assert.equal(columns.length, 8);
    assert.deepEqual(lower.map(t => t.shape[0]), columns.map(t => t.shape[3]));
    assert.equal((svg(mosaic, framing(mosaic, false), false).match(/<polygon /g) ?? []).length,
        mosaic.tiles.filter(t => t.material !== 'wall').length);
});

void test('a painted exit in an earlier shared link still lands on the original arrowhead', () => {
    const link = '#v=1&name=46TH+ST.&style=ind&palette=0&wear=0.3&background=purple&sign=48TH+ST&arrow=left&outer=%2349436c&paint=1q3f80001';
    const design = readDesign(link)!;
    assert.equal(design.tablet, undefined);
    const { tiles } = compose(design);
    const stroke = tiles.filter(t => t.material !== 'wall')[2235];
    assert.equal(stroke.material, 'ivory');
    assert.deepEqual(stroke.rgb, [248, 0, 1]);
    assert.equal(stroke.shape.length, 7);
});

void test('older 170 St links still paint the first dark glass piece and arrow tip on the original frame', () => {
    const design = readDesign('#v=1&name=170TH+ST.&style=ind&palette=4&wear=0.18&background=grandConcourse'
        + '&tablet=indSoldier&sign=170TH+ST&arrow=right&paint=26e30113.202a1ccf8')!;
    const face = compose(design).tiles.filter(tile => tile.material !== 'wall');
    assert.deepEqual(face.find(tile => tile.material === 'field')!.rgb, [227, 1, 19]);
    const point = face.at(-1)!;
    assert.equal(point.material, 'print');
    assert.deepEqual(point.rgb, [161, 204, 248]);
});

void test('a painted Penn Station link keeps the lettering from before the library tablet changed', () => {
    const design = readDesign('#v=1&name=34TH+STREET&style=ind&palette=3&wear=0.3&background=penn'
        + '&line=PENN.+STATION&layout=equal&field=%2378282c&outer=%2317171a&letter=%23f5edda&paint=51se01784')!;
    const firstLetter = compose(design).tiles.find(tile => tile.material === 'letter')!;
    assert.deepEqual(firstLetter.rgb, [224, 23, 132]);
});

void test('City Hall uses Roman brick across templates while honoring a custom wall color', () => {
    for (const { design } of stations) {
        assert.equal(colorsFor({ ...design, background: 'city' }).wall, '#b47b56');
    }
    assert.equal(colorsFor({ ...initial, background: 'city', colors: { wall: '#c68a66' } }).wall, '#c68a66');
});
