import assert from 'node:assert/strict';
import { test } from 'node:test';
import { signExamples } from '../src/sign-library.ts';
import { signImage } from '../src/sign-render.ts';
import type { TransitSign } from '../src/signs.ts';

const measure = (s: string, size: number) => s.length * size * 0.55;
const job = { wall: false, width: 1024, format: 'svg' as const };

void test('the sign art stays identical across transparent, wallpaper and proof crops', () => {
    for (const { design } of Object.values(signExamples).flat()) {
        const plain = signImage({ ...job, design }, measure)!;
        const screen = signImage({ ...job, design, wall: true, frame: { wallpaper: { width: 16, height: 9 } } }, measure)!;
        assert.equal(screen.height, 576);
        assert.doesNotMatch(plain.svg, /url\(#wall\)/);
        assert.match(screen.svg, /url\(#wall\)/);
        const lettering = (svg: string) => svg.match(/<text .*?<\/text>/g);
        assert.ok(lettering(plain.svg));
        assert.deepEqual(lettering(plain.svg), lettering(screen.svg));
        assert.doesNotMatch(screen.svg, /NaN|undefined/);
    }
});

void test('custom messages remain text and the widest direction sets the rail frame', () => {
    const design: TransitSign = {
        kind: 'north', italic: true, band: '#aa0d00', wear: 0.7, name: '<script>&',
        left: 'x'.repeat(32), right: 'Track 2',
    };
    const image = signImage({ ...job, design }, measure)!;
    assert.match(image.svg, /&lt;script&gt;&amp;/);
    assert.doesNotMatch(image.svg, /<script>/);
    assert.equal(image.aspect.width, measure(design.left, 37) + 90);
    assert.equal(image.aspect.height, 270);
    assert.deepEqual(image.boards.map(({ y, height }) => [y, height]), [[0, 100], [170, 100]]);
    assert.equal(signImage({ ...job, design: { ...design, band: 'url(evil)' } }, measure), undefined);
});

void test('night lights windows without moving the buildings or trees', () => {
    const skyline = (lighting: 'night' | 'daylight') => {
        const design = { ...signExamples.station[0].design, lighting };
        const image = signImage({ ...job, design, wall: true }, measure)!;
        const block = image.svg.match(/<g id="block">(.*?)<\/g>/s)?.[1];
        assert.ok(block);
        return block.replaceAll(/fill="[^"]+"/g, '');
    };
    assert.equal(skyline('night'), skyline('daylight'));
});

void test('column plates omit entrance-only information, including hidden elevator directions', () => {
    const design: TransitSign = {
        kind: 'station', name: '42 St', detail: 'Port Authority\nBus Terminal', placement: 'column',
        routes: 'ACE', accessible: true, elevator: 'Elevator near 8 Av', wear: 0,
    };
    const image = signImage({ ...job, design }, measure)!;
    assert.doesNotMatch(image.svg, />A<|Elevator|#0078c6/);
    assert.match(image.svg, />Bus Terminal</);
});
