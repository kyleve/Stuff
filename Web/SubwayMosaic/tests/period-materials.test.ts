import assert from 'node:assert/strict';
import { test } from 'node:test';
import { canarsie } from '../src/mosaic/canarsie-stations.ts';
import { compose, framing } from '../src/mosaic/layout.ts';
import { cameraColumn, frameRaster, renderForCamera } from '../src/mosaic/camera.ts';
import { pixelGrid } from '../src/mosaic/raster.ts';
import { render, renderProof, renderSurface, tileRelief } from '../src/mosaic/render.ts';
import { stations } from '../src/mosaic/stations.ts';
import { broadwayNassau } from '../src/mosaic/studies/broadway-nassau.ts';
import { canalStreet } from '../src/mosaic/studies/canal-street.ts';
import { svg } from '../src/mosaic/svg.ts';
import { vintageExamples } from '../src/mosaic/vintage-stations.ts';
import { backgrounds, wallInfo, type Background } from '../src/mosaic/walls/catalog.ts';
import { softenDistance } from '../src/mosaic/walls/platform-depth.ts';
import { platformGlint, reflectionMap } from '../src/mosaic/walls/platform-light.ts';
import { devices } from '../src/rendering/size.ts';
import { rectangle } from '../src/rendering/geometry.ts';
import { initial, princeStreet, type Design } from '../src/mosaic/design.ts';

const end = vintageExamples.find(s => s.design.background === 'westEnd')!.design;
const woodside = vintageExamples.find(s => s.design.background === 'woodside')!.design;

void test('West End casts shadows across the windscreen and keeps the enamel independent of the bench', () => {
    const scene = compose(end);
    const view = framing(scene, true, 'wide');
    const lit = render(scene, view, 870);
    const illustration = compose({ ...end, look: 'illustration' });
    const diffuse = render(illustration, view, 870);
    const { tiles } = scene;
    let shadow = 0, sunlight = 0;
    for (let i = 0; i < lit.ids.length; i++) {
        const tile = tiles[lit.ids[i]];
        if (!tile || tile.material !== 'wall' || tile.y <= scene.height + 1) continue;
        const delta = lit.pixels[i * 4] - diffuse.pixels[i * 4];
        if (delta <= 2) shadow++;
        if (delta > 50) sunlight++;
    }
    assert.ok(shadow > 1000 && sunlight > 1000);
    assert.deepEqual(lit.ids, diffuse.ids);
    const grid = pixelGrid(view, 435, 150);
    const proof = renderProof(scene, grid, true);
    assert.deepEqual(proof.pixels, renderProof(illustration, grid, true).pixels);
    assert.notDeepEqual(proof.pixels, render(scene, view, 435).pixels);
});

void test('changing the platform leaves the isolated lettering and its transparency intact', () => {
    for (const { design, name } of vintageExamples) {
        const scene = compose(design);
        const isolated = render(scene, framing(scene, false), 360, false);
        const clean = compose({ ...design, background: 'plain' });
        assert.deepEqual(isolated.pixels, render(clean, framing(clean, false), 360, false).pixels, name);
    }
});

void test('enamel lettering shares its plate height and can still be individually painted', () => {
    const pieces = compose(end).tiles.filter(tile => tile.material !== 'wall');
    const ink = pieces.findIndex(tile => tile.material === 'letter');
    assert.ok(ink >= 0);
    const strokes = pieces.filter(tile => tile.material === 'letter');
    assert.ok(strokes.length > 1);
    for (const tile of strokes) assert.deepEqual(tile.rgb, [255, 247, 229]);
    const mosaic = compose({ ...end, paint: [{ tile: ink, color: '#ff0044' }] });
    const view = framing(mosaic, false);
    const model = render(mosaic, view, 900, false);
    const first = mosaic.tiles.findIndex(tile => tile.material !== 'wall');
    let red = 0;
    for (let i = 0; i < model.ids.length; i++) {
        if (model.ids[i] !== first + ink) continue;
        assert.ok(model.relief.data[2 * i] > 210);
        if (model.pixels[4 * i] - model.pixels[4 * i + 1] > 130) red++;
    }
    assert.ok(red > 100);
});

