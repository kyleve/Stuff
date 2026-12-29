import type { Point } from '../../rendering/geometry.ts';
import { ordinalKeys, type Design } from '../design.ts';
import { letterCuts } from '../ind-cuts.ts';
import type { Frame } from './frames.ts';
import { highExitLine } from './high-letters.ts';
import { inlineLetter, inlineLine } from './inline-letters.ts';
import { apex, exitSuffix, fourRowLetter } from './short-letters.ts';
import { underpassCapital, underpassGap } from './underpass-letters.ts';
import { steinwayCapital, steinwayGap } from './steinway-letters.ts';

type Transfer = Extract<Frame, { form: 'transfer' }>;
type Setting = Transfer['setting'];

// The conjunction sits one course below the six-course capitals.
// https://commons.wikimedia.org/wiki/File:Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-2.jpg
// https://commons.wikimedia.org/wiki/File:Long_Island_City_%26_Jamaica_Directional_Tile.JPG
function conjunction(key: string, narrow: boolean) {
    if (key !== 'A' && key !== 'N' && key !== 'D') throw new Error('Expected the letters of AND');
    const { width, face } = key === 'A' ? apex(narrow ? 4 : 4.5, 4) : fourRowLetter(key);
    return { width, face: face.map(piece => piece.map(([x, y]): Point => [x, y + 1])) };
}

