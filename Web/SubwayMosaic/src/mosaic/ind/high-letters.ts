import { curve, rectangle, type Polygon } from '../../rendering/geometry.ts';
import { ordinalKeys } from '../design.ts';
import type { HighExit } from './frames.ts';
import { gridCapital, type Letter } from './grid-capital.ts';
import { exitSuffix } from './short-letters.ts';

// On the High Street mezzanine the joints continue straight through
// the glass letters. The one-piece stem of T straddles a joint, so
// each piece below the bar is only half a square wide.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_04.jpg
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_05.jpg
// The T on a tight pair moves half a piece toward the preceding
// letter. Shift the outline before cutting it so the stem fills
// whole squares, leaving half pieces at the ends of the bar.
function outline(key: string, variant: HighExit, previous: string): Letter | undefined {
    switch (key) {
        case 'A': {
            const left: Polygon = [[0, 6], [1.51, 0], [2, 0], [2, 2], [1.52, 4],
                [2, 4], [2, 5], [1.26, 5], [1, 6]];
            return { width: 4, face: [left, left.map(([x, y]) => [4 - x, y])] };
        }
        case 'D': return { width: 4, face: [rectangle(0, 0, 1, 6), [
            [1, 0], ...curve(2, 0, 3.33, 0, 4, .85, 4, 2),
            ...curve(4, 4, 4, 5.15, 3.29, 6, 2, 6), [1, 6], [1, 5],
            ...curve(2, 5, 2.62, 5, 3, 4.69, 3, 4),
            ...curve(3, 2, 3, 1.32, 2.52, 1, 2, 1), [1, 1],
        ]] };
        case 'E': case 'F': {
            const narrow = key === 'F' && variant === 'cranberry';
            const face = [rectangle(0, 0, 1, 6), rectangle(1, 0, narrow ? 2.5 : 3, 1), rectangle(1, 2, narrow ? 1.5 : 2, 1)];
            if (key === 'E') face.push(rectangle(1, 5, 3, 1));
            return { width: 4, face };
        }
        case 'L': return { width: 4, face: [rectangle(0, 0, 1, 6), rectangle(1, 5, 3, 1)] };
        case 'M': return { width: 5, face: [[[0, 6], [0, 0], [1, 0], [2.5, 4.31],
            [4, 0], [5, 0], [5, 6], [4, 6], [4, 2.91], [3, 6], [2, 6], [1, 2.91], [1, 6]]] };
        case 'N': return { width: 4, face: [[[0, 6], [0, 0], [1, 0], [3, 4],
            [3, 0], [4, 0], [4, 6], [3, 6], [1, 2], [1, 6]]] };
        case 'O': case '0': case 'U': {
            const bottom: Polygon = [[0, 3],
                ...curve(0, 4, 0, 5.3, .83, 6, 2, 6),
                ...curve(2, 6, 3.17, 6, 4, 5.3, 4, 4), [4, 3], [3, 3],
                ...curve(3, 4, 3, 4.67, 2.67, 5, 2, 5),
                ...curve(2, 5, 1.33, 5, 1, 4.67, 1, 4), [1, 3]];
            const face: Polygon[] = [bottom];
            if (key === 'U') face.push(rectangle(0, 0, 1, 3), rectangle(3, 0, 1, 3));
            else face.push(bottom.map(([x, y]) => [x, 6 - y]));
            return { width: 4, face };
        }
        case 'S': return { width: 4, face: [[
            ...curve(3.78, .62, 2.37, -.51, .11, -.09, .11, 1.65),
            ...curve(.11, 1.65, .11, 3.73, 3, 3.07, 3, 4.36),
            ...curve(3, 4.36, 3, 5.31, 1.37, 5.17, .59, 4.37),
            ...curve(0, 5.06, 1.44, 6.6, 4, 6.12, 4, 4.3),
            ...curve(4, 4.3, 4, 2.27, 1.1, 2.6, 1.1, 1.59),
            ...curve(1.1, 1.59, 1.1, .86, 2.27, .74, 3.16, 1.38),
        ]] };
        case 'T': {
            const tuck = previous === 'S' && variant !== 'paired' || previous === 'L' && variant === 'cranberry';
            const x = tuck ? -.5 : 0;
            return { width: 4, face: [rectangle(x, 0, 4, 1), rectangle(x + 1.5, 1, 1, 5)] };
        }
        case '.': return { width: 1, face: [rectangle(0, 5, 1, 1)] };
    }
}

function letter(key: string, variant: HighExit, previous: string) {
    if (key === 'ST' || key === 'ND' || key === 'RD' || key === 'TH') return exitSuffix(key, 'street');
    return gridCapital(key, outline(key, variant, previous), 6, 6);
}

// The west end has two more FULTON ST. signs. On the narrower one
// the F shares a joint with the U, and the O starts under the T.
// The dots on both sit under the right end of the final T.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-08-23)_12.jpg
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2023-04-17)_05_-_Lower_Mezzanine.jpg
function spacing(previous: string, key: string, variant: HighExit) {
    if (!previous) return 0;
    if (key === '.') return previous === 'T' && variant !== 'paired' ? -1 : 0;
    if (variant === 'cranberry' && (previous === 'F' || previous + key === 'TO')) return 0;
    return 1;
}

function wordGap(width: number, word: string, variant: HighExit) {
    if (word !== 'ST.' && word !== 'ST') return 3;
    if (variant === 'cranberry') return 3;
    if (variant === 'hotel') return 4;
    // Nine columns follow FULTON and eight follow ADAMS on the pair.
    return Math.max(3, Math.min(9, Math.round(.3 * width)));
}

export function highExitLine(text: string, variant: HighExit) {
    const letters = [];
    let width = 0;
    for (const word of text.split(' ')) {
        if (width) {
            const gap = wordGap(width, word, variant);
            letters.push({ key: ' ', x: width, glyph: { width: gap, face: [] } });
            width += gap;
        }
        let previous = '';
        for (const key of ordinalKeys(word)) {
            const glyph = letter(key, variant, previous);
            width += spacing(previous, key, variant);
            letters.push({ key, x: width, glyph });
            width += glyph.width;
            previous = key;
        }
    }
    return { width, letters };
}