void test('visible light fixtures stay on their mounts across crops and disappear without the wall', () => {
    for (const background of Object.keys(backgrounds) as Background[]) {
        // Even a narrow sign with a wider second strip must leave
        // both tubes sitting on real hardware for every installation.
        const design: Design = {
            ...initial, background, text: 'I', directions: [{ text: 'CENTRAL PARK', arrow: 'right' }],
        };
        const source = wallInfo(design).fixture;
        if (!source) continue;
        const mosaic = compose(design);
        const view = framing(mosaic, true, 'wide');
        const shifted = { ...view, x: view.x + 11 };
        const { fixture } = tileRelief(mosaic, pixelGrid(view, 870, 300));
        assert.ok(fixture, background);
        const offset = source.offset ?? 0;
        assert.equal(fixture.center, mosaic.width / 2 + offset - view.x, background);
        // Each source should line up with a tube, even after
        // allowing for the slight irregularity of the cut corners.
        const separation = fixture.separation ?? 0;
        if (background === 'greenpointLanding') assert.ok(separation > 0);
        for (const side of [-1, 1]) {
            const x = view.x + fixture.center + side * fixture.period / 2;
            for (const offset of separation ? [-separation / 2, separation / 2] : [0]) {
                const y = -mosaic.inset - fixture.height + offset;
                assert.ok(mosaic.tiles.some(t => t.wallSurface === 'plaster' && Math.hypot(t.x - x, t.y - y) < .15), background);
            }
        }
        assert.equal(tileRelief(mosaic, pixelGrid(shifted, 1740, 600)).fixture?.center, fixture.center - 11);
        assert.equal(tileRelief(mosaic, pixelGrid(view, 870, 300), null).fixture, undefined);
    }
    const plain = compose(initial);
    assert.equal(tileRelief(plain, pixelGrid(framing(plain, true), 870, 300)).fixture, undefined);
});

void test('station lighting follows a crop and stays off the illustration', () => {
    for (const background of ['courtRamp', 'steinwayStairwell', 'grandStep'] as const) {
        const design: Design = { ...initial, background, look: 'realistic' };
        const mosaic = compose(design);
        const view = framing(mosaic, true, 'wide');
        const shifted = { ...view, x: view.x + 11, y: view.y - 7 };
        const original = tileRelief(mosaic, pixelGrid(view, 870, 300)).illumination;
        const crop = tileRelief(mosaic, pixelGrid(shifted, 1740, 600)).illumination;
        assert.ok(original && crop);
        const lamps = background === 'courtRamp' ? ['key', 'fill'] as const : ['key', 'fill', 'bounce'] as const;
        for (const lamp of lamps) {
            const before = original[lamp], after = crop[lamp];
            assert.ok(before && after);
            assert.ok(Math.abs(before.x - after.x - 11) < 1e-6);
            assert.ok(Math.abs(before.y - after.y + 7) < 1e-6);
        }
        if (background === 'grandStep') {
            assert.ok(original.shade && crop.shade);
            assert.ok(Math.abs(original.shade.y - crop.shade.y + 7) < 1e-6);
            assert.equal(original.shade.radius, crop.shade.radius);
        }
        const grid = pixelGrid(view, 870, 300);
        const cutout = tileRelief(mosaic, grid, null);
        const plain = compose({ ...initial, look: 'realistic' });
        assert.deepEqual(cutout.illumination, tileRelief(plain, grid, null).illumination);
        assert.notDeepEqual(cutout.illumination, original);
        const illustration = compose({ ...design, look: 'illustration' });
        assert.equal(tileRelief(illustration, pixelGrid(view, 870, 300)).illumination, undefined);
    }
});

