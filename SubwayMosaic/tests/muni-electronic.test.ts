import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import { siemensLayout } from '../src/signs/muni/muni-lrv.ts';

void test('the Siemens amber grid follows the editable face when the route, emblem or fleet number changes', () => {
    const style = bayStyle('siemens');
    for (const example of style.examples) {
        const sign = bayExample(style, example);
        for (const design of [sign, { ...sign, line: '', detail: '', name: 'EMBARCADERO STATION' }]) {
            const { inset, start, amber, header } = siemensLayout(design);
            const { face, width, height } = style.render(design, (s, size) => s.length * size * .55);
            assert.equal(height - header, 114);
            assert.equal(header > 0, !!design.detail);
            assert.equal(amber > inset, !!design.line);
            assert.equal(start > amber, design.option === 'Test car');
            if (start > amber) assert.ok(face.includes('translate(' + (amber + 9) + ' 18)'));
            const center = (start + width - inset) / 2;
            assert.ok(face.includes('<text x="' + center + '" y="90"'));
            assert.ok(width - inset - amber > 0);
        }
    }
});
