import { classicGlyph } from './classic.ts';
import { lettering, maxLength, type Style } from './design.ts';
import { rectangle, type Glyph, type PlaceTile, type Polygon } from '../rendering/geometry.ts';
import { indGlyph, indPitch } from './ind.ts';

// Several early IRT tablets raise and underline the suffix. Treat it
// as one glyph so measuring the line includes the shorter letter spacing.
function suffix(key: string, seed: number, cast: boolean, enamel: boolean): Glyph {
    const a = classicGlyph(key[0], !enamel, seed, cast);
    const b = classicGlyph(key[1], !enamel, seed + 1, cast);
    const width = (a.width + b.width) / 2 + 1;
    const half = (pieces: Polygon[], offset: number): Polygon[] => pieces.map(shape =>
        shape.map(([x, y]) => [offset + x / 2, y / 2]));
    const face = [...half(a.face, 0), ...half(b.face, a.width / 2 + 1)];
    const count = enamel ? 0 : cast ? 1 : Math.round(width);
    for (let i = 0; i < count; i++) face.push(rectangle(i * width / count, 9.5, width / count, 1.25));
    return { width, face, outline: [...half(a.outline, 0), ...half(b.outline, a.width / 2 + 1)] };
}

export function typeset(text: string, style: Style, cast = false, ordinals: boolean | 'enamel' = false) {
    const ind = style === 'ind';
    const early = style === 'irt';
    const gap = ind ? 2 * indPitch : early ? 2.15 : 2.86;
    const keys = ind || ordinals ? (text.match(/(?<=\d)(?:ST|ND|RD|TH)\b|./g) ?? []) : Array.from(text);
    let width = 0;
    const letters = keys.map((key, i) => {
        const seed = 7319 + 1337 * i + key.charCodeAt(0);
        let glyph = ind ? indGlyph(key, seed) : key.length === 2 ? suffix(key, seed, cast, ordinals === 'enamel')
            : classicGlyph(key, early, seed, cast);
        // The West End plate sets the period beside the raised suffix.
        if (ordinals === 'enamel' && key === '.' && keys[i - 1]?.length === 2) {
            const lift = (shapes: Polygon[]): Polygon[] => shapes.map(shape => shape.map(([x, y]) => [x, y - 8]));
            glyph = { width: glyph.width, face: lift(glyph.face), outline: lift(glyph.outline) };
        }
        if (i > 0) width += !ind && '.,'.includes(key) ? 0.85 : gap;
        const x = width;
        width += glyph.width;
        return { key, glyph, x };
    });
    return { letters, width };
}

// A name with many narrow letters can look unbalanced even when each line
// has the same character count. Find the space nearest the visual midpoint.
export function balanceLines(input: string, style: Style, ordinals = false): [string, string] {
    const original = input.trim().replace(/\s+/g, ' ');
    // An extra space can join two full lines. Measure only supported glyphs,
    // including normalized curly quotes and long dashes from pasted names.
    const normalized = lettering(original, maxLength * 2 + 1).text;
    if (!normalized) return [original, ''];
    const text = original.length === normalized.length ? original : normalized;
    const { letters, width } = typeset(normalized, style, false, ordinals);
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