void test('changing the tablet finish leaves the surrounding glass and mortar intact', () => {
    // Hold the geometry fixed to compare the same strip of Prince St glass.
    const scene = compose({ ...princeStreet, style: 'ind', look: 'illustration' });
    const strip = { x: scene.width / 2, y: scene.wallArea.y + 1, width: 8, height: 4 };
    const plain = render(scene, strip, 64);
    assert.ok(plain.ids.some(id => scene.tiles[id]?.wallSurface === 'smalti'));
    for (const tablet of ['indUnderpassLeft', 'indMuseum', 'indPenn'] as const) {
        const result = render({ ...scene, design: { ...scene.design, tablet } }, strip, 64);
        assert.ok(result.relief.data.every((n, i) => n === plain.relief.data[i]), tablet);
        assert.ok(result.pixels.every((n, i) => n === plain.pixels[i]), tablet);
    }
});

void test('a tight crop preserves the grain, bevels and reflections right up to its edges', () => {
    const mosaic = compose({ ...initial, text: 'SPRING ST.', style: 'ind', tablet: 'indSpring', background: 'springSouth' });
    // Both views use four pixels per wall unit. The wider image sees
    // the neighbors above the stripe and beside the left edge of the S.
    const tight = render(mosaic, { x: -12, y: -16, width: 48, height: 32 }, 192);
    const wide = render(mosaic, { x: -17, y: -21, width: 58, height: 42 }, 232);
    function compare(rows: Uint8ClampedArray | Uint32Array, reference: Uint8ClampedArray | Uint32Array) {
        const channels = rows.length / (tight.width * tight.height);
        for (let y = 0; y < tight.height; y++) {
            const start = (y + 20) * wide.width + 20;
            assert.deepEqual(
                rows.subarray(y * tight.width * channels, (y + 1) * tight.width * channels),
                reference.subarray(start * channels, (start + tight.width) * channels),
            );
        }
    }
    compare(tight.ids, wide.ids);
    compare(tight.pixels, wide.pixels);
    compare(tight.relief.data, wide.relief.data);
    assert.ok(tight.relief.reflection && wide.relief.reflection);
    compare(tight.relief.reflection.data, wide.relief.reflection.data);
});

void test('an image split across textures preserves the blur behind the Bushwick pillar and every brush target', () => {
    const mosaic = compose(canarsie.find(s => s.design.background === 'bushwickPier')!.design);
    const grid = pixelGrid({ x: -16, y: -22, width: 32.25, height: 40.75 }, 129, 163);
    const photo = renderForCamera(mosaic, grid, true, 128, true);
    const wide = render(mosaic, { x: -20, y: -26, width: 40.25, height: 48.75 }, 161);
    const visible = new Uint8ClampedArray(photo.width * photo.height * 4);
    for (const { width, height, pixels, target, margin } of photo.parts) {
        assert.ok(width <= 128 && height <= 128);
        for (let row = 0; row < target.height; row++) {
            const start = 4 * ((row + margin) * width + margin);
            visible.set(pixels.subarray(start, start + target.width * 4), 4 * ((row + target.y) * photo.width + target.x));
        }
    }
    for (let row = 0; row < 163; row++) {
        const start = row * 129, reference = (16 + row) * wide.width + 16;
        assert.deepEqual(visible.subarray(4 * start, 4 * (start + 129)), wide.pixels.subarray(4 * reference, 4 * (reference + 129)));
        assert.deepEqual(photo.ids?.subarray(start, start + 129), wide.ids.subarray(reference, reference + 129));
    }
});

void test('uneven preview columns preserve the full wall grid, lamp reflections and brush indices', () => {
    const design: Design = { ...princeStreet, look: 'realistic' };
    const { mosaic, grid } = frameRaster({ design, wall: true, width: 413, preview: 'wide' }, 'raster');
    const whole = renderForCamera(mosaic, grid, true, 2048, true);
    const reference = whole.parts[0];
    let left = 0;
    for (let index = 0; index < 3; index++) {
        const column = renderForCamera(mosaic, cameraColumn(grid, { index, count: 3 }), true, 2048, true);
        const part = column.parts[0];
        assert.ok(part.relief.reflection && reference.relief.reflection);
        // Include the overlap. The shader samples neighboring pixels
        // outside the visible column to shade the last bevel.
        for (let y = 0; y < part.height; y++) {
            const a = y * part.width, b = y * reference.width + left;
            assert.deepEqual(part.pixels.subarray(4 * a, 4 * (a + part.width)), reference.pixels.subarray(4 * b, 4 * (b + part.width)));
            assert.deepEqual(part.relief.data.subarray(2 * a, 2 * (a + part.width)), reference.relief.data.subarray(2 * b, 2 * (b + part.width)));
            assert.deepEqual(part.relief.reflection.data.subarray(a, a + part.width), reference.relief.reflection.data.subarray(b, b + part.width));
        }
        for (let y = 0; y < column.height; y++) {
            const a = y * column.width, b = y * whole.width + left;
            assert.deepEqual(column.ids!.subarray(a, a + column.width), whole.ids!.subarray(b, b + column.width));
        }
        left += column.width;
    }
    assert.equal(left, whole.width);
});

