import type { PlaceTile, Point } from '../rendering/geometry.ts';
import type { Frame } from './ind/frames.ts';
import { ordinalKeys, type Design } from './design.ts';
import { glassField, pairedCuts } from './ind-cuts.ts';
import { pennCapital, pennGap } from './ind/penn-letters.ts';
import { indGlyph } from './ind.ts';

// The street fills twelve rows. Below it the avenue fits into nine
// without reducing the two-piece thickness of the stems.
// https://commons.wikimedia.org/wiki/File:163rd_Street_Amsterdam_Avenue_Station_Mosaic.jpg
// https://www.nycsubway.org/perl/show?625
function capital(key: string, height: 9 | 12) {
    const { face, box, stroke, arc, diagonal, join, glyph } = pairedCuts();
    const street = height === 12;
    if (street && (key === 'TH' || key === 'RD')) {
        // One-piece stems and a single row underneath the raised pair.
        if (key === 'TH') {
            box(0, 0, 5, 1);
            box(2, 1, 1, 4);
            box(6, 0, 1, 5);
            box(7, 2, 3, 1);
            box(10, 0, 1, 5);
        } else {
            box(0, 0, 1, 5);
            box(1, 0, 2, 1);
            box(3, .5, 1, 2);
            box(1, 2.2, 2, 1);
            diagonal([1.4, 3.2, 2.8, 3.2], [3.4, 5, 4.8, 5]);
            box(5, 0, 1, 5);
            for (const y of [0, 4]) box(6, y, 1.5, 1);
            stroke(7, 1, t => {
                const a = (t - .5) * Math.PI;
                const p = (r: number): Point => [7.5 + r * Math.cos(a), 2.5 + r * Math.sin(a)];
                return [p(2.5), p(1.5)];
            });
        }
        box(0, 6, key === 'TH' ? 11 : 10, 1);
        return glyph(key === 'TH' ? 11 : 10);
    }
    if (street && key === '6') {
        arc(4.75, 5, 4.75, 5, 180, 324);
        box(0, 5, 2, 3);
        arc(4.5, 8, 4.5, 4, 0, 180);
        arc(4.5, 8, 4.5, 4, 228, 360);
        return glyph(9);
    }
    if (street && key === '3') {
        arc(4.2, 3.15, 3.8, 3.15, -145, 90);
        arc(4.2, 8.15, 4.45, 3.85, -90, 147);
        return glyph(9);
    }
    switch (key) {
        case '1': case 'I':
            box(0, 0, 2, height);
            return glyph(2);
        case 'C': case 'O': case '0': {
            const r = street ? 5 : 3;
            const h = street ? 4 : 3;
            arc(r, h, r, h, 180, key === 'C' ? 348 : 360);
            box(0, h, 2, height - 2 * h);
            if (key !== 'C') box(2 * r - 2, h, 2, height - 2 * h);
            arc(r, height - h, r, h, key === 'C' ? 12 : 0, 180);
            return glyph(r * 2);
        }
        case 'A': case 'V': {
            const y = (v: number) => key === 'A' ? v : height - v;
            for (const side of [-1, 1]) {
                diagonal([4 + side * .54, y(0), 4, y(3.17)], [4 + side * 4, y(height), 4 + side * 1.88, y(height)]);
            }
            face.push([[3.46, y(0)], [4.54, y(0)], [4, y(3.17)]]);
            if (key === 'A') box(2.8, height - 3.6, 2.4, 1.85);
            return glyph(8);
        }
        case 'D':
            box(0, 0, 2, height);
            for (const y of [0, height - 2]) box(2, y, 1.4, 2);
            arc(3.4, 3.35, 3.1, 3.35, -90, 0);
            box(4.5, 3.35, 2, height - 6.7);
            arc(3.4, height - 3.35, 3.1, 3.35, 0, 90);
            return glyph(6.5);
        case 'E': case 'F': case 'L': {
            const width = street ? 7 : 6;
            box(0, 0, 2, height);
            if (key !== 'L') {
                box(2, 0, width - 2, 2);
                box(2, height / 2 - 1, width - 3, 2);
            }
            if (key !== 'F') box(2, height - 2, width - 2, 2);
            return glyph(width);
        }
        case 'H':
            for (const x of [0, 4]) box(x, 0, 2, height);
            box(2, height / 2 - 1, 2, 2);
            return glyph(6);
        case 'K':
            box(0, 0, 2, height);
            diagonal([4.7, 0, 7, 0], [2, 3.48, 2, 6.24]);
            diagonal([2, 4.68, 3.55, 3.37], [4.8, height, 7, height]);
            return glyph(7);
        case 'M':
            box(0, 0, 2, height);
            box(8, 0, 2, height);
            diagonal([2, 0, 2, 4.26], [5, 5.18, 5, 9]);
            diagonal([8, 0, 8, 4.26], [5, 5.18, 5, 9]);
            return glyph(10);
        case 'P': case 'R': {
            const radius = street ? 3.5 : 3;
            const x = street ? 4.5 : 4;
            box(0, 0, 2, height);
            for (const y of [0, radius * 2 - 2]) box(2, y, x - 2, 2);
            arc(x, radius, radius, radius, -90, 90);
            if (key === 'R') diagonal([2.25, 2 * radius, 4.6, 2 * radius], [x + radius - 2.35, height, x + radius, height]);
            return glyph(x + radius);
        }
        case 'S': {
            const r = street ? 4 : 3.25;
            const [, upper] = arc(r, r - .8, r - .72, r - .8, -38, -224);
            const [lower] = arc(r, height - r + .34, r, r - .34, -45, 145);
            join(street ? 5 : 4, upper, lower);
            return glyph(r * 2);
        }
        case 'T': {
            const width = street ? 8 : 7;
            box(0, 0, width, 2);
            box(width / 2 - 1, 2, 2, height - 2);
            return glyph(width);
        }
        case 'W':
            for (const x of [0, 4]) {
                diagonal([x, 0, x + 2.1, 0], [x + 2.1, height, x + 3.1, height - 3.5]);
                diagonal([x + 6, 0, x + 4, 0], [x + 3.9, height, x + 3.1, height - 3.5]);
                face.push([[x + 2.1, height], [x + 3.1, height - 3.5], [x + 3.9, height]]);
            }
            return glyph(10);
        case 'Y':
            diagonal([0, 0, 2.35, 0], [3, 5, 4, 3.17]);
            diagonal([8, 0, 5.65, 0], [5, 5, 4, 3.17]);
            face.push([[3, 5], [4, 3.17], [5, 5]]);
            box(3, 5, 2, height - 5);
            return glyph(8);
        case "'":
            face.push([[0, 0], [2, 0], [0, 2]]);
            return glyph(2);
        case '.':
            box(0, height - 2, 2, 2);
            return glyph(2);
        case ' ': return glyph(street ? 6 : 5.5);
        default: {
            const other = indGlyph(key, 0, 'eighth');
            for (const shape of other.face) face.push(shape.map(([x, y]) => [x * height / 16, y * height / 16]));
            return glyph(other.width * height / 16);
        }
    }
}

