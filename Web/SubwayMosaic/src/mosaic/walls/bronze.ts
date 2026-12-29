import type { Point, Polygon } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import type { WallContext, WallTile } from './geometry.ts';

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

const patina = { recess: '#302419', bronze: '#58482f', polished: '#897146', unit: 1 };

export function skeleton(tile: WallTile, roll: () => number, { recess, bronze, polished, unit } = patina) {

    // Bend each ridge along the bone. The raised crown narrows at
    // midshaft and widens again where the bones meet.
    function ridge(path: Point[], width: number, z: number, color = bronze) {
        const left: Point[] = [], right: Point[] = [];
        path.forEach(([x, y], i) => {
            const [a, b] = path[Math.max(0, i - 1)], [c, d] = path[Math.min(i + 1, path.length - 1)];
            const neck = Math.sin(Math.PI * i / (path.length - 1));
            const radius = width * (.57 - .21 * neck + .15 * roll()) / Math.hypot(c - a, d - b);
            const dx = (b - d) * radius, dy = (c - a) * radius;
            left.push([x + dx, y + dy]);
            right.push([x - dx, y - dy]);
        });
        const tip = (index: number, next: number): Point => {
            const [x, y] = path[index], [u, v] = path[next];
            const t = width * .32 / Math.hypot(x - u, y - v);
            return [x + (x - u) * t, y + (y - v) * t];
        };
        const last = path.length - 1;
        tile([tip(0, 1), ...left, tip(last, last - 1), ...right.reverse()], color, z);
    }
    function bone(path: Point[], width: number, z = 1) {
        ridge(path.map(([x, y]) => [x, y + width * .22]), width * 1.13, .42, recess);
        ridge(path, width * .86, z, bronze);
        const worn = path.length > 4 ? path.slice(1, -2) : path;
        ridge(worn.map(([x, y]) => [x, y - width * .26]), width * .22, z + .4, polished);
    }
    // A series of short knuckles breaks up the silhouette of the spine.
    function spine(path: Point[], start: number, end: number) {
        for (let i = 1; i < path.length; i++) {
            const [x, y] = path[i - 1], [u, v] = path[i];
            const w = start + (end - start) * i / (path.length - 1);
            const d = Math.hypot(u - x, v - y);
            function p(along: number, across: number): Point {
                return [x + (u - x) * along + (y - v) * across * w / d, y + (v - y) * along + (u - x) * across * w / d];
            }
            const peak = .46 + .48 * roll();
            tile([p(-.14, -.43), p(.22, -.78), p(.29, -peak), p(.68, -.54), p(.99, -.4), p(1.04, .33),
                p(.73, .58), p(.46, .36), p(.17, .52), p(-.12, .28)], roll() < .14 ? '#55563b' : bronze, .95 + .3 * roll());
            tile([p(.06, -.38), p(.46, -.52), p(.9, -.31), p(.59, -.18), p(.16, -.06)], polished, 1.5);
            if (w > 14 * unit) ridge([p(.08, -.14), p(.44, -.48), p(.63, -peak)], 4 * unit, 1.37);
        }
    }
    return { ridge, bone, spine };
}
