import { indFrame, isIndTablet, type IndTablet, type Spacing } from './ind/frames.ts';
import { newtownRows } from './ind/newtown.ts';
import { pairedLetters } from './eighth-letters.ts';
import { montroseLine } from './dual/montrose-letters.ts';
import { sheridanLine } from './dual/sheridan-letters.ts';
import { canalLine } from './dual/canal-letters.ts';
import { universityGlyph } from './irt/university-letters.ts';
import { lexingtonGlyph } from './irt/lexington-letters.ts';
import { castCapital } from './irt/caravel-letters.ts';
import { circleGlyph } from './irt/circle-letters.ts';
import { classicGlyph } from './classic.ts';
import { squareName } from './caption.ts';
import { ribbonLine } from './ribbon-letters.ts';
import { pierLine } from './pier-letters.ts';
import { bandLine } from './ind-band.ts';
import { markerLine } from './ind-marker.ts';
import { museumLine } from './museum-letters.ts';
import { transferRows } from './ind/transfer-letters.ts';
import { downtownRows } from './ind/downtown.ts';
import { crosstownRows } from './ind/crosstown-letters.ts';
import { stairLine } from './ind-stairs.ts';
import { passageLine } from './ind/passage-letters.ts';
import { guideLine } from './ind-guide.ts';
import {
    canarsieArrow, isCanal, isCanarsie, isIrtGlass, lettering, maxLength, ordinalKeys, trackPanelFrame,
    type CanarsieTablet, type Design, type Style, type IrtGlass,
} from './design.ts';
import { rectangle, type Glyph, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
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

// Count gaps in whole squares so letters stay on the field grid. At
// 46 St the dot sits under the T's right arm. At Steinway the final
// three diagonals nest before the wider space separating the two words.
function stationGap(keys: string[], i: number, spacing: Spacing) {
    const previous = keys[i - 1], key = keys[i];
    // The triangles of AVE sit farther from TH on the 67 and
    // 75 Av tablets than the upright edge of ST on 46 St.
    if (key === ' ' && previous.length === 2 && keys[i + 1] === 'A') return 3;
    if (spacing === 'steinway') {
        // The last T tucks closer to S in the abbreviation ST.
        if (previous === 'S' && key === 'T' && keys[i + 1] === '.') return -1;
        switch (previous + key) {
            case 'TE': case 'EI': case 'NW': return 2;
            case 'IN': return 3;
            case 'WA': return -2;
            case 'AY': return -3;
        }
    }
    if (spacing === 'queens' && previous === '6' && key === 'TH') return 1;
    if (spacing === 'fourteenth') {
        if (previous.length === 2 && key === ' ') return 2;
        if (previous === 'S' && key === 'T') return 2;
        if (previous === 'T' && key === '.') return -2;
    }
    if (spacing === 'midtown') {
        if (previous === '5' && key === '0') return 3;
        if (previous === '2' && key === '3') return 2;
        if (previous.length === 2 && key === ' ') return 4;
        if (key === 'TH') return 1;
    }
    if (spacing === 'lower') {
        if (key === ' ' && previous.length === 2) return 5;
        if (key.length === 2) return 1;
    }
    if (spacing === 'harlem') {
        // At 116 St there are six clear columns beside each narrow 1.
        // The small TH has its own broad rule and a ten-column word space.
        if (/^\d\d$/.test(previous + key)) return previous === '1' && (key === '1' || key === '6') ? 6 : 3;
        if (key.length === 2) return 3;
        if (previous.length === 2 && key === ' ') return 5;
        if (previous === 'S' && key === 'T') return 2;
    }
    if (spacing === 'eighth') {
        // Two joints between the figures in 190, with more air on
        // either side of the broad 8 in the next station's 181.
        if (previous + key === '18' || previous + key === '81') return previous === '1' ? 5 : 4;
        if (previous === '1' || (previous === '9' && key === '0')) return 2;
        if (previous === '-' || key === '-') return 3;
        if (key === 'ND' || (previous === '6' && key === 'TH')) return 2;
        if (key.length === 2) return 1;
    }
    // At 167 St only one piece separates the 6 and 7. A single
    // column separates S and T. At 170 St the digits spread out.
    if (spacing === 'tightBrick') {
        if (previous === '1' && /^\d$/.test(key)) return 3;
        if (key.length === 2 || (previous === 'S' && key === 'T')) return 1;
    }
    if (spacing === 'soldier') {
        if (previous === 'S' && key === 'T') return 2;
        if (key.length === 2) return 3;
        if (previous.length === 2 && key === ' ') return 2;
        if (/^\d\d$/.test(previous + key)) return previous === '1' ? 4 : 3;
    }
    if (spacing === 'concourse') {
        if (key === '-' && previous === '.') return 4;
        if (key === '-' || previous === '-') return previous === '-' && /[A-Z]/.test(key) ? 3 : 2;
        if (previous === '1' || previous === '8') return 2;
    }
    if (key === ' ' && previous.length === 1) return 2;
    if (key === ' ' || previous === ' ') return 0;
    if (key.length === 2) return 2;
    if (previous === 'T' && key === '.') return -1;
    if (previous === 'S' && key === 'T') return 0;
    if (['AV', 'VA', 'WA', 'AY', 'AT', 'TA'].includes(previous + key)) return -1;
    return 1;
}

function irtGap(previous: string, key: string, style: IrtGlass) {
    if (key === ' ' || previous === ' ') return 0;
    if (style === 'columbiaVine') {
        // L just touches U and the tail of R tucks under S.
        switch (previous + key) {
            case 'LU': case 'RS': return .16;
            case 'NI': case 'IT': return 2.21;
            case 'SI': case 'UN': return 1.81;
            case 'CO': case 'IA': case 'TY': return .87;
            default: return 1.3;
        }
    }
    if (style === 'wallVine') {
        if (previous === 'W' && key === 'A') return -.71;
        if (previous === 'S' && key === 'T') return 3.18;
        return 2.1;
    }
    if (style === 'columbusVine') return 1.62;
    if (previous === 'P' && key === 'R') return 3.34;
    if (previous === 'S' || (previous === 'R' && key === 'I')) return 2.91;
    return previous === 'I' ? 2.55 : 2.08;
}

const dualGap = 2.86;

export function typeset(text: string, style: Style | IndTablet | IrtGlass | 'caravel', cast = false, ordinals: boolean | 'enamel' = false) {
    const irtGlass = isIrtGlass(style);
    const ind = style === 'ind' || isIndTablet(style);
    const frame = indFrame(style);
    const name = frame?.form === 'name' || frame?.form === 'lower' ? frame : undefined;
    const cut = frame ? name?.face ?? 'tablet' : 'standard';
    const spacing = name?.spacing ?? name?.face ?? 'tablet';
    const early = style === 'irt' || irtGlass;
    const gap = ind ? 2 * indPitch : early ? 2.15 : dualGap;
    const keys = ind || ordinals ? ordinalKeys(text) : Array.from(text);
    let width = 0;
    const letters = keys.map((key, i) => {
        const seed = 7319 + 1337 * i + key.charCodeAt(0);
        let glyph = ind ? indGlyph(key, seed, cut)
            : key.length === 2 ? suffix(key, seed, cast, ordinals === 'enamel')
            : style === 'caravel' ? castCapital(key) ?? classicGlyph(key, false, seed, true)
            : style === 'columbiaVine' ? universityGlyph(key, seed)
            : style === 'columbusVine' ? circleGlyph(key, seed)
            : irtGlass ? lexingtonGlyph(key, seed, style) : classicGlyph(key, early, seed, cast);
        // The West End plate sets the period beside the raised suffix.
        if (ordinals === 'enamel' && key === '.' && keys[i - 1]?.length === 2) {
            const lift = (shapes: Polygon[]): Polygon[] => shapes.map(shape => shape.map(([x, y]) => [x, y - 8]));
            glyph = { width: glyph.width, face: lift(glyph.face), outline: lift(glyph.outline) };
        }
        if (i > 0) {
            if (irtGlass) width += irtGap(keys[i - 1], key, style);
            else if (style === 'caravel') {
                const pair = keys[i - 1] + key;
                width += pair === 'CO' ? 2.65 : pair === 'US' || pair === 'BU' ? .91 : 1.84;
            } else if (frame) width += stationGap(keys, i, spacing) * indPitch;
            else width += !ind && '.,'.includes(key) ? .85 : gap;
        }
        const x = width;
        width += glyph.width;
        return { key, glyph, x };
    });
    return { letters, width };
}

function smallWedge(glyph: Glyph, gap = false) {
    const taper = (pieces: Polygon[]) => gap ? [] : pieces.map(piece => piece.map(([x, y]): Point =>
        [3.25 + (x - 3.25) * .72, 8 + (y - 8) * .72]));
    glyph.face = taper(glyph.face);
    glyph.outline = taper(glyph.outline);
}

function canarsieLine(text: string, frame: CanarsieTablet) {
    if (frame === 'interlocked') return montroseLine(text);
    const line = typeset(text, 'dual');
    let kern = 0;
    for (const [i, letter] of line.letters.entries()) {
        const pair = text.slice(i - 1, i + 1);
        if (pair === 'AV') kern += 4;
        if (pair === 'VE') kern += 1.4;
        if (pair === 'ST') kern += 1.25;
        letter.x -= kern;
        if (letter.key !== ' ') continue;
        // First and Third Avenues omit the wedge. The arrows have a
        // gap after TO but retain the separator within the street name.
        const gap = frame === 'openWords' || (canarsieArrow(frame) && i === text.indexOf(' '));
        smallWedge(letter.glyph, gap);
    }
    return { ...line, width: line.width - kern };
}

// The second Prince Street tablet uses a smaller wedge and a
// single piece of ivory glass tight against the end of the T.
// https://commons.wikimedia.org/wiki/File:Prince_Street_Station_Mosaic_Tile_001.jpg
function princeLine(text: string, ordinals = false) {
    const line = typeset(text, 'dual', false, ordinals);
    let width = 0;
    for (const [i, letter] of line.letters.entries()) {
        if (letter.key === '.') {
            letter.glyph = { width: 1, face: [rectangle(0, 15, 1, 1)], outline: [] };
        }
        if (letter.key === ' ') smallWedge(letter.glyph);
        if (i) {
            const pair = line.letters[i - 1].key + letter.key;
            width += pair === 'T.' ? -.42 : pair === 'ST' ? 2.55 : '.,'.includes(letter.key) ? 1 : dualGap;
        }
        letter.x = width;
        width += letter.glyph.width;
    }
    return { ...line, width };
}

type Lettering = Pick<Design, 'style' | 'tablet' | 'ordinals'>;

export function nameLine(text: string, { style, tablet, ordinals }: Lettering) {
    if (tablet === 'caravel') return typeset(text, 'caravel', true, ordinals);
    if (tablet === 'princeStop') return princeLine(text, ordinals);
    if (tablet === 'sheridan') return sheridanLine(text);
    if (isCanal(tablet)) return canalLine(text);
    if (isCanarsie(tablet) && !trackPanelFrame(tablet) && tablet !== 'mosaicPier') return canarsieLine(text, tablet);
    const form = isIrtGlass(tablet) || isIndTablet(tablet) ? tablet : style;
    return typeset(text, form, false, ordinals);
}

interface Measure {
    width: number;
    target?: number;
    letters: ({ key: string; x: number } & ({ width: number } | { glyph: { width: number } }))[];
}

function measureRows(text: string, design: Lettering, layout: Design['layout']): {
    upper: Measure; lower?: Measure; reserve?: number; scale?: number;
} {
    if (design.tablet === 'mosaicPier') return { upper: pierLine(text) };
    const frame = indFrame(design.tablet);
    switch (frame?.form) {
        case 'passage': return { upper: passageLine(text, frame.setting) };
        case 'band': return { upper: bandLine(text) };
        case 'ribbon': return { upper: ribbonLine(text) };
        case 'marker': return { upper: markerLine(text) };
        case 'squares': return { upper: squareName(text, design.tablet) };
        case 'guide': return { upper: guideLine(text) };
        case 'newtown': return newtownRows({ text, line2: text, layout });
        case 'museum': return { upper: museumLine(text) };
        case 'transfer': return transferRows(frame, { text, line2: text, layout });
        case 'downtown': return downtownRows({ text, line2: text, layout }, frame);
        case 'crosstown': return crosstownRows({ text, line2: text, layout }, frame);
        case 'stair': return { upper: stairLine(text) };
        case 'penn': case 'name': case 'lower': case undefined: {
            const pair = pairedLetters(frame, layout);
            return pair ? { upper: pair.upper(text), lower: pair.lower(text) } : { upper: nameLine(text, design) };
        }
        default: return frame satisfies never;
    }
}

// A name with many narrow letters can look unbalanced even when each line
// has the same character count. Find the space nearest the visual midpoint.
export function balanceLines(input: string, design: Lettering, layout: Design['layout'] = 'equal'): [string, string] {
    const original = input.trim().replace(/\s+/g, ' ');
    // An extra space can join two full lines. Measure only supported glyphs,
    // including normalized curly quotes and long dashes from pasted names.
    const normalized = lettering(original, maxLength * 2 + 1).text;
    if (!normalized) return [original, ''];
    const text = original.length === normalized.length ? original : normalized;
    // The editor switches to equal lines when balancing. Library previews
    // keep the selected layout, which can use two distinct alphabets.
    const { upper, lower, reserve = 0, scale = 1 } = measureRows(normalized, design, layout);
    const { letters, width, target = width / 2 } = upper;
    // The complete word AND can occupy a single glazed square.
    if (letters.length === 1) return [text, ''];
    let split = Math.ceil(text.length / 2);
    let best = Infinity;
    let wordBreak = false;
    let index = 0;
    let upperEnd = 0;
    for (const [i, letter] of letters.entries()) {
        const { key, x } = letter;
        const advance = 'glyph' in letter ? letter.glyph.width : letter.width;
        const space = key === ' ';
        const remaining = text.length - index - Number(space);
        if (index > 0 && index <= maxLength && remaining <= maxLength) {
            // Keep words and raised ordinals intact unless the line limit
            // leaves no such break, including a full 48-character name.
            const center = space ? x + advance / 2 : x;
            // The break drops the kerning on either side of the
            // space. At MT EDEN the T adds a column before it.
            const difference = lower
                ? Math.abs(upperEnd + reserve - scale * (lower.width - lower.letters[i + Number(space)].x))
                : Math.abs(center - target);
            // A long arrow can outweigh a short name. Never trade a
            // legal word break for a better match between line widths.
            if (space === wordBreak ? difference < best : space) {
                split = index;
                wordBreak = space;
                best = difference;
            }
        }
        upperEnd = x + advance;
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
