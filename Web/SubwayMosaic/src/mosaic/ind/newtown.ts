import type { PlaceTile } from '../../rendering/geometry.ts';
import { ordinalKeys, type Design } from '../design.ts';
import { gridCapital } from './grid-capital.ts';
import { glassField, pairedCuts } from '../ind-cuts.ts';

// Count twelve rows in GRAND and ten in NEWTOWN. Both keep two
// courses in each stem, including on the inside of the G and O.
// https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg
function capital(key: string, h: 10 | 12) {
    const { box, diagonal, arc, face, glyph } = pairedCuts();
    const tall = h === 12;
    switch (key) {
        case 'G': case 'O': case 'C': {
            const r = tall ? 4 : 3.5;
            const end = key === 'O' ? 360 : 341;
            arc(r, 2.68, r, 3, 180, end);
            box(0, 2.68, 2, h - 5.36);
            arc(r, h - 2.68, r, 3, key === 'C' ? 19 : 0, 180);
            if (key === 'O') box(2 * r - 2, 2.68, 2, h - 5.36);
            if (key === 'G') {
                box(2 * r - 4, h / 2 - 1, 4, 2);
                box(2 * r - 2, h / 2 + 1, 2, h / 2 - 3.68);
            }
            return glyph(2 * r);
        }
        case 'R': case 'P': {
            const x = tall ? 5 : 4;
            box(0, 0, 2, h);
            for (const y of [0, 5]) box(2, y, x - 2, 2);
            arc(x, 3, 3, 3, -90, 0);
            box(x + 1, 3, 2, 1);
            arc(x, 4, 3, 3, 0, 90);
            if (key === 'P') return glyph(x + 3);
            diagonal([x - 1.25, 7, x + .91, 6.89], [x + 1.32, h, x + 3.5, h]);
            return glyph(x + 3.5);
        }
        case 'A': case 'V': {
            const a = key === 'A';
            const x = (a ? 5 : 4.75) - (tall ? 0 : .5);
            const y = (v: number) => a ? v : h - v;
            for (const side of [-1, 1]) {
                diagonal([x + side * .73, y(-.19), x, y(3.56)],
                    [x + side * (x - .08), y(h - .15), x + side * (x - 2.03), y(h + .08)]);
            }
            face.push([[x - .73, y(-.19)], [x + .73, y(-.19)], [x, y(3.56)]]);
            if (a) box(x - 2, h - 4, 4, 2);
            return glyph(2 * x);
        }
        case 'N': {
            const w = tall ? 8 : 7;
            box(0, 0, 2, h);
            box(w - 2, 0, 2, h);
            diagonal([2, 0, 2, 4.33], [w - 2, h - 4.33, w - 2, h]);
            return glyph(w);
        }
        case 'D':
            box(0, 0, 2, h);
            for (const y of [0, h - 2]) box(2, y, 3, 2);
            arc(5, 3, 3, 3, -90, 0);
            box(6, 3, 2, h - 6);
            arc(5, h - 3, 3, 3, 0, 90);
            return glyph(8);
        case 'E': case 'F': case 'L': {
            const width = tall ? 8 : 7;
            box(0, 0, 2, h);
            if (key !== 'L') {
                box(2, 0, width - 2, 2);
                box(2, h / 2 - 1.5, width - 4, 2);
            }
            if (key !== 'F') box(2, h - 2, width - 2, 2);
            return glyph(width);
        }
        case 'W':
            for (const side of [-1, 1]) {
                const x = (u: number) => 4.5 + side * u;
                diagonal([x(4.58), .06, x(2.55), -.09], [x(2.36), h, x(1.74), h - 3.57]);
                diagonal([x(.73), 0, x(0), 3.65], [x(1.74), h - 3.57, x(1.16), h]);
                face.push([[x(2.36), h], [x(1.74), h - 3.57], [x(1.16), h]]);
            }
            face.push([[3.77, 0], [5.23, 0], [4.5, 3.65]]);
            return glyph(9);
        case 'T':
            box(0, 0, 8, 2);
            box(3, 2, 2, h - 2);
            return glyph(8);
        case '.':
            box(0, h - 2, 2, 2);
            return glyph(2);
        case ' ': return glyph(6);
        default: return gridCapital(key, undefined, h, h);
    }
}

function gap(a: string | undefined, b: string) {
    if (!a || a === ' ' || b === ' ') return 0;
    switch (a + b) {
        case 'ND': return 3;
        case 'AV': return -1;
        case 'TO': return 1;
        case 'VE': case 'RA': return 1.5;
        default: return a === 'W' || b === 'W' ? 1.5 : 2;
    }
}

function row(text: string, height: 10 | 12) {
    let width = 0;
    const keys = ordinalKeys(text);
    const letters = keys.map((key, i) => {
        const glyph = capital(key, height);
        const x = width + gap(keys[i - 1], key);
        width = x + glyph.width;
        return { key, x, glyph };
    });
    return { width, letters };
}

export function newtownRows({ text, line2, layout }: Pick<Design, 'text' | 'line2' | 'layout'>) {
    return { upper: row(text, 12), lower: line2 ? row(line2, layout === 'subtitle' ? 10 : 12) : undefined };
}

// A hundred columns fit inside twenty wall squares. The G starts
// seven squares in and there are four after the period.
// https://commons.wikimedia.org/wiki/File:Grand_Avenue_Newtown_Mosaic_Tile_002.jpg
export function newtownTablet(design: Design, pitch: number, place: PlaceTile) {
    const { upper, lower } = newtownRows(design);
    const cols = Math.ceil(Math.max(upper.width, lower?.width ?? 0)) + 11;
    const rows = !lower ? 18 : design.layout === 'subtitle' ? 30 : 32;
    const { width, height, inset, unit, draw } = glassField({
        cols, rows, courses: lower ? 7 : 5, align: Math.round,
    }, pitch, place);
    // The top line sits one cut to the right of the rounded center.
    draw({ width: upper.width, letters: upper.letters.map(({ x, glyph }) => ({ x: x + 1, glyph })) }, 3);
    if (lower) draw(lower, 17);
    return { width, height, inset, glass: { pitch: unit, joints: { field: .087, letter: .11 } } };
}
