import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';

interface Span {
    left: number;
    right: number;
    y: number;
    point: number;
    tail?: number;
}

// A single row joins two fans of wedges or a fan and a notched tail.
// Count the ends independently. At 65 St the head takes nine columns
// and the rectangular tail only seven.
export function glassArrow(
    { left, right, y, point, tail = point }: Span, direction: 'left' | 'right' | 'both', place: (shape: Polygon) => void,
) {
    const start = left + (direction === 'right' ? tail : point);
    const stop = right - (direction === 'left' ? tail : point);
    for (let i = 0; i < Math.round(stop - start); i++) place(rectangle(start + i, y - .5, 1, 1));
    function tip(head: boolean, flip: boolean) {
        const end = head ? point : tail;
        if (!end) return;
        const x = (t: number) => flip ? right - t : left + t;
        function edge(u: number, side: number): Point {
            return [x(u), y + side * (head ? .23 + .88 * u / end : 1)];
        }
        // The narrow point uses full pieces before it splits into two rows.
        if (head) {
            for (let i = 0; i < 2; i++) place([edge(i, -1), edge(i + 1, -1), edge(i + 1, 1), edge(i, 1)]);
        }
        for (const side of [-1, 1]) {
            if (!head) {
                place([[x(.26), y], [x(1), y], edge(1, side), edge(.28, side), [x(0), y + .56 * side]]);
            }
            for (let i = head ? 2 : 1; i < end - 1; i++) {
                place([[x(i), y], [x(i + 1), y], edge(i + 1, side), edge(i, side)]);
            }
            place([[x(end - 1), y], [x(end), y], [x(end), y + .5 * side],
                [x(end - .54), y + (head ? 1.14 : 1) * side], edge(end - 1, side)]);
        }
    }
    tip(direction !== 'right', false);
    tip(direction !== 'left', true);
}
