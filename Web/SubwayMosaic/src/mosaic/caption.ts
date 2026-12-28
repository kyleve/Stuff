import { rectangle, type PlaceTile, type Polygon } from '../rendering/geometry.ts';
import type { Size } from '../rendering/size.ts';
import { classicGlyph } from './classic.ts';
import type { Design } from './design.ts';
import { indGlyph } from './ind.ts';

// The black-and-white strip under the Lorimer tablet uses the same
// individual glazed squares as the IND street captions. A space is a
// blank tile. A suffix and its underline fit on a single tile together.
export function captionLetters(text: string, keepSpace = false) {
    const keys = text.match(/(?<=\d)(?:ST|ND|RD|TH)\b|./g) ?? [];
    let width = 0;
    const letters = keys.map((key, index) => {
        const x = width;
        // Retain the position of a suppressed space for line balancing.
        const blank = !keepSpace && key === ' ' && keys[index - 1]?.length === 2;
        if (!blank) width++;
        return { key, x, width: blank ? 0 : 1 };
    });
    return { letters, width };
}

function mark(key: string, ind: boolean) {
    const ink: Polygon[] = [];
    function letter(ch: string, x: number, top: number, w: number, h: number) {
        const { face, width } = ind ? indGlyph(ch, 0, 'print') : classicGlyph(ch, true, 1, true);
        const cap = ch === ',' ? 18 : 16;
        for (const shape of face) ink.push(shape.map(([u, v]) => [x + u * w / width, top + v * h / cap]));
    }
    if (key.length === 2) {
        letter(key[0], .14, .09, .32, .32);
        letter(key[1], .54, .09, .32, .32);
        ink.push(rectangle(.16, .51, .68, .06));
    } else if (key === 'c') {
        letter('C', .16, .35, .6, .55);
    } else if (key !== ' ') {
        const width = key === 'I' ? .17 : '1.,!'.includes(key) ? .37 : .84;
        letter(key, .5 - width / 2, .09, width, .82);
    }
    return ink;
}

// Each half of the arrow belongs to one square, with the joint cutting
// through the head or the feathers. Reflect both the order and the ink.
function end(head: boolean, right: boolean) {
    const halves: Polygon[] = head ? [
        [[.08, .47], [.99, .33], [.99, .67], [.08, .53]],
        [[.01, .33], [.24, .29], [.24, .42], [.99, .42], [.99, .58], [.24, .58], [.24, .71], [.01, .67]],
    ] : [
        [[.12, .31], [.99, .31], [.99, .69], [.12, .69], [.22, .5]],
        [[.01, .31], [.25, .31], [.32, .42], [.99, .42], [.99, .58], [.32, .58], [.25, .69], [.01, .69]],
    ];
    if (right) {
        halves.reverse();
        for (const piece of halves) for (const p of piece) p[0] = 1 - p[0];
    }
    return halves.map(piece => [piece]);
}

export function captionStrip(design: Design, grid: Size) {
    const squares: Polygon[][] = [];
    const ind = design.style === 'ind';
    for (const { text, arrow } of design.directions ?? []) {
        if (squares.length) squares.push([]);
        if (arrow !== 'none') squares.push(...end(arrow !== 'right', false));
        // Grand and Elmhurst Avenues leave a black square
        // between TH and AVE. The shorter numbered streets close that gap.
        const letters = captionLetters(text, design.tablet === 'indOpen').letters;
        for (const { key, width, x } of letters) {
            // The McClellan St exit gives the lowercase c its own square.
            const smallC = design.tablet === 'indSoldier' && x === 1 && /^MC[A-Z]/.test(text);
            if (width) squares.push(mark(smallC ? 'c' : key, ind));
        }
        if (arrow !== 'none') squares.push(...end(arrow !== 'left', true));
    }
    if (squares.length) return row(squares, grid);
}

export function captionName(design: Design, pitch: number, place: PlaceTile) {
    const spaced = design.tablet === 'indSpaced';
    const text = design.line2 ? [design.text, design.line2] : [design.text];
    const lines = text.map(value => {
        const squares: Polygon[][] = [];
        for (const { key, width } of captionLetters(value).letters) {
            if (!width) continue;
            if (spaced) squares.push([]);
            squares.push(mark(key, true));
        }
        if (spaced) squares.push([]);
        return squares;
    });
    // Both lines cover the same rectangular bed. Use blank end tiles
    // to keep their joints aligned, even when just one square is spare.
    const columns = Math.max(...lines.map(line => line.length));
    const width = columns * pitch;
    lines.forEach((line, index) => {
        const first = Math.floor((columns - line.length) / 2);
        const padded = Array.from({ length: columns }, (_, i) => line[i - first] ?? []);
        drawSquares(padded, 0, pitch * index, pitch, pitch, place);
    });
    return { width, height: pitch * lines.length };
}

function drawSquares(squares: Polygon[][], x: number, y: number, pitch: number, height: number, tile: PlaceTile) {
    squares.forEach((print, i) => tile(rectangle(x + i * pitch, y, pitch, height), 'caption', 0, print));
}

function row(squares: Polygon[][], { width: pitch, height }: Size) {
    const width = pitch * squares.length;
    function draw(cx: number, cy: number, tile: PlaceTile) {
        const x = cx - width / 2, y = cy - height / 2;
        drawSquares(squares, x, y, pitch, height, tile);
        return { x, y, width, height };
    }
    return { width, height, draw };
}
