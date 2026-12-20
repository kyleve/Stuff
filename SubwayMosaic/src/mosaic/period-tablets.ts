import { random, rectangle, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import type { Design } from './design.ts';
import { placeLine, typeset } from './lines.ts';
import { paintedBlockCount } from './pier-numerals.ts';
import { disc } from './walls/geometry.ts';

// The 1968 photograph has a continuous right stroke on the 9. Join
// consecutive vertical cuts and leave bridges around the crossbars.
export function stencilLine(text: string): ReturnType<typeof typeset> {
    const digits = ['abcdef', 'bc', 'abdeg', 'abcdg', 'bcfg', 'acdfg', 'acdefg', 'abc', 'abcdefg', 'abcdfg'];
    const letters = Array.from(text, (key, i) => {
        const strokes = digits[Number(key)];
        const face: Polygon[] = [];
        for (const [stroke, y] of [['a', 0], ['g', 6.9], ['d', 13.8]] as const) {
            if (!strokes.includes(stroke)) continue;
            const left = y === 13.8 && !strokes.includes('e') ? 0 : 2.9;
            const right = y === 0 && !strokes.includes('b') ? 8 : 5.1;
            face.push(rectangle(left, y, right - left, 2.2));
        }
        for (const [a, b, x] of [['f', 'e', 0], ['b', 'c', 5.8]] as const) {
            if (!strokes.includes(a) && !strokes.includes(b)) continue;
            const y = strokes.includes(a) ? 0 : 6.9;
            const end = strokes.includes(b) ? 16 : 9.1;
            face.push([[x, y], [x + 1.4, y], [x + 2.2, y + .9], [x + 2.2, end - .9], [x + 1.4, end], [x, end]]);
        }
        return { x: 9 * i, key, glyph: { width: 8, face, outline: [] } };
    });
    return { letters, width: 9 * letters.length - 1 };
}

// On the West 4 St column the enamel has worn back almost to the numeral.
// The long vertical losses on the Forest Hills plate reach up from the
// bottom corners, with a separate bite taken out of its right edge.
function wornFace(number: boolean, h: number): Polygon {
    const contour: Polygon = number ? [
        [1.45, 5], [1.2, 3.9], [2.5, 1.8], [3.7, 1.56], [3.8, .94], [5.1, 1.28],
        [6, .78], [8.95, .95], [9.35, 2.1], [10.5, 1.21], [12.2, 2.4], [11.85, 5.2],
        [12.12, 6.45], [11.75, 8.55], [12.35, 11.6], [12.05, 12], [13.26, 14.25],
        [12.92, 16.33], [13.44, 18.5], [12.55, 21.35], [11.77, 21.55], [11.05, 22.41],
        [7.92, 22.2], [6.92, 22.76], [4.36, 22.82], [3.3, 23.5], [1.16, 21.16],
        [.94, 19.15], [1.28, 17], [.72, 14.8], [1.5, 10.64], [1.11, 9.5], [1.99, 6.86],
    ] : [
        [1, 1.4], [15, .8], [18, 3.8], [23, 2.3], [24, .87], [42, 1.2], [46, 3.8],
        [50, .8], [69, .9], [68.55, h * .3], [67, h * .33], [66.9, h * .36],
        [68.8, h * .38], [69, h * .84], [66.7, h * .83], [67, h * .88], [65.92, h * .9],
        [66.74, h * .95], [65.25, h - 1], [4, h - 1], [2.8, h * .95], [3.5, h * .88],
        [3, h * .81], [1, h * .81], [1.3, h * .18], [2.6, h * .16], [1, h * .12],
    ];
    const rand = random(4);
    const tooth = number ? .35 : .78;
    return contour.flatMap(([x, y], i) => {
        const next = contour[(i + 1) % contour.length];
        const dx = next[0] - x, dy = next[1] - y;
        const length = Math.hypot(dx, dy);
        const count = Math.ceil(length / tooth);
        return Array.from({ length: count }, (_, j): Point => {
            const offset = j ? (rand() - .5) * tooth / length : 0;
            return [x + dx * j / count - dy * offset, y + dy * j / count + dx * offset];
        });
    });
}

export function vintageBoard(
    tablet: 'enamel' | 'serifEnamel' | 'painted' | 'pillar' | 'number',
    width: number, height: number, tile: PlaceTile, originalWidth = width,
) {
    if (tablet === 'painted') {
        // Numerals at 23 St each occupy a separate glazed block. Keep the
        // joint between them and continue the course for longer inscriptions.
        const count = paintedBlockCount(originalWidth);
        const pitch = width / count;
        for (let i = 0; i < count; i++) tile(rectangle(i * pitch, 0, pitch, height), 'field', 1.5);
        return;
    }

    // Folded steel edge, chipped vitreous enamel and four slotted fasteners.
    tile(rectangle(0, 0, width, height), 'outer', 1.1);
    tile(rectangle(.45, .45, width - .9, height - .9), 'rim', 1.5);
    const number = tablet === 'number', pillar = tablet === 'pillar';
    const face = number || pillar ? wornFace(number, height) : rectangle(.95, .95, width - 1.9, height - 1.9);
    tile(face, 'field', 1.65);
    // The paint brush stores indices. Keep the spacing seed and original
    // chip count when narrowing the single-number plate.
    const rand = random(230);
    for (const y of [1, height - 1]) {
        for (let x = 1; x < originalWidth - 3; x += 1.5 + 7 * rand()) {
            const depth = (.4 + rand()) * (y === 1 ? 1 : -1);
            const u = x * width / originalWidth;
            tile([[u, y], [u + .23, y + .74 * depth], [u + .75, y + .64 * depth],
                [u + .92, y + depth], [u + 1.44, y + .34 * depth], [u + 2, y]], 'trim', 1.4);
        }
    }
    const margin = number ? 1.65 : 2.7;
    for (const x of [margin, width - margin]) {
        for (const y of [margin, height - margin]) {
            const topBolt = pillar && y === margin;
            const cx = topBolt ? (x === margin ? 19 : width - 19) : x;
            const cy = topBolt ? 3.75 : y;
            const r = topBolt ? 2.66 : number ? .7 : 1.15;
            const angle = rand() * Math.PI, a = r * .5 * Math.cos(angle), b = r * .5 * Math.sin(angle);
            tile(disc(cx, cy, r), 'trim', 1.4);
            tile(disc(cx, cy - .1, .74 * r), pillar || number ? 'rim' : 'accent', 1.85);
            tile([[cx - a, cy - b], [cx + a, cy + b], [cx + a - .38 * b, cy + b + .38 * a],
                [cx - a - .38 * b, cy - b + .38 * a]], 'outer', 1.8);
        }
    }
}

// The narrow plate at Forest Hills uses the first name above a rule
// and the neighborhood below. Preserve the CONTI- / NENTAL break while
// letting new names wrap within each of the editor’s two text fields.
export function pillarPlate(design: Design, tile: PlaceTile) {
    function rows(text: string) {
        const words: string[] = [];
        for (let word of text.split(/ +/)) {
            while (word.length > 6) {
                words.push(word.slice(0, 5) + '-');
                word = word.slice(5);
            }
            if (word) words.push(word);
        }
        return words.map(word => typeset(word, 'irt', true, design.ordinals));
    }
    const top = rows(design.text), bottom = rows(design.line2 ?? '');
    const scale = design.layout === 'subtitle' ? .625 : 1;
    const width = 70;
    const divider = 6 + 22 * top.length;
    const height = divider + 6 + (bottom.length ? 4 + 22 * scale * bottom.length : 0);
    vintageBoard('pillar', width, height, tile);
    function stamp(lines: typeof top, start: number, size: number) {
        for (const [i, line] of lines.entries()) {
            const continued = i > 0 && lines[i - 1].letters.at(-1)?.key === '-';
            const squeeze = Math.min(.8, (continued ? 53 : width - 8) / (line.width * size));
            const span = line.width * size * squeeze;
            const center = line.letters.at(-1)?.key === '-' ? 4 + span / 2 :
                continued ? width - 4 - span / 2 : width / 2;
            placeLine(line, width / 2, start + (11 + 22 * i) * size, size, (shape, material) => {
                if (material === 'letter') {
                    tile(shape.map(([x, y]) => [center + (x - width / 2) * squeeze, y]), material, 1.65);
                }
            });
        }
    }
    stamp(top, 6, 1);
    if (bottom.length) {
        tile(rectangle(10, divider + 1, width - 20, 1.4), 'letter', 1.65);
        for (const x of [19, width - 19]) tile(disc(x, divider, 2.45), 'outer', 1.85);
        stamp(bottom, divider + 6, scale);
    }
    return { width, height, inset: 0 };
}
