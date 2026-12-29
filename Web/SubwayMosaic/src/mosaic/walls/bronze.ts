import type { Polygon } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import type { WallContext } from './geometry.ts';

// The matrix and the skeleton share the same irregular surface. Move
// coincident cuts together, sampling long edges as well as the corners.
export function eroded(shape: Polygon, scale = 1) {
    const result: Polygon = [];
    const shift = (x: number, y: number) =>
        4.8 * noise(.044 * x, .044 * y) + 2.7 * noise(.121 * x, .121 * y) + 1.26 * noise(.31 * x, .31 * y);
    shape.forEach(([x, y], i) => {
        const [u, v] = shape[(i + 1) % shape.length];
        const steps = Math.ceil(Math.hypot(u - x, v - y) / (2.1 * scale));
        for (let j = 0; j < steps; j++) {
            const a = x + (u - x) * j / steps, b = y + (v - y) * j / steps;
            result.push([a + scale * shift(a / scale, b / scale), b + scale * shift(b / scale + 124, a / scale - 47)]);
        }
    });
    return result;
}

// Dust collects along the projecting rim. Successively shallower
// imprints let the wall grout show through the dark edge below it.
export function castRim({ stencil }: WallContext, outline: Polygon) {
    for (const [offset, color] of [[1.84, '#d4d2d3'], [1.19, '#c3c0bf'], [.61, '#aca59c']] as const) {
        stencil(outline.map(([x, y]) => [x + .34 * offset, y + offset]), color);
    }
}
