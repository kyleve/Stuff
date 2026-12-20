import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/agencies.ts';
import type { BaySign } from '../src/bay-art.ts';

function panel(id: string, edits: Partial<BaySign> = {}) {
    const style = bayStyle(id);
    return style.render({ ...bayExample(style), ...edits }, (s, size) => s.length * size * 0.55);
}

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
