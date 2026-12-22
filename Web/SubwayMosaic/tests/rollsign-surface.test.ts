import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bayExample, bayStyle } from '../src/signs/agencies.ts';
import { rollsignWindows } from '../src/signs/muni/rollsign-surface.ts';

void test('the two PCC windows follow the SVG blinds when either name widens the sign', () => {
    const style = bayStyle('pcc');
    for (const edits of [{}, { name: 'EMBARCADERO-SOUTHBOUND' }, { detail: 'MARKET & WHARVES' }]) {
        const sign = { ...bayExample(style), ...edits };
        const panel = style.render(sign, (s, size) => s.length * size * .72);
        const panes = rollsignWindows(panel, true);
        assert.equal(panes.length, 2);
        for (const { x, y, width, height } of panes) {
            const aperture = `x="${x}" y="${y}" width="${width}" height="${height}"`;
            assert.ok(panel.face.includes(aperture), aperture);
        }
        assert.equal(panes[0].width === panes[1].width, !edits.name && !edits.detail);
    }
});
