import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import { siemensLayout } from '../src/signs/muni/muni-lrv.ts';

void test('the Siemens amber grid follows the editable face when the route, emblem or fleet number changes', () => {
    const style = bayStyle('siemens');
    for (const example of style.examples) {
        const sign = bayExample(style, example);
        for (const design of [sign, { ...sign, line: '', detail: '', name: 'EMBARCADERO STATION' }]) {
            const { inset, start, amber, header, baseline, pitch, columns } = siemensLayout(design);
            const { face, width, height } = style.render(design, (s, size) => s.length * size * .55);
            assert.equal(height - header, 114);
            assert.equal(header > 0, !!design.detail);
            assert.equal(amber > inset, !!design.line);
            assert.equal(start > amber, design.option === 'Test car');
            if (start > amber) {
                assert.ok(face.includes('translate(' + (amber + 9) + ' 18)'));
                assert.match(face, /clip-path="url\(#emblem\)"[^]*fill="url\(#diodes\)"/);
            }
            const center = (start + width - inset) / 2;
            assert.ok(face.includes('<text x="' + center + '" y="' + baseline + '"'));
            assert.equal(amber + columns * pitch + inset, width);
        }
    }
});

void test('the Siemens display leaves room around short and full-length destinations', () => {
    const style = bayStyle('siemens');
    const sign = bayExample(style);
    for (const name of ['I', 'Ocean Beach', 'W'.repeat(42)]) {
        const design = { ...sign, name, line: 'KT' };
        const { nameWidth, center, start, inset, pitch, rows, width } = siemensLayout(design);
        assert.ok(center - nameWidth / 2 >= start + 7 * pitch);
        assert.ok(center + nameWidth / 2 <= width - inset - 7 * pitch);
        assert.equal(rows * pitch, 96);
        const { face } = style.render(design, (s, size) => s.length * size * .55);
        assert.ok(face.includes('>KT</text>'));
        assert.ok(face.includes('>' + name.toUpperCase() + '</text>'));
    }
});