void test('a hidden frieze cannot change the sampling of a transparent tablet', () => {
    const tablet = compose(princeStreet, {}, false);
    const whole = compose(princeStreet);
    // The frieze has smaller pieces. At four pixels per name tile
    // the visible wall would use an extra sample in each direction.
    const grid = pixelGrid({ x: 0, y: 0, width: 32, height: 20 }, 128, 80);
    assert.deepEqual(renderProof(whole, grid, false).pixels, renderProof(tablet, grid, false).pixels);
});

void test('widening a Canal Street export keeps the same fine glass samples at fractional scale', () => {
    const design = canalStreet.find(s => s.design.background === 'canalExpress')!.design;
    // Both frames fit the height exactly. This puts the narrowest
    // pieces on the boundary between two sampling densities.
    function exposure(width: number) {
        const mosaic = compose(design, { exact: { width, height: 294 }, margin: 2.5 });
        const grid = pixelGrid(framing(mosaic, true), width, 294);
        return renderForCamera(mosaic, grid, true, 2048).parts[0];
    }
    const tight = exposure(568), wide = exposure(572);
    for (let row = 0; row < 294; row++) {
        const start = 4 * ((tight.margin + row) * tight.width + tight.margin);
        const reference = 4 * ((wide.margin + row) * wide.width + wide.margin + 2);
        assert.deepEqual(tight.pixels.subarray(start, start + 568 * 4), wide.pixels.subarray(reference, reference + 568 * 4));
    }
});

void test('the paving below a Fulton Street panorama shades the edge of the PNG and its smaller preview', () => {
    const station = broadwayNassau.find(s => s.design.background === 'fultonReturn')!;
    const design = { ...station.design, fullPlatform: true } as const;
    for (const [width, height, longEdge] of [[620, 155, 620], [3840, 962, 1024]]) {
        const exact = { width, height };
        const { mosaic, grid } = frameRaster({ design, wall: true, width: longEdge, frame: { exact, margin: 0 } }, 'raster');
        // The first slab starts less than a pixel below the frame.
        // Keep the camera still and lay six extra courses as a control.
        const wide = compose(design, { exact, margin: 6 });
        const [a] = renderForCamera(mosaic, grid, true, 2048).parts;
        const [b] = renderForCamera(wide, grid, true, 2048).parts;
        assert.deepEqual(a.pixels, b.pixels);
        assert.deepEqual(a.relief.data, b.relief.data);
    }
});

void test('a beam whose center is outside a 50 Street export still covers the edge of the wall', () => {
    const { design } = stations.find(s => s.design.background === 'fiftyTrack')!;
    const exact = { width: 6400, height: 2013 };
    const { mosaic, grid } = frameRaster({ design, wall: true, width: exact.width, frame: { exact, margin: 0 } }, 'raster');
    // Sample just the right edge at the download resolution.
    const edge = { ...grid, x: grid.x + (grid.columns - 18) / grid.pitch, columns: 18, rows: 64 };
    const wide = compose(design, { exact, margin: 6 });
    const wall = wallInfo(design);
    assert.deepEqual(renderSurface(mosaic, edge, wall).pixels, renderSurface(wide, edge, wall).pixels);
});

