import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { captionSquares } from '../caption.ts';
import type { Design } from '../design.ts';
import { nameLine, placeLine } from '../lines.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

// In these two photographs a little printed copy of the wall sits
// under the name. The Chelsea copy even includes the arrow below it.
// https://commons.wikimedia.org/wiki/File:23rd_St_IND_Eighth_Av_td_(2019-11-15)_06.jpg
// https://commons.wikimedia.org/wiki/File:14th_St–8th_Av_td_(2018-08-16)_05_-_Mezzanine.jpg
export function miniature({ sign, fired, tile, text, line2 }: WallContext, design: Design, mezzanine: boolean) {
    const width = pitch * (mezzanine ? 1.96 : 1.42);
    const cx = sign.x + sign.width / 2;
    const top = sign.y + sign.height + (mezzanine ? .01 : .14) * pitch;
    const box = (x: number, y: number, w: number, h: number) =>
        rectangle(cx + (x - .5) * width, top + y * width, width * w, width * h);
    tile(box(-.014, .012, 1.032, .504), '#68523a', 0, 'plaster');
    tile(box(0, 0, 1, .49), '#d6c5a9', .28, 'plaster');
    const y = mezzanine ? .113 : .045;
    const tablet = mezzanine ? 'indFourteenth' : 'indChelsea';
    if (mezzanine) tile(box(0, .007, 1, .068), '#b76a18', .3, 'plaster');
    const seams: Polygon[] = [];
    for (let i = 1; i < 16; i++) seams.push(rectangle(i / 16, 0, .005, 1));
    for (let j = 1; j < 5; j++) seams.push(rectangle(0, j / 5, 1, .016));
    fired(box(0, y, 1, .313), mezzanine ? '#77301a' : '#bb4516', [{ marks: seams, color: '#994a21' }]);

    const ink: Polygon[] = [];
    const lines = line2 ? [text, line2] : [text];
    const w = .91, h = .221;
    lines.forEach((value, i) => {
        const line = nameLine(value, { style: 'ind', tablet });
        // The normal 16-unit capital has two units clear on either side.
        // Keep at least one unit below a low comma in the printed copy.
        let halfHeight = 10;
        for (const { glyph } of line.letters) {
            for (const shape of glyph.face) for (const [, v] of shape) halfHeight = Math.max(halfHeight, Math.abs(v - 8) + 1);
        }
        const scale = Math.min(w * .89 / line.width, h / (2 * halfHeight * lines.length));
        placeLine(line, w / 2, h * (i + .5) / lines.length, scale, (shape, material) => {
            if (material === 'letter') ink.push(shape.map(([u, v]) => [u / w, v / h]));
        });
    });
    fired(box(.045, y + .046, w, h), mezzanine ? '#d47a21' : '#cb5018', [{ marks: ink, color: '#f4dcbb' }]);

    if (mezzanine) return;
    const squares = captionSquares({ style: 'ind', tablet, directions: design.directions });
    if (squares.length) {
        const marks: Polygon[] = [];
        squares.forEach((square, i) => {
            if (Array.isArray(square)) {
                for (const shape of square) marks.push(shape.map(([u, v]) => [(u + i) / squares.length, v]));
            }
        });
        const span = Math.min(.94, squares.length / 16);
        fired(box(.5 - span / 2, .414, span, .065), '#190d0b', [{ marks, color: '#f5ecd9' }]);
    }
}
