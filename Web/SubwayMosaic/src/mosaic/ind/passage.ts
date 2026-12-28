import { rectangle, type PlaceTile, type Polygon } from '../../rendering/geometry.ts';
import type { Design } from '../design.ts';
import { glassGrid, inlay } from '../ind-cuts.ts';
import { glassArrow } from './glass-arrow.ts';
import { surround } from '../surround.ts';
import { cutSquares } from './grid.ts';
import type { Frame } from './frames.ts';
import { gardenClearance, passageLine } from './passage-letters.ts';

type Passage = Extract<Frame, { form: 'passage' }>;

// The Garden arrow runs either way, with its lettering interrupting
// the shaft. Only the two ends and the shaft reverse.
// https://commons.wikimedia.org/wiki/File:Madison_Square_Garden_Directional_Mosaic_Tile.jpg
function interrupted(
    cols: number, arrow: Passage['arrow'], gap: { left: number; right: number } | undefined, cut: (points: Polygon) => void,
) {
    // Start each half at the nearer end of the measured word. With
    // a single line, the halves meet at the same center joint.
    const center = Math.floor(cols / 2);
    const left = gap ? gap.left - 2 : center;
    const right = gap ? gap.right + 2 : center;
    for (const side of ['left', 'right']) {
        const flip = side === 'right';
        const put = (points: Polygon) => cut(points.map(([x, y]) => [flip ? cols - x : x, 11.5 + y]));
        const head = arrow === side;
        const start = head ? 6 : 9;
        const end = flip ? cols - right : left;
        const count = Math.round(end - start);
        const w = (end - start) / count;
        for (let i = 0; i < count; i++) put(rectangle(start + i * w, -.5, w, 1));
        if (head) {
            put([[3, 0], [4.2, -.56], [4.2, .56]]);
            for (const side of [-1, 1]) {
                put([[4.2, 0], [5.1, 0], [5.1, side], [4.2, .56 * side]]);
                put([[5.1, 0], [6, 0], [6, .5 * side], [6.5, 1.5 * side], [5.1, side]]);
            }
        } else {
            for (let x = 4; x < 8; x++) {
                for (let y = -1.5; y < 1; y++) put(rectangle(x, y, 1, 1));
            }
            put(rectangle(8, -.5, 1, 1));
            for (const side of [-1, 1]) put([[8, .5 * side], [9, .5 * side], [8, 1.5 * side]]);
        }
    }
}

export function passage(design: Design, { shaft, arrow }: Passage, pitch: number, tile: PlaceTile) {
    const first = passageLine(design.text, shaft);
    const second = design.line2 ? passageLine(design.line2, shaft) : undefined;
    const split = shaft === 'split';
    const scale = design.layout === 'subtitle' ? .8 : 1;
    const length = (second?.width ?? 0) * scale;
    const rows = split ? 17 : second ? 18 : 11;
    const cols = split ? Math.ceil(Math.max(first.width + gardenClearance.upper, length + gardenClearance.shaft))
        : Math.max(22, Math.ceil(Math.max(first.width, length)) + 9);
    const height = (split || second ? 4 : 2) * pitch;
    const unit = height / rows;
    const width = Math.round(cols * unit / pitch) * pitch;
    const step = width / cols;
    const border = pitch / 2;
    const rim = split ? border : 0;
    if (rim) surround(width, height, 0, rim, rim, 'rim', tile);
    surround(width, height, rim, border, pitch, 'outer', tile);
    const cut = glassGrid(cols, rows, step, unit, tile);
    // On the Garden's small glass a curve can approach a joint
    // within half its width. Let the joint absorb that sliver.
    const draw = inlay(cols, 1, split ? shape => cutSquares(shape, cut, .022) : cut, Math.round);
    draw(first, split ? 2 : 1);
    const lower = second && draw(second, split ? 11.5 - 2.5 * scale : 11 - 3 * scale, scale);
    if (split) interrupted(cols, arrow, lower, cut);
    else glassArrow({ left: 2, right: cols - 2, y: rows - 2, point: 7 }, arrow, cut);
    return { width, height, inset: rim + border, glass: { pitch: unit, variation: .14 } };
}