void test('the beams above a tight Wall St download still shade and stain the top course', () => {
    const { design } = stations.find(s => s.name === 'Wall St')!;
    const { mosaic } = frameRaster({ design, wall: true, width: 4096, frame: { margin: 0 } }, 'raster');
    const wider = compose(design, { margin: 2 });
    const strip = { ...framing(mosaic, true), height: 10 };
    const tight = render(mosaic, strip, 640);
    const reference = render(wider, strip, 640);
    assert.ok(tight.pixels.every((value, i) => value === reference.pixels[i]));
});

void test('the ceiling above the grilles meets the same course in PNG and SVG phone wallpapers', () => {
    const { design } = stations.find(s => s.design.background === 'heightsGrilles' && s.design.text.startsWith('155'))!;
    const frame = { wallpaper: devices.phone, margin: 0 };
    const { mosaic, grid } = frameRaster({ design, wall: true, width: 4096, frame }, 'raster');
    const ceiling = { ...grid, y: grid.y + 1036 / grid.pitch, rows: 24 };
    const vector = compose(design, frame);
    assert.deepEqual(renderProof(mosaic, ceiling, true).pixels, renderProof(vector, ceiling, true).pixels);
});

void test('a phone proof covers the last row even when the short side rounds down', () => {
    const { design } = broadwayNassau.find(s => s.design.background === 'fultonReturn')!;
    const { mosaic, grid } = frameRaster({ design, wall: true, width: 144, frame: { wallpaper: devices.phone, margin: 0 } }, 'proof');
    const wide = compose(design, { wallpaper: devices.phone, margin: 6 });
    assert.deepEqual(renderProof(mosaic, grid, true).pixels, renderProof(wide, grid, true).pixels);
});

void test('a slanted reflection keeps its position in wall squares across crops and resolutions', () => {
    const design = { ...initial, style: 'ind', tablet: 'indCrosstownCaption', background: 'vanAlst', text: '21' } as const;
    const mosaic = compose(design);
    const view = framing(mosaic, true, 'compact');
    const crop = { ...view, x: view.x + 8, y: view.y + 13 };
    const full = tileRelief(mosaic, pixelGrid(view, 540, 300));
    const detail = tileRelief(mosaic, pixelGrid(crop, 1080, 600));
    assert.ok(full.band && detail.band);
    assert.ok(Math.abs(full.band.center - detail.band.center - 8) < 1e-6);
    assert.equal(full.band.spread, detail.band.spread);
    assert.equal(full.band.slope, detail.band.slope);
    assert.equal(detail.top - full.top, 13);
    assert.equal(tileRelief(mosaic, pixelGrid(view, 540, 300), null).band, undefined);
    const dark = compose({ ...design, overhead: 0 });
    assert.equal(tileRelief(dark, pixelGrid(view, 540, 300)).stripPower, 0);
});

void test('opposite platform reflections need a visible wall, light and glossy glass', () => {
    const design = { ...initial, style: 'ind', background: 'greenpointPlatform', tablet: 'indGreenpoint' } as const;
    const mosaic = compose(design);
    const view = framing(mosaic, true, 'wide');
    const lit = render(mosaic, view, 540, true, 186);
    assert.equal(lit.relief.reflection?.data.length, 540 * 186);
    assert.ok(lit.relief.reflection.data.some(value => value > 0));
    assert.equal(tileRelief(mosaic, pixelGrid(view, 540, 186), null).reflection, undefined);
    for (const change of [{ overhead: 0 }, { look: 'illustration' }, { gloss: 0 }, { background: 'plain' }] as const) {
        const other = compose({ ...design, ...change });
        assert.equal(tileRelief(other, pixelGrid(view, 540, 186)).reflection, undefined);
    }
});

void test('a glass sign on a Chambers wall still responds to the overhead slider', () => {
    const mosaic = compose({ ...initial, style: 'ind', background: 'chambersStep', tablet: 'indChurchLeft', text: 'CHURCH' });
    // Exclude both porcelain sides so a reflection on the wall alone cannot pass.
    const view = { x: mosaic.inset, y: 0, width: mosaic.width - 2 * mosaic.inset, height: mosaic.height };
    const light = (overhead: number) =>
        render({ ...mosaic, design: { ...mosaic.design, overhead } }, view, 192, true);
    const dark = light(0);
    const lit = light(1);
    assert.ok(lit.pixels.some((value, i) => value > dark.pixels[i]) || lit.relief.reflection?.data.some(Boolean));
});

