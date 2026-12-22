import type { Measure } from './sign-layout.ts';
import { escapeText } from './bay/bay-art.ts';

// All paths share a 100-unit capital height and a baseline at y=100.
// Measure the ink, then apply the same spacing and placement to every output.
export interface Alphabet {
    glyphs: Readonly<Record<string, readonly [width: number, path: string]>>;
    space: number;
    gap: (left: string, right: string) => number;
    fallback: string;
    weight: number;
}

type Anchor = 'start' | 'middle' | 'end';

function outlines(value: string, alphabet: Alphabet) {
    let paths = '';
    let width = 0;
    let previous = '';
    for (const letter of value.normalize('NFC')) {
        if (letter === ' ') {
            width += alphabet.space;
            previous = '';
            continue;
        }
        const glyph = alphabet.glyphs[letter];
        if (!glyph) return;
        if (previous) width += alphabet.gap(previous, letter);
        paths += `<path transform="translate(${width})" d="${glyph[1]}"/>`;
        width += glyph[0];
        previous = letter;
    }
    return { width, paths };
}

export function setLine(alphabet: Alphabet, value: string, cap: number, measure: Measure, limit = Infinity) {
    const ink = outlines(value, alphabet);
    const label = escapeText(value);
    const { fallback, weight } = alphabet;
    // Shape a whole line with the browser when it contains an unfamiliar
    // script. Splitting it into individual letters can break joining and bidi.
    const natural = ink ? ink.width * cap / 100 : measure(value, cap / .72, weight, fallback);
    const width = Math.min(limit, natural);
    // Mild condensation fits names just over the limit. For longer names,
    // reduce the height too, keeping the name optically centered in its row.
    const fit = natural ? width / natural : 1;
    const height = cap * Math.min(1, fit / .88);
    function draw(x: number, baseline: number, fill: string, anchor: Anchor = 'middle') {
        if (!value) return '';
        const y = baseline - (cap - height) / 2;
        if (!ink) {
            return `<text x="${x}" y="${y}" text-anchor="${anchor}" font-family="${fallback}" font-weight="${weight}" font-size="${height / .72}" textLength="${width}" lengthAdjust="spacingAndGlyphs" fill="${fill}">${label}</text>`;
        }
        const left = x - (anchor === 'middle' ? width / 2 : anchor === 'end' ? width : 0);
        const transform = `translate(${left} ${y - height}) scale(${cap * fit / 100} ${height / 100})`;
        return `<g fill="${fill}" fill-rule="evenodd" transform="${transform}"><title>${label}</title>${ink.paths}</g>`;
    }
    return { width, draw };
}
