import { Color } from 'three';
import { buildingFrame, type Faces } from './geometry.ts';
import { trim } from './exterior.ts';
import type { Point } from './roads.ts';

export function canadianFlag(solid: Faces, post: Point & { yaw: number }, ground: number, height: number) {
    const pole = buildingFrame(post, ground, solid);
    const silver = new Color(0xbfc0b5), concrete = new Color(0xc0b39f);
    solid.beam(pole.v(0, -0.16, 0), pole.v(0, height, 0), 0.076, 0.04, silver, 10);
    solid.beam(pole.v(0, -0.16, 0), pole.v(0, 0.22, 0), 0.29, 0.26, concrete);
    const crimson = new Color(0xd6272c);
    const cloth = (t: number, y: number) => pole.v(t * 1.86, height - 0.08 + y - 0.34 * t, 0.15 * Math.sin(t * 8));
    for (let i = 0; i < 12; i++) {
        const a = i / 12, c = (i + 1) / 12;
        solid.quad(cloth(a, -0.93), cloth(c, -0.93), cloth(c, 0), cloth(a, 0), i < 3 || i >= 9 ? crimson : trim);
    }
    const leaf = [[0, 0.37], [0.08, 0.21], [0.09, 0.13], [0.24, 0.19], [0.2, 0.04],
        [0.28, 0.04], [0.13, -0.09], [0.16, -0.17], [0.02, -0.14], [0.02, -0.29], [0, -0.29]];
    for (const side of [-1, 1]) {
        const p = (x: number, y: number) => pole.v(0.93 + x, height - 0.75 + y - x * 0.18, -0.11 - x * 0.39 + 0.036 * side);
        for (let i = 1; i < leaf.length; i++) {
            for (const sign of [-1, 1]) {
                const [x, y] = leaf[i - 1], [u, w] = leaf[i], origin = p(0, 0);
                solid.quad(origin, p(sign * x, y), p(sign * u, w), origin, crimson);
            }
        }
    }
}
