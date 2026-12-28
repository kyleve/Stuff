import type { Point, Polygon } from '../rendering/geometry.ts';

// Bend the courses with the subject. A row can narrow all the way to a
// single point at a petal tip or the root of a wing. Cut triangles there.
export function patch<Color extends string>(
    place: (shape: Polygon, color: Color) => void,
    columns: number,
    rows: number,
    surface: (u: number, v: number) => Point,
    color: Color | ((column: number, row: number) => Color),
) {
    const row = (j: number) => Array.from({ length: columns + 1 }, (_, i) => surface(i / columns, j / rows));
    let top = row(0);
    for (let j = 0; j < rows; j++) {
        const bottom = row(j + 1);
        for (let i = 0; i < columns; i++) {
            const corners = [top[i], top[i + 1], bottom[i + 1], bottom[i]];
            place(corners.filter(([x, y], k) => {
                const [u, v] = corners[(k + 1) % 4];
                return Math.abs(u - x) + Math.abs(v - y) > 1e-6;
            }), typeof color === 'string' ? color : color(i, j));
        }
        top = bottom;
    }
}