function spacing(a: string, b: string, height: number) {
    if (!a || a === ' ' || b === ' ') return 0;
    const pair = a + b;
    if (height === 12) {
        if (a === '1') return b === '1' ? 3 : 2;
        if (pair === 'RE' || pair === '63') return 2;
    } else {
        // The pointed W, A and Y nest under each other. The horizontal
        // bars of the T leave room for the wider H and E that follow.
        if (pair === 'AY') return -2;
        if (pair === 'AV') return -1.5;
        if (pair === 'TH' || pair === 'HE') return 2;
        if (pair === 'RA' || pair === 'ED') return 1.5;
        if (a === "'" || ['AM', 'MS', 'VE'].includes(pair)) return 0;
        if (pair === 'WA') return -1;
    }
    if (pair === 'AT') return -1;
    if (pair === 'CA' || pair === 'DA') return 0;
    return 1;
}

function streetLine(text: string, height: 9 | 12, face: 'avenue' | 'penn' = 'avenue') {
    const keys = ordinalKeys(text);
    let width = 0;
    const gap = face === 'penn' ? pennGap : spacing;
    const letters = keys.map((key, i) => {
        const special = face === 'penn' ? pennCapital(key, height) : undefined;
        const glyph = special ?? capital(key, height);
        const x = width + gap(keys[i - 1], key, height);
        width = x + glyph.width;
        return { key, x, glyph };
    });
    return { width, letters };
}

type Line = ReturnType<typeof streetLine>;

export function pairedLetters(frame: Frame | undefined, layout: Design['layout']) {
    if (frame?.form === 'penn') return pennLetters(layout);
    if (frame?.form === 'name' && frame.paired === 'avenue' && layout === 'subtitle') {
        return { upper: (text: string) => streetLine(text, 12), lower: (text: string) => streetLine(text, 9) };
    }
}

export function streetAndAvenue(upper: Line, lower: Line, pitch: number, tile: PlaceTile) {
    const cols = Math.ceil(Math.max(upper.width, lower.width)) + 11;
    const { width, height, inset, unit, draw } = glassField({ cols, rows: 30, courses: 7 }, pitch, tile);
    draw(upper, 3);
    draw(lower, 18);
    return { width, height, inset, glass: { pitch: unit, variation: .12 } };
}

function pennLetters(layout: Design['layout']) {
    return {
        upper: (text: string) => streetLine(text, 12, 'penn'),
        lower: (text: string) => streetLine(text, layout === 'subtitle' ? 9 : 12, 'penn'),
    };
}

// The 1999 and current tablets have the same burgundy surround. The new
// black edge adds half a wall tile all the way around the old glass.
// https://www.nycsubway.org/perl/show?692
// https://www.nycsubway.org/perl/show?144095
export function pennTablet(design: Design, border: 'single' | 'double', pitch: number, tile: PlaceTile) {
    const alphabet = pennLetters(design.layout);
    const upper = alphabet.upper(design.text);
    const lower = design.line2 ? alphabet.lower(design.line2) : undefined;
    const rows = !lower ? 18 : design.layout === 'subtitle' ? 30 : 33;
    const cols = Math.ceil(Math.max(upper.width, lower?.width ?? 0)) + 9;
    const courses = !lower ? 5 : rows === 30 ? 7 : 8;
    const { width, height, inset, unit, draw } = glassField({ cols, rows, courses, border, align: Math.round }, pitch, tile);
    draw(upper, 3);
    if (lower) draw(lower, 18);
    return { width, height, inset, glass: { pitch: unit, variation: .12 } };
}