void test('small glass keeps the same share of grout as the grid shrinks to one pixel per piece', () => {
    const scene = compose({ ...initial, style: 'ind', tablet: 'indName', text: '46TH ST.', wear: 0 });
    const tile = scene.tiles.find(t => t.material === 'field')!;
    assert.ok(tile.glass);
    const unit = tile.glass.pitch;
    // Compare light and dark grout on a regular grid. Each side gives
    // up 5% of its span to the joint, including both axes at a corner.
    const tiles = Array.from({ length: 16 * 16 }, (_, i) => {
        const x = (i % 16) * unit, y = Math.floor(i / 16) * unit;
        return { ...tile, x: x + unit / 2, y: y + unit / 2, shape: rectangle(x, y, unit, unit), glass: { pitch: unit, joint: .1 } };
    });
    const view = { x: unit, y: unit, width: 14 * unit, height: 14 * unit };
    for (const width of [14, 37, 91]) {
        const grid = (grout: string) =>
            renderProof({ ...scene, tiles, design: { ...scene.design, grout } }, pixelGrid(view, width, width), false);
        const white = grid('#e00000'), black = grid('#100000');
        let response = 0;
        for (let i = 0; i < white.pixels.length; i += 4) response += white.pixels[i] - black.pixels[i];
        const area = response / (width * width * (0xe0 - 0x10));
        assert.ok(Math.abs(area - (1 - .9 ** 2)) < .02, String(area));
    }
});

void test('a narrow glass cut contributes color whether the brush hits it or the field', () => {
    const mosaic = compose({ ...initial, style: 'ind', tablet: 'indName', text: 'A', wear: 0 });
    const field = mosaic.tiles.find(t => t.material === 'field')!;
    const letter = mosaic.tiles.find(t => t.material === 'letter')!;
    // The first crop catches a sliver on the left. In the second the
    // brush lands on a stroke between all four color samples.
    for (const [size, x, width, hit] of [[1, -.6, .4, 0], [.25, -.025, .05, 1]]) {
        const view = { x: -size / 2, y: -size / 2, width: size, height: size };
        const sample = (red: number) => renderProof({ ...mosaic, tiles: [
            { ...field, x: 0, y: 0, shape: rectangle(-1, -1, 2, 2) },
            { ...letter, x: x + width / 2, y: 0, shape: rectangle(x, -1, width, 2), rgb: [red, 0, 0] },
        ] }, pixelGrid(view, 1, 1), false);
        const red = sample(240), black = sample(0);
        assert.equal(red.ids[0], hit);
        assert.ok(red.pixels[0] > black.pixels[0] + 10);
    }
});

void test('SVG measures glass joints on the field, letters and the smaller Museum exit', () => {
    for (const [tablet, field, letter] of [
        ['indGuideLeft', .119, .074], ['indCrosstown', .128, .058], ['indMuseumGlass', .102, .08],
    ] as const) {
        const scene = compose({ ...initial, style: 'ind', tablet, text: 'CLINTON-', line2: 'WASHINGTON AV.',
            directions: [{ text: 'MUSEUM', arrow: 'left' }] });
        const shapes = svg(scene, framing(scene, false), false).match(/<polygon[^>]*>/g)!;
        const cuts = scene.tiles.filter(t => t.material !== 'wall');
        for (const material of ['field', 'letter']) {
            const i = cuts.findLastIndex(piece => piece.material === material);
            const width = material === 'field' ? field : letter;
            assert.ok(shapes[i].includes('stroke-width="' + width + '"'), tablet + ' ' + material);
        }
    }
});

