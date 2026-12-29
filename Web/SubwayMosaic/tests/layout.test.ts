import assert from 'node:assert/strict';
import { test } from 'node:test';
import { initial, maxLength, type Design } from '../src/mosaic/design.ts';
import { balanceLines, compose, framing, type Mosaic, type View } from '../src/mosaic/layout.ts';
import { render } from '../src/mosaic/render.ts';
import { devices, dimensions } from '../src/rendering/size.ts';

const coney: Design = {
    ...initial, style: 'irt', text: 'CONEY ISLAND', line2: 'STILLWELL AV', layout: 'subtitle',
    directions: [{ text: 'BEACH', arrow: 'left' }, { text: 'TRAINS', arrow: 'right' }],
};
const museum: Design = {
    ...initial, style: 'ind', text: '81ST ST.·MUSEUM OF', line2: 'NATURAL HISTORY.', layout: 'equal',
    directions: [{ text: 'MUSEUM', arrow: 'left' }], motif: 'monarch',
};

void test('balance favors word breaks nearest the measured center and respects both line limits', () => {
    assert.deepEqual(balanceLines('WW I III IIII IIII', museum), ['WW I', 'III IIII IIII']);
    for (const tablet of ['indCaption', 'indSpaced', 'indFramed'] as const) {
        assert.deepEqual(balanceLines('WW I III IIII IIII', { style: 'ind', tablet }), ['WW I III', 'IIII IIII']);
    }
    assert.deepEqual(balanceLines('BAY RIDGE AVE', { style: 'dual', tablet: 'interlocked' }), ['BAY', 'RIDGE AVE']);
    assert.deepEqual(balanceLines('BAY RIDGE AVE', { style: 'dual', tablet: 'trackside' }), ['BAY RIDGE', 'AVE']);
    assert.deepEqual(balanceLines('MADISON SQUARE GARDEN', { style: 'ind', tablet: 'indGardenLeft' }), ['MADISON SQUARE', 'GARDEN']);
    // An inline arrow takes the room of a short word on the first line.
    assert.deepEqual(balanceLines('WEST FOURTH STREET', { style: 'ind', tablet: 'indInlineRight' }), ['WEST', 'FOURTH STREET']);
    for (const layout of ['equal', 'subtitle'] as const) {
        assert.deepEqual(balanceLines('AVENUE X', { style: 'ind', tablet: 'indInlineRight' }, layout), ['AVENUE', 'X']);
    }
    const arrow = { style: 'ind', tablet: 'indTransferLeft' } as const;
    assert.deepEqual(balanceLines('NEW YORK ROAD', arrow), ['NEW YORK', 'ROAD']);
    assert.deepEqual(balanceLines('NEW YORK ROAD', arrow, 'subtitle'), ['NEW', 'YORK ROAD']);
    assert.deepEqual(balanceLines('MT EDEN AVE', { style: 'ind', tablet: 'indMetropolitan' }, 'subtitle'), ['MT EDEN', 'AVE']);
    const hudson = { style: 'ind', tablet: 'indHudson' } as const;
    assert.deepEqual(balanceLines('H AND M WTC', hudson), ['H AND M', 'WTC']);
    assert.deepEqual(balanceLines('AND', hudson), ['AND', '']);
    assert.deepEqual(balanceLines('WORLD TRADE CENTER', { style: 'ind', tablet: 'indMarker' }), ['WORLD', 'TRADE CENTER']);
    assert.deepEqual(balanceLines('81ST ST.·MUSEUM OF NATURAL HISTORY.', museum), [museum.text, museum.line2]);
    assert.deepEqual(balanceLines('  Coney   Island ', coney), ['Coney', 'Island']);
    assert.deepEqual(balanceLines('X', initial), ['X', '']);
    const full = 'W'.repeat(maxLength) + 'I'.repeat(maxLength);
    assert.deepEqual(balanceLines(full, initial), ['W'.repeat(maxLength), 'I'.repeat(maxLength)]);
});

void test('both lines can use the full cap height, or shrink only the subtitle', () => {
    for (const style of ['irt', 'dual', 'ind'] as const) {
        for (const layout of ['equal', 'subtitle'] as const) {
            const { tiles, width, height } = compose({ ...initial, text: 'HH', line2: 'HH', style, layout });
            const letters = tiles.filter(t => t.material === 'letter' && t.x > 0 && t.x < width && t.y > 0 && t.y < height);
            function capHeight(top: boolean) {
                const ys = letters.filter(t => (t.y < 22) === top).flatMap(t => t.shape.map(([, y]) => y));
                return Math.max(...ys) - Math.min(...ys);
            }
            assert.ok(Math.abs(capHeight(true) - 16) < 0.2);
            const bottom = layout === 'equal' ? 16 : style === 'ind' ? 16 * 2 / 3 : 10;
            assert.ok(Math.abs(capHeight(false) - bottom) < 0.2);
        }
    }
});

