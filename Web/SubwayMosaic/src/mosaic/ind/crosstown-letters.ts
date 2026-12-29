import type { PlaceTile } from '../../rendering/geometry.ts';
import { ordinalKeys, type Design } from '../design.ts';
import { glassField } from '../ind-cuts.ts';
import { crosstownCapital, type Height } from './crosstown-capitals.ts';
import type { Frame } from './frames.ts';

type Setting = Extract<Frame, { form: 'crosstown' }>['setting'];
type Copy = Pick<Design, 'text' | 'line2' | 'layout'>;

// The black tablets in Greenpoint leave two columns between most
// letters. Farther south the L and T interlock, as do the A and V.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Fulton_Street_Mosaic_Name_Tablet.jpg
function gap(left: string, right: string, next: string, h: Height, setting: Setting) {
    if (!left || left === ' ') return 0;
    if (right === ' ') {
        if (h === 15 && setting === 'south' && next === 'S') return -3;
        return left === 'T' || left === 'N' && h === 12 && setting === 'south' ? 1 : 0;
    }
    const pair = left + right;
    // At Clinton and Myrtle the sloping V sits on a half joint.
    // The period ends on a whole square again.
    if (h === 12 && setting === 'south' && pair === 'AV') return -1.5;
    if (pair === 'AV' || pair === 'TA') return -2;
    if (pair === 'WA') return -1;
    // The fork of a nine-row Y starts half a piece inside the
    // right stroke of A at the spacing used on the taller panels.
    if (pair === 'AY') return h === 9 ? -2 : -3;
    if (pair === 'AT' || pair === 'VA') return -1;
    if (right === '-' || left === '-') return 3;
    if (h === 9) {
        if (pair === 'ND') return 3;
        return ['GR', 'RA', 'AN', 'TR', 'RE'].includes(pair) ? 2 : 1;
    }
    if (h === 12) {
        if (setting === 'metropolitan') return ['RO', 'OP', 'OL', 'E.'].includes(pair) ? 2 : 1;
        if (pair === 'V.') return -2.5;
        if (pair === 'AS') return 0;
        if (['IN', 'HI', 'IL', 'NG', 'HB', 'MY', 'ON'].includes(pair)) return 3;
        return ['RT', 'LO', 'WI', 'BY', 'TO', 'GT'].includes(pair) ? 1 : 2;
    }
    if (setting === 'north') {
        if (pair === 'OI') return 4;
        if (['NP', 'IN'].includes(pair)) return 3;
        return ['AS', 'SS', 'AU', 'NT', 'E.'].includes(pair) ? 1 : 2;
    }
    if (setting === 'broadway') return ['BR', 'OA'].includes(pair) ? 1 : 2;
    if (pair === 'LT') return -2;
    if (pair === 'T.') return -2;
    if (pair === 'ST') return 0;
    if (['HI', 'IN', 'NG', 'UL', 'ON'].includes(pair)) return 3;
    return ['SO', 'VE', 'AS', 'SS'].includes(pair) ? 1 : 2;
}

function line(text: string, h: Height, setting: Setting) {
    const narrow = setting === 'north' || setting === 'metropolitan';
    let width = 0;
    const letters = ordinalKeys(text).map((key, i, keys) => {
        const glyph = crosstownCapital(key, h, 7319 + i * 1337 + key.charCodeAt(0), narrow);
        const space = gap(keys[i - 1], key, keys[i + 1], h, setting);
        const x = width + space;
        width = x + glyph.width;
        return { x, key, glyph };
    });
    return { letters, width };
}

export function crosstownRows({ text, line2, layout }: Copy, { setting }: { setting: Setting }) {
    const upper = line(text, line2 ? 12 : 15, setting);
    const lower = line2 ? line(line2, layout === 'subtitle' ? 9 : 12, setting) : undefined;
    return { upper, lower };
}

export function crosstownTablet(design: Design, frame: { setting: Setting }, pitch: number, place: PlaceTile) {
    const { upper, lower } = crosstownRows(design, frame);
    const subtitle = lower && design.layout === 'subtitle';
    const rows = !lower ? 19 : subtitle ? 30 : 31;
    // Leave the hanging hyphen outside the centered street name,
    // but reserve room for it even when that line is the longer one.
    const hanging = lower && design.text.endsWith('-') ? 7 : 0;
    const run = Math.max(upper.width + hanging, lower?.width ?? 0);
    // The period fits entirely under the last two squares of the
    // T at Fulton. Allow for its two columns in the margin instead.
    const margins = { north: 6, south: design.text.endsWith('ST.') ? 9 : 7, broadway: 15, metropolitan: 14 };
    const padding = lower ? subtitle ? 14 : 10 : margins[frame.setting];
    const { width, height, inset, unit, draw } = glassField({
        cols: Math.ceil(run - 1e-6) + padding, rows, courses: lower ? 7 : 5,
        square: !lower && frame.setting === 'north',
        align: lower && !subtitle ? Math.floor : Math.round,
    }, pitch, place);
    // The northern tablets leave the period outside the centered
    // street name. Farther south AVE. includes it in the full run.
    const hangingDot = !lower && frame.setting === 'north' || subtitle && frame.setting === 'metropolitan';
    const dot = hangingDot && design.text.endsWith('.') ? 2 : 0;
    draw({ ...upper, width: upper.width - hanging - dot }, subtitle ? 1.5 : 2);
    if (lower) draw(lower, subtitle ? 17.5 : 17);
    // South of Broadway pale grout shows between the green squares.
    // The lettering keeps the closer joints of the black tablets.
    const joints = { field: frame.setting === 'south' ? .123 : .056, letter: .056 };
    return { width, height, inset, glass: { pitch: unit, variation: .16, joints } };
}