void test('a ceramic plaque beside the Museum exit leaves the caption at the glass height', () => {
    const scene = compose({ ...initial, style: 'ind', tablet: 'indMuseumGlass', motif: 'beaver',
        directions: [{ text: 'MUSEUM', arrow: 'left' }] });
    const exit = scene.tiles.find(t => t.glass && t.y > scene.height + scene.inset)!;
    const view = { x: exit.x - 1, y: exit.y - 1, width: 2, height: 2 };
    const { ids, relief } = render(scene, view, 60, false);
    // The flat bed of a ceramic plaque is recessed below the glass.
    assert.ok(ids.some((id, i) => scene.tiles[id]?.glass && relief.data[2 * i] > 210));
});

void test('an end-on lamp can reach the wall outside the horizontal strip without lighting a satin tile or panel', () => {
    const mosaic = compose({ ...initial, gloss: 1 });
    const light = {
        target: 'platform', main: {
            course: 2, power: 1, span: { center: 6, radius: 3 },
            pairs: [{ top: [0, -5], bottom: [0, -3], separation: .6, power: 1 }],
        },
        second: { course: 2, power: 1, span: { center: 5, radius: 1 }, panelColor: [.2, .8, 1] },
    } as const;
    const map = reflectionMap(light, 3);
    const glint = platformGlint(mosaic, light, 1, map);
    const tile = { ...mosaic.tiles[0], material: 'wall', gloss: 1, tiltX: 0, tiltY: 0 } as const;
    const x = mosaic.width / 2;
    const y = -mosaic.inset - 4 * mosaic.wallTile.height;
    glint(0, tile, x, y, 0, 0, 0, 0, false, 1);
    glint(1, { ...tile, wallSurface: 'satin' }, x, y, 0, 0, 0, 0, false, 1);
    glint(2, tile, x, y - 2 * mosaic.wallTile.height, 0, 0, 0, 0, false, 1);
    assert.ok(map.data[0] > 0);
    assert.ok(map.data.subarray(1).every(value => !value));
});

void test('a lamp reflected on glass can fall outside the panel or share a piece with its colored image', () => {
    const mosaic = compose({ ...initial, gloss: 1 });
    const light = {
        target: 'platform', diffuserHeight: 4, main: { course: -4, power: 1 },
        second: { course: 3, power: 3, heightScale: .25, panelColor: [1, .49, .01] },
        glassSpots: [{ center: 0, course: 3, spreadX: 1, spreadY: 2, power: 1 }],
    } as const;
    const map = reflectionMap(light, 3);
    const glint = platformGlint(mosaic, light, 1, map);
    const tile = { ...mosaic.tiles[0], material: 'field', gloss: 1, tiltX: 0, tiltY: 0 } as const;
    const x = mosaic.width / 2;
    const y = 3 * mosaic.wallTile.height - mosaic.inset;
    glint(0, tile, x, y, 0, 0, 0, 0, true, 1);
    glint(1, tile, x, y + mosaic.wallTile.height, 0, 0, 0, 0, true, 1);
    glint(2, { ...tile, material: 'wall' }, x, y + mosaic.wallTile.height, 0, 0, 0, 0, false, 1);
    const [lamp, panel, beyond, spill, porcelain, tint] = map.data;
    assert.ok(lamp && panel && lamp + panel === 255);
    assert.ok(beyond && !spill);
    assert.equal(porcelain + tint, 0);
});

void test('a bright lamp and panel share the available reflection in proportion to their intensities', () => {
    const mosaic = compose({ ...initial, gloss: 1 });
    const light = {
        target: 'platform', diffuserHeight: 1.32, main: { course: 0, power: 10 },
        second: { course: 0, power: 30, panelColor: [.2, .8, 1] },
    } as const;
    const map = reflectionMap(light, 1);
    const glint = platformGlint(mosaic, light, 1, map);
    const tile = { ...mosaic.tiles[0], gloss: 1, tiltY: 0 };
    glint(0, tile, 0, -mosaic.inset, 0, 0, 0, 0, false, 1);
    assert.deepEqual([...map.data], [64, 191]);
});

