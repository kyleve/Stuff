import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/agencies.ts';
import type { BaySign } from '../src/bay-art.ts';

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
