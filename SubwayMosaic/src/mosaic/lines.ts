import { classicGlyph } from './classic.ts';
import { lettering, maxLength, type Style } from './design.ts';
import type { PlaceTile } from '../rendering/geometry.ts';
import { indGlyph, indPitch } from './ind.ts';

export function typeset(text: string, style: Style, cast = false) {
    const ind = style === 'ind';
    const early = style === 'irt';
    const gap = ind ? 2 * indPitch : early ? 2.15 : 2.86;
    const keys = ind ? (text.match(/(?<=\d)(?:ST|ND|RD|TH)\b|./g) ?? []) : Array.from(text);
    let width = 0;
    const letters = keys.map((key, i) => {
        const seed = 7319 + 1337 * i + key.charCodeAt(0);
        const glyph = ind ? indGlyph(key, seed) : classicGlyph(key, early, seed, cast);
        if (i > 0) width += !ind && '.,'.includes(key) ? 0.85 : gap;
        const x = width;
        width += glyph.width;
        return { key, glyph, x };
    });
    return { letters, width };
}

// A name with many narrow letters can look unbalanced even when each line
// has the same character count. Find the space nearest the visual midpoint.
export function balanceLines(input: string, style: Style): [string, string] {
    const original = input.trim().replace(/\s+/g, ' ');
    // An extra space can join two full lines. Measure only supported glyphs,
    // including normalized curly quotes and long dashes from pasted names.
    const normalized = lettering(original, maxLength * 2 + 1).text;
    if (!normalized) return [original, ''];
    const text = original.length === normalized.length ? original : normalized;
    const { letters, width } = typeset(normalized, style);
    let split = Math.ceil(text.length / 2);
    let best = Infinity;
    let index = 0;
    for (const { key, x, glyph } of letters) {
        const space = key === ' ';
        const remaining = text.length - index - Number(space);
        if (index > 0 && index <= maxLength && remaining <= maxLength) {
            // Keep words and raised ordinals intact unless the line limit
            // leaves no such break, including a full 48-character name.
            const center = space ? x + glyph.width / 2 : x;
            const score = Math.abs(center - width / 2) + (space ? 0 : width);
            if (score < best) {
                split = index;
                best = score;
            }
        }
        index += key.length;
    }
    return [text.slice(0, split).trimEnd(), text.slice(split).trimStart()];
}

export function placeLine(
    line: ReturnType<typeof typeset>, cx: number, cy: number, scale: number, place: PlaceTile,
) {
    const left = cx - scale * line.width / 2;
    const top = cy - scale * 8;
    // A contour can project into the next glyph's space. Lay every contour
    // before any ivory pieces so adjacent letters can never cut one another.
    for (const layer of ['outline', 'face'] as const) {
        for (const { glyph, x } of line.letters) {
            for (const polygon of glyph[layer]) {
                place(
                    polygon.map(([a, b]) => [left + scale * (a + x), top + scale * b]),
                    layer === 'face' ? 'letter' : 'field',
                );
            }
        }
    }
}
