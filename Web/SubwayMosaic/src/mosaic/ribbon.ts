import { rectangle, type PlaceTile } from '../rendering/geometry.ts';
import type { Design } from './design.ts';
import { ribbonLine } from './ribbon-letters.ts';

export const ribbonPitch = 9;

export function ribbon(design: Design, place: PlaceTile) {
    const rows = design.line2 ? [design.text, design.line2] : [design.text];
    const lines = rows.map(ribbonLine);
    // Twelve full-size tiles fit above the Fifth Avenue inscription.
    // Lower the cap height slightly when an edited line has descenders.
    const step = rows.some(value => /[A-Z0-9][GJPQY]/.test(value)) ? 70 : 66.5;
    const columns = Math.max(1, Math.ceil(Math.max(...lines.map(line => line.width)) / step));
    const width = columns * ribbonPitch;
    lines.forEach((line, index) => {
        const y = index * ribbonPitch;
        const space = (width - line.width * ribbonPitch / step) / 2;
        // Fill small differences by widening the letter tiles together.
        // A shorter second line gets matching plain tiles on both ends.
        const margin = space < .16 * ribbonPitch ? 0 : space;
        const scale = (width - margin * 2) / line.width;
        const count = Math.round(margin / ribbonPitch) || 1;
        for (let i = 0; margin && i < count; i++) {
            const w = margin / count;
            for (const edge of [0, width - margin]) place(rectangle(edge + i * w, y, w, ribbonPitch), 'caption');
        }
        for (const letter of line.letters) {
            const tile = rectangle(margin + letter.x * scale, y, letter.width * scale, ribbonPitch);
            place(tile, 'caption', 0, {
                print: letter.face.map(poly => poly.map(([u, v]) => [(letter.bearing + u) / letter.width, (6 + v) / step])),
            });
        }
    });
    return { width, height: lines.length * ribbonPitch, inset: 0 };
}
