import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import type { BaySign } from '../src/signs/bay/bay-art.ts';
import { signImage } from '../src/signs/sign-render.ts';

const measure = (s: string, size: number) => s.length * size * .55;

function panel(id: string, edits: Partial<BaySign> = {}) {
    const style = bayStyle(id);
    return style.render({ ...bayExample(style), ...edits }, measure);
}

void test('LRV front crops keep both lamp wells or pillars in view without padding the isolated sign', () => {
    for (const id of ['boeing', 'breda', 'breda-color']) {
        for (const name of ['Ocean Beach', 'Embarcadero Station', 'W'.repeat(40)]) {
            const design = { ...bayExample(bayStyle(id)), name };
            const job = { design, format: 'svg' as const, width: 1450 };
            const isolated = signImage({ ...job, wall: false }, measure)!;
            const { box } = isolated;
            assert.deepEqual(isolated.aspect, box);
            assert.doesNotMatch(isolated.svg, /id="windshield"/);
            for (const preview of ['wide', 'compact', undefined] as const) {
                const { view, svg } = signImage({ ...job, wall: true, preview, frame: { margin: 0 } }, measure)!;
                const inset = id === 'boeing' ? 86 : 70;
                assert.ok(view.x <= -inset && view.x + view.width >= box.width + inset);
                assert.ok(Math.abs(view.y + view.height / 2 - box.height / 2) < .001);
                assert.match(svg, /id="windshield"/);
                assert.ok(svg.includes(isolated.panel!.face));
            }
        }
    }
});

void test('the Breda LCD keeps the 12-cell grid, adding columns for longer names on either row', () => {
    const lit = (svg: string) => svg.match(/fill="url\(#lcd\)"/g)?.length;
    const name = 'ABCDEFGHIJKL';
    const full = panel('breda', { name, detail: '', line: 'N' });
    assert.equal(lit(full.face), 13);
    assert.equal(full.width, panel('breda', { name: 'A' }).width);
    const longer = panel('breda', { name: name + 'M', detail: '' });
    assert.ok(longer.width > full.width);
    assert.equal(longer.width, panel('breda', { detail: name + 'M' }).width);
    assert.equal(lit(longer.face), 14);
    const inside = panel('breda', { option: 'Inside', name: '<&>', line: 'N', detail: '' });
    assert.equal(lit(inside.face), 3);
    assert.match(inside.face, />&lt;<.*>&amp;<.*>&gt;</);
});

void test('the Boeing and PCC blinds use capitals while the color Breda keeps mixed case', () => {
    const name = 'Embarcadero Station';
    assert.match(panel('boeing', { name }).face, />EMBARCADERO<.*>STATION</);
    assert.match(panel('pcc', { name: 'A & B' }).face, />F MARKET<.*>A &amp; B</);
    assert.match(panel('breda-color', { name }).face, />Embarcadero<.*>Station</);
    const side = panel('breda-color', { name, option: 'Side' });
    assert.match(side.face, />Church</);
    assert.ok(side.illuminated && side.face.includes(side.illuminated));
    assert.match(side.illuminated, />Embarcadero<.*>Station</);
    assert.match(side.illuminated, /<circle/);
    assert.doesNotMatch(side.illuminated, /<rect|signal/);
    assert.doesNotMatch(side.face, /url\(#signal\)/);
});

void test('the Siemens number stays on the exported front sign and disappears on side displays', () => {
    const front = panel('siemens', { name: 'R & D', detail: '2006a' });
    const side = panel('siemens', { name: 'R & D', option: 'Side', detail: '' });
    assert.match(front.face, />2006A</);
    assert.match(front.face, />R &amp; D</);
    assert.doesNotMatch(side.face, />2006A</);
    assert.ok(front.height > side.height);
    assert.ok(front.width > side.width);
});
