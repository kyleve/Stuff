import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import type { BaySign } from '../src/signs/bay/bay-art.ts';

function panel(id: string, edits: Partial<BaySign> = {}) {
    const style = bayStyle(id);
    return style.render({ ...bayExample(style), ...edits }, (s, size) => s.length * size * 0.55);
}

void test('Market Street puts the boarding marker inside the export and collapses it when cleared', () => {
    const wall = panel('muni-market');
    assert.match(wall.face, />powell</);
    assert.match(wall.face, />BOARDING ZONE</);
    const plain = panel('muni-market', { detail: '' });
    assert.doesNotMatch(plain.face, /BOARDING/);
    assert.ok(plain.height < wall.height);
    const custom = panel('muni-market', { name: 'A & B', detail: '<exit>', option: 'Montgomery blue' });
    assert.match(custom.face, />a &amp; b</);
    assert.match(custom.face, />&lt;EXIT&gt;</);
});

void test('Central Subway preserves the case of both names and omits an empty second name', () => {
    const bilingual = panel('muni-central');
    assert.match(bilingual.face, />Chinatown - Rose Pak 華埠 - 白蘭站</);
    assert.match(bilingual.face, /font-weight="400"/);
    const long = panel('muni-central', { name: 'Montgomery Street', detail: 'Downtown & Financial District' });
    assert.ok(long.width > bilingual.width);
    assert.match(long.face, />Montgomery Street Downtown &amp; Financial District</);
    const edited = panel('muni-central', { name: 'Union Square', detail: '' });
    assert.match(edited.face, />Union Square</);
    assert.doesNotMatch(edited.face, /白蘭站/);
});

void test('the Castro column reads upwards and the small inscription follows the edited name', () => {
    const column = panel('muni-castro', { name: 'Fresno' });
    assert.match(column.face, /rotate\(-90\)/);
    assert.equal(column.face.match(/>FRESNO</g)?.length, 2);
    assert.doesNotMatch(column.face, /CASTRO/);
    assert.match(column.face, /<mask [^>]*>[\s\S]*>FRESNO<\/text>/);
    const brushed = panel('muni-castro', { option: 'Brushed' });
    assert.doesNotMatch(brushed.face, /url\(#mirror\)/);
    assert.equal(brushed.face.match(/>CASTRO</g)?.length, 2);
    assert.equal(panel('muni-castro', { name: 'Church' }).face.match(/>CHURCH</g)?.length, 1);
});

void test('cable car boards preserve mixed-case suffixes and escape custom lettering', () => {
    assert.match(panel('muni-cable').face, />POWELL &amp; HYDE Sts\.</);
    const board = panel('muni-cable', { option: 'Gold', name: '<HYDE> & Beach' });
    assert.match(board.face, />&lt;HYDE&gt; &amp; Beach</);
    assert.doesNotMatch(board.face, /<HYDE>/);
});
