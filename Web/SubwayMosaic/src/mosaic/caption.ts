import { rectangle, type PlaceTile, type Polygon } from '../rendering/geometry.ts';
import { classicGlyph } from './classic.ts';
import type { Design } from './design.ts';

// The black-and-white strip under the Lorimer tablet uses the same
// individual glazed squares as the IND street captions. A space is a
// blank tile. A suffix and its underline fit on a single tile together.
function inscription(text: string) {
    const keys = text.match(/(?<=\d)(?:ST|ND|RD|TH)\b|./g) ?? [];
    return keys.filter((key, index) => key !== ' ' || keys[index - 1]?.length !== 2);
}

function mark(key: string) {
    const ink: Polygon[] = [];
    function letter(ch: string, x: number, top: number, w: number, h: number) {
        const { face, width } = classicGlyph(ch, true, 1, true);
        for (const shape of face) ink.push(shape.map(([u, v]) => [x + u * w / width, top + v * h / 16]));
    }
    if (key.length === 2) {
        letter(key[0], .14, .09, .32, .32);
        letter(key[1], .54, .09, .32, .32);
        ink.push(rectangle(.16, .51, .68, .06));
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

export function captionStrip(design: Design, pitch: number) {
    const squares: Polygon[][] = [];
    for (const { text, arrow } of design.directions ?? []) {
        if (squares.length) squares.push([]);
        if (arrow !== 'none') squares.push(...end(arrow !== 'right', false));
        squares.push(...inscription(text).map(mark));
        if (arrow !== 'none') squares.push(...end(arrow !== 'left', true));
    }
    if (!squares.length) return;
    const width = pitch * squares.length;
    function draw(cx: number, cy: number, tile: PlaceTile) {
        const x = cx - width / 2, y = cy - pitch / 2;
        squares.forEach((print, i) => tile(rectangle(x + i * pitch, y, pitch, pitch), 'caption', 0, print));
        return { x, y, width, height: pitch };
    }
    return { width, height: pitch, draw };
}