// A repeated six-course alphabet. The lower bowl of the B takes an
// extra row. The R has a diagonal leg that swings out under the O.
// https://commons.wikimedia.org/wiki/File:Brooklyn_Directional_Tile.JPG
function capital(key: string, narrow: boolean) {
    const { box, glyph, turn, face } = letterCuts();
    switch (key) {
        case 'A': return apex(narrow ? 4 : 5, 6);
        case 'B':
            box(0, 0, 1, 6);
            for (const y of [0, 2, 5]) box(1, y, 1.42, 1);
            turn(1, [2.42, 0, 2.42, 1], [3.11, .08, 2.65, 1.05], [3.65, .49, 2.89, 1.28],
                [3.88, 1.15, 2.93, 1.52], [3.75, 1.88, 2.8, 1.86], [3.28, 2.34, 2.42, 2]);
            face.push([[2.42, 2], [3.28, 2.34], [3.15, 2.98], [2.42, 3]]);
            turn(1, [3.28, 2.34, 3.15, 2.98], [3.89, 2.92, 3, 3.44], [4, 3.94, 3, 3.94],
                [3.91, 5.09, 3, 4.5], [3.22, 5.83, 2.79, 4.87], [2.42, 6, 2.42, 5]);
            face.push([[2.42, 3], [3.15, 2.98], [3, 3.44]]);
            return glyph(4);
        case 'R':
            box(0, 0, 1, 6);
            for (const y of [0, 3]) box(1, y, 1.39, 1);
            turn(1, [2.39, 0, 2.39, 1], [3.31, .29, 2.69, 1.22],
                [3.94, 1.11, 3, 1.59], [4, 2, 3, 2], [3.9, 2.93, 3, 2.43],
                [3.28, 3.74, 2.69, 2.76], [2.39, 4, 2.39, 3]);
            turn(1, [1.53, 4, 2.39, 4], [2.22, 4.65, 3.28, 3.74],
                [3.01, 5.42, 4.08, 4.77], [3.61, 6, 5, 6]);
            return glyph(5);
        case 'M':
            box(0, 0, 1, 6);
            box(4, 0, 1, 6);
            for (const side of [-1, 1]) {
                const x = (d: number) => 2.5 + side * d;
                face.push([[x(1.5), 0], [x(1.12), .97], [x(1.5), 1.1]]);
                turn(1, [x(1.12), .97, x(1.5), 1.1], [x(.75), 1.94, x(1.5), 2.29],
                    [x(.38), 2.92, x(1.13), 3.2], [2.5, 3.9, x(.75), 4.18], [2.5, 5, x(.38), 5.08]);
                face.push([[2.5, 5], [x(.38), 5.08], [2.5, 6]]);
            }
            return glyph(5);
        case 'N':
            for (const x of [0, 3]) box(x, 0, 1, 6);
            face.push([[1, 0], [1.43, .83], [1, 1.07]]);
            turn(1, [1.43, .83, 1, 1.07], [1.94, 1.81, 1, 2.15],
                [2.48, 2.85, 1.52, 3.15], [3, 3.85, 2.06, 4.19], [3, 4.93, 2.57, 5.17]);
            face.push([[2.57, 5.17], [3, 4.93], [3, 6]]);
            return glyph(4);
        case 'O': case '0':
            for (const x of [0, 3]) box(x, 1.5, 1, 3);
            for (const side of [-1, 1]) {
                const arc = (a: number, inset: number): Point => [
                    2 + Math.cos(a) * (2 - inset), 3 + side * (1.5 + (1.5 - inset) * Math.sin(a)),
                ];
                for (let i = 0; i < 10; i++) {
                    const a = i * Math.PI / 10, b = (i + 1) * Math.PI / 10;
                    face.push([arc(a, 0), arc(b, 0), arc(b, 1), arc(a, 1)]);
                }
            }
            return glyph(4);
        case 'H':
            for (const x of [0, 3]) box(x, 0, 1, 6);
            box(1, 2, 2, 1);
            return glyph(4);
        case 'L':
            box(0, 0, 1, 6);
            box(1, 5, 3, 1);
            return glyph(4);
        case 'K':
            box(0, 0, 1, 6);
            turn(1, [2.71, 0, 4.04, 0], [2.09, .96, 3.41, .99],
                [1.52, 1.82, 2.69, 1.97], [1, 2.55, 2.12, 2.92], [1, 4.18, 1.48, 3.63]);
            turn(1, [2.12, 2.92, 1.48, 3.63], [2.78, 3.82, 2.03, 4.28],
                [3.31, 4.47, 2.62, 5.04], [4.5, 6, 3.35, 6]);
            return glyph(4.5);
        case 'Y':
            for (const side of [-1, 1]) {
                const x = (d: number) => 2.5 + side * d;
                turn(1, [x(2.5), 0, x(1.39), 0], [x(1.93), .98, x(.92), .85],
                    [x(1.23), 2.06, x(.41), 1.68], [x(.5), 3.12, 2.5, 2.28]);
            }
            face.push([[2, 3.12], [2.5, 2.28], [3, 3.12]]);
            box(2, 3.12, 1, 2.88);
            return glyph(5);
        case 'J':
            box(3, 0, 1, 4);
            turn(1, [4, 4, 3, 4], [3.8, 5, 2.88, 4.42], [3.02, 5.75, 2.49, 4.85],
                [2, 6, 2, 5], [.91, 5.76, 1.55, 4.84], [.21, 5.06, 1.14, 4.52], [0, 4, 1, 4]);
            return glyph(4);
        case 'ST': case 'TH': case 'ND': case 'RD': return exitSuffix(key, 'street');
        // The 4 at Court Square projects half a square past its stem.
        // The 5 shares the straight top and turns around a flat shoulder.
        // https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-11)_29_-_IND_Crosstown_Mezzanine.jpg
        case '4':
            box(3, 0, 1, 6);
            box(0, 4, 3, 1);
            box(4, 4, .5, 1);
            face.push([[3, 0], [2.29, .94], [3, 1.68]]);
            turn(1, [2.29, .94, 3, 1.68],
                [1.69, 1.74, 2.49, 2.36], [1.06, 2.6, 1.87, 3.23], [0, 4, 1.27, 4]);
            return glyph(4.5);
        case '5':
            box(0, 0, 4, 1);
            box(0, 1, 1, 1.35);
            face.push([[0, 2.35], [1, 2.35], [1, 3]]);
            box(1, 2, 1, 1);
            turn(1, [2, 2, 2, 3], [2.97, 2.24, 2.48, 3.12], [3.73, 2.96, 2.88, 3.56],
                [4, 4, 3, 4], [3.75, 5.02, 2.87, 4.51], [3, 5.77, 2.49, 4.87],
                [2, 6, 2, 5], [1.03, 5.85, 1.47, 4.91], [0, 5.18, .69, 4.42]);
            return glyph(4);
        default: return inlineLetter(key, 6);
    }
}