void test('the arrowheads move independently of the name and an unmarked strip loses both arrows', () => {
    for (const style of ['irt', 'dual', 'ind'] as const) {
        const base = compose({ ...initial, style });
        const tablet = base.tiles.filter(t => t.material !== 'wall');
        const strips = (['left', 'right', 'both', 'none'] as const).map(arrow => {
            const sign = compose({ ...initial, style, directions: [{ text: 'EXIT', arrow }] });
            const foreground = sign.tiles.filter(t => t.material !== 'wall');
            assert.deepEqual(foreground.slice(0, tablet.length), tablet);
            return foreground.slice(tablet.length);
        });
        const [left, right, both, none] = strips;
        assert.ok(none.length > 0 && both.length > none.length);
        assert.notDeepEqual(left, right);
        assert.notDeepEqual(both, right);
    }
});

void test('both arrows stay lit when a long strip extends far past a single initial', () => {
    const label = { text: 'W'.repeat(16), arrow: 'both' as const };
    const sign = compose({ ...initial, text: 'I', directions: [label, label], wear: 0 });
    const { width, pixels } = render(sign, framing(sign, false), 1280, false);
    // Only the arrowheads use ivory at the outer ends of the transparent crop.
    let left = 0, right = 0;
    for (let i = 0; i < pixels.length; i += 4) {
        const x = (i / 4) % width;
        if (pixels[i] > 160 && pixels[i + 1] > 160 && pixels[i + 2] > 160) {
            if (x < width * 0.05) left++;
            if (x > width * 0.95) right++;
        }
    }
    assert.ok(left > 100 && right > 100, `Bright pixels per arrow: ${left}, ${right}`);
});

void test('a transparent export keeps the joints inside the tablet opaque', () => {
    const sign = compose(initial);
    const view = framing(sign, false);
    const { width, height, pixels } = render(sign, view, 2048, false);
    const margin = Math.ceil(width / view.width);
    let holes = 0;
    for (let y = margin; y < height - margin; y++) {
        for (let x = margin; x < width - margin; x++) {
            if (pixels[4 * (y * width + x) + 3] !== 255) holes++;
        }
    }
    assert.equal(holes, 0);
});

void test('the two signs have separate grout beds with transparent space between them', () => {
    const sign = compose({ ...initial, directions: [{ text: 'EXIT', arrow: 'left' }] });
    const view = framing(sign, false);
    // Lift the tiles to inspect the grout, including spots normally covered by a tile.
    const { width, pixels } = render({ ...sign, tiles: [] }, view, 640, false);
    const column = Math.floor(width / 2);
    const alpha = (y: number) => pixels[4 * (column + width * Math.floor((y - view.y) * width / view.width)) + 3];
    assert.equal(alpha(sign.height / 2), 255);
    assert.equal(alpha(sign.height + sign.inset + 6), 0);
    assert.equal(alpha(view.y + view.height - 3), 255);
});

void test('the second inlaid stripe clears the first line’s descenders', () => {
    const design: Design = { ...initial, text: 'QUEENS,', style: 'ind', tablet: 'indLow', background: 'portAuthority' };
    const first = compose(design).tiles.filter(t => t.material === 'letter');
    const bottom = Math.max(...first.flatMap(t => t.shape.map(([, y]) => y)));
    const sign = compose({ ...design, line2: 'QUEENS,', layout: 'equal' });
    assert.ok(bottom < sign.backing[1].y);
    assert.deepEqual(sign.tiles.filter(t => t.material === 'letter').slice(0, first.length), first);
});

void test('a transparent inlay keeps the parts of letters outside the stripe and leaves the wall behind', () => {
    const design: Design = { ...initial, text: '59', style: 'ind', tablet: 'indInlay', background: 'columbusCircle' };
    const sign = compose(design);
    const view = framing(sign, false);
    const { pixels, width } = render(sign, view, 240, false);
    // At the crown of the 9 the cut extends past the band into open air.
    const row = pixels.subarray(width * 4 * 8, width * 4 * 9);
    const alpha = row.filter((_, index) => index % 4 === 3);
    assert.ok(alpha.includes(255) && alpha.includes(0));
    const swapped = compose({ ...design, background: 'city' });
    assert.deepEqual(render(swapped, view, 240, false).pixels, pixels);
});

function fits(mosaic: Mosaic, view: View) {
    for (const tile of mosaic.tiles) {
        if (tile.material === 'wall') continue;
        for (const [x, y] of tile.shape) {
            assert.ok(x >= view.x && x <= view.x + view.width + 1e-8);
            assert.ok(y >= view.y && y <= view.y + view.height + 1e-8);
        }
    }
}