void test('the outdoor sky has no fluorescent reflection or tile joints', () => {
    const mosaic = compose(woodside);
    const view = framing(mosaic, true, 'wide');
    const { pixels, relief } = render(mosaic, view, 870, true, 300);
    assert.equal(relief.stripPower, 0);
    assert.ok(relief.illumination);
    assert.ok(tileRelief(compose(initial), pixelGrid(view, 870, 300)).stripPower > 0);
    const pink = compose({ ...woodside, colors: { ...woodside.colors, wall: '#ff7799' } });
    const tinted = render(pink, view, 870, true, 300);
    // Sample the uninterrupted sky to the left of the lamp post.
    const row = Math.round((-1.54 - view.y) * relief.pitch);
    for (let offset = -8; offset <= 8; offset++) {
        const i = (row + offset) * 870 + 65;
        assert.equal(relief.data[i * 2 + 1], 255);
        assert.ok(pixels[i * 4 + 2] > pixels[i * 4] + 20);
        assert.ok(tinted.pixels[i * 4] > tinted.pixels[i * 4 + 2] + 20);
    }
});

void test('distant colors soften within each gap between posts, in either direction', () => {
    const scene = compose(woodside);
    const far = scene.tiles.findIndex(t => t.material === 'wall' && t.elevation < .5);
    const post = scene.tiles.findIndex(t => t.material === 'wall' && t.elevation >= .5);
    const letter = scene.tiles.findIndex(t => t.material === 'letter');
    for (const id of [far, post, letter]) assert.ok(id >= 0);
    const ids = Uint32Array.of(far, far, post, far, far, letter, far);
    for (const width of [1, ids.length]) {
        const pixels = new Uint8ClampedArray([0, 80, 10, 220, 200, 70, 160].flatMap(v => [v, v, v, 255]));
        const expected = new Uint8ClampedArray([40, 40, 10, 210, 210, 70, 160].flatMap(v => [v, v, v, 255]));
        const height = ids.length / width;
        const stride = width + 2, first = stride + 1;
        const padded = new Uint32Array(stride * (height + 2)).fill(post);
        for (let y = 0; y < height; y++) padded.set(ids.subarray(y * width, (y + 1) * width), first + y * stride);
        const original = padded.slice();
        softenDistance(scene, { ids: padded, first, stride }, pixels, width, height, 6);
        assert.deepEqual(pixels, expected);
        assert.deepEqual(padded, original);
    }
});

void test('the grout color follows the shared cut without tracing each painted stroke', () => {
    const { design } = vintageExamples.find(s => s.design.background === 'pier23')!;
    const red = compose({ ...design, grout: '#ff0000' });
    const blue = compose({ ...design, grout: '#0000ff' });
    const view = framing(red, false);
    const a = render(red, view, 1120, false), b = render(blue, view, 1120, false);
    const [, top, bottom] = red.tiles.find(tile => tile.material === 'field')!.shape;
    const scale = view.width / a.width;
    let seam = 0;
    for (let i = 0; i < a.ids.length; i++) {
        const y = view.y + (Math.floor(i / a.width) + .5) * scale;
        const x = view.x + (i % a.width + .5) * scale;
        if (Math.min(x, y, red.width - x, red.height - y) < .5) continue;
        const at = top[0] + (bottom[0] - top[0]) * (y - top[1]) / (bottom[1] - top[1]);
        const delta = a.pixels[4 * i] - b.pixels[4 * i];
        if (Math.abs(x - at) < .05) {
            assert.ok(delta > 150);
            seam++;
        } else if (Math.abs(x - at) > .25) assert.equal(delta, 0);
    }
    assert.ok(seam > 1000);
});

void test('the accent color reaches all four screw heads on worn plates', () => {
    for (const background of ['westFourth', 'continental']) {
        const { design } = vintageExamples.find(s => s.design.background === background)!;
        const scene = compose(design);
        const view = framing(scene, false);
        const color = compose({ ...design, colors: { ...design.colors, accent: '#ff0099' } });
        assert.equal(color.tiles.filter(t => t.material === 'accent').length, 4);
        assert.notEqual(svg(scene, view, false), svg(color, view, false));
        assert.notDeepEqual(render(scene, view, 360, false).pixels, render(color, view, 360, false).pixels);
    }
});
