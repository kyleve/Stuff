import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import { bartMatrix } from '../src/signs/bart/bart-displays.ts';
import type { BaySign } from '../src/signs/bay/bay-art.ts';

function panel(id: string, edits: Partial<BaySign> = {}) {
    const style = bayStyle(id);
    return style.render({ ...bayExample(style), ...edits }, (s, size) => s.length * size * 0.55);
}

void test('an edited BART stripe carries its station color through the surrounding wall', () => {
    const stripe = panel('bart-stripe', { name: 'A & B', option: 'Montgomery burgundy' });
    assert.match(stripe.face, />A &amp; B</);
    assert.match(stripe.face, /#803046/);
    assert.match(stripe.background({ x: -80, y: -60, width: 812, height: 252 }), /#803046/);
    const shortened = panel('bart-eye', { detail: '' });
    assert.match(shortened.face, />Station</);
    assert.doesNotMatch(shortened.face, /Street/);
    assert.ok(shortened.height < panel('bart-eye').height);
});

void test('the lightbox clears room for longer names when the exit symbols are hidden', () => {
    const name = 'Dublin / Pleasanton';
    const withExits = panel('bart-lightbox', { name });
    const plain = panel('bart-lightbox', { name, option: 'Name only' });
    const advance = (face: string) => Number(/textLength="([\d.]+)"/.exec(face)?.[1]);
    assert.ok(advance(plain.face) > advance(withExits.face));
    assert.match(panel('bart-classic', { name }).face, />DUBLIN \/ PLEASANTON</);
});

void test('platform and train directions keep arrows, destinations and the SFO marker together', () => {
    assert.match(panel('bart-platform').face, />SFO</);
    const right = panel('bart-platform', { option: 'Right', line: '', detail: 'Richmond' });
    assert.match(right.face, /text-anchor="end"[^>]*>Richmond</);
    assert.doesNotMatch(right.face, />1<|>SFO</);
    const single = panel('bart-transfer', { option: 'Right first', detail: '' });
    assert.match(single.face, /text-anchor="end"/);
    assert.ok(single.height < panel('bart-transfer').height);
});

void test('onboard LEDs retain mixed case and platform displays capitalize the three editable rows', () => {
    const onboard = panel('bart-vehicle', { option: 'Green' });
    assert.match(onboard.face, />Daly City</);
    assert.notEqual(onboard.face, panel('bart-vehicle').face);
    const arrival = panel('bart-arrival', { name: 'East Bay', line: '<via>', detail: '6-car', option: '4' });
    assert.deepEqual([...arrival.face.matchAll(/<text [^>]*>([^<]*)<\/text>/g)].map(m => m[1]),
        ['EAST BAY', '&lt;VIA&gt;', '6-CAR', 'PLATFORM 4']);
});

void test('the BART lamp grid and editable type share the same bounds at the character limit', () => {
    const name = 'W'.repeat(24);
    for (const id of ['bart-vehicle', 'bart-arrival']) {
        const sign = { ...bayExample(bayStyle(id)), name };
        const { face } = panel(id, sign);
        const { x, y, rows, columns, pitch, route, lines } = bartMatrix(sign);
        const height = rows * pitch;
        const width = columns * pitch;
        const first = lines[0];
        assert.match(face, new RegExp(`<text x="${first.center}" y="${first.baseline}"[^>]+textLength="${first.maxWidth}"`));
        if (id === 'bart-vehicle') {
            assert.ok(route);
            assert.ok(face.includes(`width="${height}" height="${height}" fill="${route}"`));
        }
        for (const line of lines) {
            assert.ok(line.center - line.maxWidth / 2 >= x + (route ? height : 0));
            assert.ok(line.center + line.maxWidth / 2 <= x + width);
            assert.ok(line.baseline > y && line.baseline < y + height);
        }
    }
});

void test('BART leaves space for accented capitals inside the lamp mask', () => {
    for (const id of ['bart-vehicle', 'bart-arrival']) {
        const sign = { ...bayExample(bayStyle(id)), name: 'SAN JOSÉ' };
        const { lines, y } = bartMatrix(sign);
        assert.ok(lines[0].baseline - lines[0].size >= y);
        assert.equal(bartMatrix({ ...sign, name: sign.name.normalize('NFD') }).lines[0].size, lines[0].size);
    }
});

void test('BART train letters have one LED of tracking in both the matrix and the editable SVG', () => {
    const sign = bayExample(bayStyle('bart-vehicle'));
    const { lines, pitch, spacing } = bartMatrix(sign);
    assert.equal(spacing, pitch);
    const expected = sign.name.length * lines[0].size * .55 + sign.name.length * spacing;
    const { face } = panel('bart-vehicle');
    assert.ok(face.includes(`letter-spacing="${spacing}" textLength="${expected}"`));
    assert.doesNotMatch(panel('bart-arrival').face, /letter-spacing/);
});
