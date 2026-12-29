import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import type { CaptionLine } from '../caption.ts';
import { cutColumns } from '../ind/grid.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

export function inscription(
    { fired }: WallContext, left: number, y: number, squares: CaptionLine['squares'], field: string, ink: string,
) {
    squares.forEach((marks, col) => {
        if (marks) fired(rectangle(left + col * pitch, y, pitch, pitch), field, [{ marks, color: ink }]);
    });
}

export function plate(context: WallContext, left: number, y: number, squares?: CaptionLine['squares']) {
    const { caption } = context;
    if (caption) inscription(context, left, y, squares ?? caption.squares, caption.field, caption.ink);
}

// A metal sheet cuts the first and last stripes at the edge.
// Return its unit-square artwork so the same ink fits a recessed
// panel as well as a long, flat board.
export function warningStripes(width: number, repeat: number, phase: number) {
    const marks: Polygon[] = [];
    const step = repeat * pitch / width;
    for (let a = phase * step; a < 1 + step; a += step) {
        const b = a - .96 * step;
        cutColumns([[a, 0], [a + .495 * step, 0], [b + .495 * step, 1], [b, 1]], 0, 1, p => marks.push(p));
    }
    return marks;
}
