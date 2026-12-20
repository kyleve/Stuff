import assert from 'node:assert/strict';
import { test } from 'node:test';
import { initial, maxLength, type Design } from '../src/design.ts';
import { balanceLines, compose, framing, type Mosaic, type View } from '../src/layout.ts';
import { render } from '../src/render.ts';

const coney: Design = {
    ...initial, style: 'irt', text: 'CONEY ISLAND', line2: 'STILLWELL AV', layout: 'subtitle',
    directions: [{ text: 'BEACH', arrow: 'left' }, { text: 'TRAINS', arrow: 'right' }],
};
const museum: Design = {
    ...initial, style: 'ind', text: '81ST ST.·MUSEUM OF', line2: 'NATURAL HISTORY.', layout: 'equal',
    directions: [{ text: 'MUSEUM', arrow: 'left' }], motif: 'monarch',
};

void test('balance favors word breaks nearest the measured center and respects both line limits', () => {
    assert.deepEqual(balanceLines('WW I III IIII IIII', 'ind'), ['WW I', 'III IIII IIII']);
    assert.deepEqual(balanceLines('81ST ST.·MUSEUM OF NATURAL HISTORY.', 'ind'), [museum.text, museum.line2]);
    assert.deepEqual(balanceLines('  Coney   Island ', 'irt'), ['Coney', 'Island']);
    assert.deepEqual(balanceLines('X', 'dual'), ['X', '']);
    const full = 'W'.repeat(maxLength) + 'I'.repeat(maxLength);
    assert.deepEqual(balanceLines(full, 'dual'), ['W'.repeat(maxLength), 'I'.repeat(maxLength)]);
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

function fits(mosaic: Mosaic, view: View) {
    for (const tile of mosaic.tiles) {
        if (tile.material === 'wall') continue;
        for (const [x, y] of tile.shape) {
            assert.ok(x >= view.x && x <= view.x + view.width + 1e-8);
            assert.ok(y >= view.y && y <= view.y + view.height + 1e-8);
        }
    }
}

void test('all crops include the sign, arrows and artwork even when directions overhang a short name', () => {
    for (const design of [museum, coney, { ...coney, text: 'I', line2: 'I', motif: 'bridge' as const }]) {
        const ordinary = compose(design);
        const phone = compose(design, true);
        assert.deepEqual(ordinary.tiles.filter(t => t.material !== 'wall'), phone.tiles.filter(t => t.material !== 'wall'));
        fits(ordinary, framing(ordinary, false));
        fits(ordinary, framing(ordinary, true));
        for (const preview of ['compact', 'wide'] as const) {
            const frame = framing(ordinary, true, preview);
            fits(ordinary, frame);
            assert.ok(Math.abs(frame.width / frame.height - (preview === 'compact' ? 1.8 : 2.9)) < 1e-8);
        }
        const wallpaper = framing(phone, true, undefined, true);
        fits(phone, wallpaper);
        assert.ok(Math.abs(wallpaper.width / wallpaper.height - 9 / 19.5) < 1e-8);
        assert.ok(phone.bounds.y > wallpaper.y + wallpaper.height / 3);
        assert.ok(phone.tiles.some(t => t.material === 'wall' && t.y < wallpaper.y + 4));
        assert.ok(phone.tiles.some(t => t.material === 'wall' && t.y > wallpaper.y + wallpaper.height - 4));
    }
});
