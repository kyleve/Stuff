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

function mark(key: string, stamp: (piece: Polygon) => void) {
    function letter(ch: string, x: number, top: number, w: number, h: number) {
        const { face, width } = classicGlyph(ch, true, 1, true);
        for (const shape of face) stamp(shape.map(([u, v]) => [x + u * w / width, top + v * h / 16]));
    }
    if (key.length === 2) {
        letter(key[0], .14, .09, .32, .32);
        letter(key[1], .54, .09, .32, .32);
        stamp(rectangle(.16, .51, .68, .06));
    } else if (key !== ' ') {
        const width = key === 'I' ? .17 : '1.,!'.includes(key) ? .37 : .84;
        letter(key, .5 - width / 2, .09, width, .82);
    }
}

export function captionStrip(design: Design, pitch: number) {
    const labels = (design.directions ?? []).map(({ text, arrow }) => ({ keys: inscription(text), arrow }));
    if (!labels.length) return;
    const count = labels.reduce((sum, { keys, arrow }) => sum + keys.length + (arrow === 'none' ? 0 : 4), 0)
        + labels.length - 1;
    const width = pitch * count;
    function draw(cx: number, cy: number, tile: PlaceTile) {
        const x = cx - width / 2, y = cy - pitch / 2;
        let index = 0;
        const marks = Array.from({ length: count }, (): Polygon[] => []);
        const stamp = (piece: Polygon) => {
            // Arrow pieces are split at the joint, so each polygon belongs
            // to exactly one glazed tile even when the arrow is reversed.
            const column = index + Math.floor(piece[0][0]);
            marks[column].push(piece.map(([a, b]) => [x + (index + a) * pitch, y + b * pitch]));
        };
        function end(head: boolean, right: boolean) {
            // The joint between the two squares passes through the arrowhead.
            const segment = (piece: Polygon) => stamp(piece.map(([u, v]) => [right ? 2 - u : u, v]));
            if (head) {
                segment([[.08, .47], [.99, .33], [.99, .67], [.08, .53]]);
                segment([[1.01, .33], [1.24, .29], [1.24, .42], [1.99, .42],
                    [1.99, .58], [1.24, .58], [1.24, .71], [1.01, .67]]);
            } else {
                segment([[.12, .31], [.99, .31], [.99, .69], [.12, .69], [.22, .5]]);
                segment([[1.01, .31], [1.25, .31], [1.32, .42], [1.99, .42],
                    [1.99, .58], [1.32, .58], [1.25, .69], [1.01, .69]]);
            }
            index += 2;
        }
        for (const { keys, arrow } of labels) {
            if (arrow !== 'none') end(arrow !== 'right', false);
            for (const key of keys) {
                mark(key, stamp);
                index++;
            }
            if (arrow !== 'none') end(arrow !== 'left', true);
            index++;
        }
        marks.forEach((print, i) => tile(rectangle(x + i * pitch, y, pitch, pitch), 'caption', 0, print));
        return { x, y, width, height: pitch };
    }
    return { width, height: pitch, draw };
}