function space(a: string, b: string, street: boolean) {
    if (street) {
        if (a + b === 'AV') return -1;
        if (a + b === 'OA' || a + b === 'AD') return 0;
        if (a + b === 'RO') return .69;
    }
    switch (a + b) {
        case 'LY': case 'TA': case 'AY': return -1;
        case 'AT': case 'AW': case 'WA': case 'T.': return -.5;
        case 'JA': return -.25;
        case 'RO': case 'YN': case 'TY': case 'AV': case 'VE': return 0;
        case '45': case 'ST': case 'OA': case 'AD':
        case 'OC': case 'KA': case 'MA': case 'AN': case 'HA': case 'TT': case 'KL': case 'AM': case 'AI': case 'CA': return .5;
        default: return 1;
    }
}

// The three-row suffix and shorter R on a street exit belong to
// the frame, so replacing a numbered street keeps the same alphabet.
function transferLine(text: string, setting: Exclude<Setting, 'inline' | 'highExit'>, stacked: boolean) {
    const street = setting === 'street';
    const narrow = setting === 'below' && !stacked;
    const steinway = setting === 'steinway';
    const underpass = setting === 'underpass';
    function letter(key: string, small: boolean) {
        if (small) return conjunction(key, narrow || steinway);
        if (street && key === 'R') return inlineLetter(key, 6);
        if (underpass) return underpassCapital(key) ?? capital(key, false);
        if (steinway) return steinwayCapital(key) ?? capital(key, false);
        return capital(key, narrow);
    }
    function letterGap(a: string, b: string, small: boolean) {
        if (steinway) return steinwayGap(a + b, stacked);
        if (small) return b === 'N' ? .5 : 1;
        if (underpass) return underpassGap(a + b) ?? space(a, b, false);
        return space(a, b, street);
    }
    const letters = [];
    let width = 0;
    let previous = '';
    for (const word of text.split(' ')) {
        const small = word === 'AND';
        if (previous) {
            // The diagonal A tucks in beside the TH at the Avenue
            // exit. The wall pointing to Road leaves room for a full R.
            const numbered = previous.length === 2;
            const gap = small || previous === 'AND' || numbered && word.startsWith('A') ? 2 :
                numbered && word.startsWith('R') ? 5 : underpass ? 3.5 : 3;
            letters.push({ key: ' ', x: width, glyph: { width: gap, face: [] } });
            width += gap;
        }
        const keys = ordinalKeys(word);
        for (const [i, key] of keys.entries()) {
            const glyph = letter(key, small);
            if (i) width += letterGap(keys[i - 1], key, small);
            letters.push({ key, x: width, glyph });
            width += glyph.width;
        }
        previous = small ? word : keys[keys.length - 1];
    }
    return { width, letters };
}

// Both the panel and the line balancer need the final row widths.
// Woodhaven changes the cuts for the subtitle. On the panels with
// a separate arrow, the letters themselves get smaller instead.
export function transferRows(frame: Transfer, { text, line2, layout }: Pick<Design, 'text' | 'line2' | 'layout'>) {
    const { setting } = frame;
    const short = layout === 'subtitle';
    if (setting === 'highExit') {
        return {
            upper: highExitLine(text, frame.variant),
            lower: line2 ? highExitLine(line2, frame.variant) : undefined,
            reserve: 0, scale: 1,
        };
    }
    if (setting === 'inline') {
        return {
            upper: inlineLine(text, 6),
            lower: line2 ? inlineLine(line2, short ? 5 : 6) : undefined,
            reserve: 20, // Eighteen arrow pieces and two clear joints.
            scale: 1,
        };
    }
    return {
        upper: transferLine(text, setting, !!line2),
        lower: line2 ? transferLine(line2, setting, true) : undefined,
        reserve: 0,
        scale: short ? .8 : 1,
    };
}
