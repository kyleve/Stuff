import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';

interface Span {
    left: number;
    right: number;
    y: number;
    point: number;
    tail?: number;
    cut?: 'bevel' | 'notch' | 'square' | 'split' | 'clipped';
}

// The shaft joins two fans of wedges or a fan and a notched tail.
// Count the ends independently. At 65 St the head takes nine columns
// and the rectangular tail only seven.
export function glassArrow(
    { left, right, y, point, tail = point, cut = 'bevel' }: Span, direction: 'left' | 'right' | 'both', place: (shape: Polygon) => void,
) {
    const start = left + (direction === 'right' ? tail : point);
    const stop = right - (direction === 'left' ? tail : point);
    const split = cut === 'split' || cut === 'clipped';
    for (let i = 0; i < Math.round(stop - start); i++) {
        place(rectangle(start + i, y - .5, 1, split ? .5 : 1));
        if (split) place(rectangle(start + i, y, 1, .5));
    }
    function tip(head: boolean, flip: boolean) {
        const end = head ? point : tail;
        if (!end) return;
        const x = (t: number) => flip ? right - t : left + t;
        function edge(u: number, side: number): Point {
            const taper = cut === 'bevel' ? .23 + .88 * u / end : .43 + .57 * u / end;
            return [x(u), y + side * (head ? taper : 1)];
        }
        // High Street keeps the central joint through the entire point.
        // Other arrows have a solid tip and a bevel at the shoulder.
        const solid = head && !split ? 2 : 0;
        for (let i = 0; i < solid; i++) place([edge(i, -1), edge(i + 1, -1), edge(i + 1, 1), edge(i, 1)]);
        const shoulder = head && split ? end : end - 1;
        for (const side of [-1, 1]) {
            if (!head && cut === 'clipped') {
                // At Cranberry Street each of the last two pieces
                // has its own clipped corners facing the edge.
                place([[x(.47), y], [x(1), y], edge(1, side), edge(.47, side), [x(0), y + .5 * side]]);
            } else if (split && !head) {
                place([[x(1), y], edge(1, side), edge(0, side)]);
            } else if (!head && cut !== 'bevel') {
                // A full V on the Manhattan arrow, a straight end at Jamaica.
                place([[x(cut === 'notch' ? .79 : 0), y], [x(1), y], edge(1, side), edge(0, side)]);
            } else if (!head) {
                place([[x(.26), y], [x(1), y], edge(1, side), edge(.28, side), [x(0), y + .56 * side]]);
            }
            for (let i = head ? solid : 1; i < shoulder; i++) {
                place([[x(i), y], [x(i + 1), y], edge(i + 1, side), edge(i, side)]);
            }
            if (shoulder === end) continue;
            place([[x(end - 1), y], [x(end), y], [x(end), y + .5 * side],
                [x(end - .54), y + (head && cut === 'bevel' ? 1.14 : 1) * side], edge(end - 1, side)]);
        }
    }
    tip(direction !== 'right', false);
    tip(direction !== 'left', true);
}