void test('exact phone dimensions keep tall designs below the clock', () => {
    const screen = { width: 1170, height: 2532 };
    const phone = compose({ ...initial, text: 'I', line2: 'I', motif: 'monogram' }, { wallpaper: devices.phone, exact: screen });
    const view = framing(phone, true);
    fits(phone, view);
    assert.ok(phone.bounds.y > view.y + view.height / 3);
    assert.deepEqual(dimensions(view, 2532), screen);
});

void test('all crops include the sign, arrows and artwork even when directions overhang a short name', () => {
    for (const design of [museum, coney, { ...coney, text: 'I', line2: 'I', motif: 'bridge' as const }]) {
        const ordinary = compose(design);
        const phone = compose(design, { wallpaper: devices.phone });
        assert.deepEqual(ordinary.tiles.filter(t => t.material !== 'wall'), phone.tiles.filter(t => t.material !== 'wall'));
        fits(ordinary, framing(ordinary, false));
        fits(ordinary, framing(ordinary, true));
        for (const [preview, ratio] of [['compact', 1.8], ['studio', 2.1], ['wide', 2.9]] as const) {
            const frame = framing(ordinary, true, preview);
            fits(ordinary, frame);
            assert.ok(Math.abs(frame.width / frame.height - ratio) < 1e-8);
        }
        const viewport = compose(design, { exact: { width: 390, height: 428 } });
        const full = framing(viewport, true, 'compact');
        fits(viewport, full);
        assert.ok(Math.abs(full.width / full.height - 390 / 428) < 1e-8);
        assert.deepEqual(ordinary.tiles.filter(t => t.material !== 'wall'), viewport.tiles.filter(t => t.material !== 'wall'));
        const wallpaper = framing(phone, true);
        fits(phone, wallpaper);
        assert.ok(Math.abs(wallpaper.width / wallpaper.height - 9 / 19.5) < 1e-8);
        assert.ok(phone.bounds.y > wallpaper.y + wallpaper.height / 3);
        assert.ok(phone.tiles.some(t => t.material === 'wall' && t.y < wallpaper.y + 4));
        assert.ok(phone.tiles.some(t => t.material === 'wall' && t.y > wallpaper.y + wallpaper.height - 4));
    }
});

void test('an IND subtitle link keeps the original column count at a half-tile boundary', () => {
    // The top row plus its borders measures exactly 59½ wall squares.
    const mosaic = compose({
        ...initial, style: 'ind', tablet: 'indName', text: 'E' + 'M'.repeat(23), line2: 'A', layout: 'subtitle',
    });
    assert.equal(mosaic.width + 2 * mosaic.inset, 60 * mosaic.wallTile.width);
});

void test('the wall margin adds tile heights on every side without recutting the design', () => {
    const samples: [Design, number][] = [
        [initial, 4.5], [coney, 4.5], [museum, 5.8],
        [{ ...museum, background: 'jamaicaPassage' }, 13.5],
        [{ ...museum, background: 'jamaicaPlatform' }, 8.7],
        [{ ...museum, background: 'grandConcourse', tablet: 'indSoldier' }, .6 * 5.8],
    ];
    for (const [design, pitch] of samples) {
        const snug = compose(design, { margin: 0 });
        const roomy = compose(design, { margin: 3.5 });
        const crop = framing(roomy, true);
        assert.deepEqual(framing(snug, true), snug.wallArea);
        assert.deepEqual(framing(roomy, false), snug.bounds);
        assert.deepEqual(framing(snug, true, 'compact'), framing(roomy, true, 'compact'));
        assert.equal(crop.x, snug.wallArea.x - 3.5 * pitch);
        assert.equal(crop.y, snug.wallArea.y - 3.5 * pitch);
        assert.equal(crop.width, snug.wallArea.width + 7 * pitch);
        assert.equal(crop.height, snug.wallArea.height + 7 * pitch);
        const foreground = (sign: Mosaic) => sign.tiles.filter(t => t.material !== 'wall');
        assert.deepEqual(foreground(snug), foreground(roomy));
    }
});

void test('wallpaper ratios and clock clearance hold as the margin grows', () => {
    for (const screen of Object.values(devices)) {
        const sign = compose(museum, { wallpaper: screen, margin: 6 });
        const view = framing(sign, true);
        const tight = framing(compose(museum, { wallpaper: screen, margin: 0 }), true);
        fits(sign, view);
        assert.ok(view.width > tight.width && view.height > tight.height);
        assert.ok(Math.abs(view.width / view.height - screen.width / screen.height) < 1e-8);
        if (screen.width < screen.height) assert.ok(sign.bounds.y > view.y + view.height / 3);
        else assert.ok(Math.abs(view.y + view.height / 2 - sign.bounds.y - sign.bounds.height / 2) < 1e-8);
        for (const x of [view.x, view.x + view.width]) {
            for (const y of [view.y, view.y + view.height]) {
                assert.ok(sign.tiles.some(t => t.material === 'wall' && Math.abs(t.x - x) < 3 && Math.abs(t.y - y) < 3));
            }
        }
    }
});
