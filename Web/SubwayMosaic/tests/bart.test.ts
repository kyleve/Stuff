import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle, bayStyles } from '../src/signs/agencies.ts';
import { bartMatrix } from '../src/signs/bart/bart-displays.ts';
import { setLine } from '../src/signs/lettering.ts';
import { modern, original } from '../src/signs/bart/lettering.ts';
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

void test('BART station and directional examples use only outlines, independent of installed fonts', () => {
    const styles = bayStyles.filter(s => ['stripe', 'lightbox', 'bartWay'].includes(s.family));
    assert.equal(styles.length, 6);
    for (const style of styles) {
        for (const example of style.examples) {
            const { face } = style.render(bayExample(style, example), () => assert.fail(example.title));
            assert.doesNotMatch(face, /<text\b/, example.title);
            assert.match(face, /<title>[^<]+<\/title><path /, example.title);
        }
    }
});

void test('station type preserves accent composition, spaces, script shaping and escaped SVG labels', () => {
    for (const alphabet of [modern, original]) {
        const line = (value: string) => setLine(alphabet, value, 100, () => assert.fail(value));
        assert.equal(line('SAN JOSE\u0301').width, line('SAN JOSÉ').width);
        assert.equal(line('A  B').width - line('A B').width, alphabet.space);
    }
    const { face } = panel('bart-lightbox', { name: 'José & Peña' });
    assert.match(face, /<title>José &amp; Peña<\/title>/);
    assert.doesNotMatch(face, /<text\b/);
    const bilingual = panel('bart-lightbox', { name: '華埠 & <Market>' });
    assert.match(bilingual.face, /<text [^>]+>華埠 &amp; &lt;Market&gt;<\/text>/);
});

void test('the original suspended sign converts mixed case to capitals', () => {
    const name = 'Dublin / Pleasanton';
    assert.match(panel('bart-classic', { name }).face, />DUBLIN \/ PLEASANTON</);
});

void test('platform and train directions keep arrows, destinations and the SFO marker together', () => {
    const airport = panel('bart-platform');
    assert.match(airport.face, />SFO</);
    const right = panel('bart-platform', { option: 'Right', line: '', detail: 'Richmond' });
    assert.ok(right.height > airport.height);
    assert.equal(right.width, airport.width);
    assert.match(right.face, />Richmond</);
    assert.doesNotMatch(right.face, />1<|>SFO</);
    const single = panel('bart-transfer', { option: 'Right first', detail: '' });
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
