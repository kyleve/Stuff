import { random, type Point, type Polygon } from '../../rendering/geometry.ts';
import { noise } from '../../rendering/noise.ts';
import { patch } from '../patch.ts';
import { indSquare as p, type WallContext } from './geometry.ts';

// Two original studies of the cut and setting of Jones and Ginzel's
// Oculus. In the passage the eyes fill openings three squares by two.
// Stone follows the lids and switches to radial cuts around each iris.
// https://www.mta.info/agency/arts-design/collection/oculus
// https://commons.wikimedia.org/wiki/File:Oculus_Chambers_Street_001.jpg
// https://commons.wikimedia.org/wiki/File:Oculus_Chambers_Street_01.jpg
export function oculus({ tile, crop }: WallContext, x: number, y: number, side: 'left' | 'right') {
    if (x > crop.x + crop.width || x + 3 * p < crop.x || y > crop.y + crop.height || y + 2 * p < crop.y) return;
    const unit = p / 11;
    const round = side === 'left';
    const roll = random(round ? 817 : 813);
    const mix = (colors: string[]) => colors[Math.floor(roll() * colors.length)];
    const surface = { surface: 'smalti', grout: [77, 58, 48] } as const;
    // Adjacent pieces share the same irregular edge. Keep the outer
    // edge straight where the stone meets the surrounding porcelain.
    const stone = (shape: Polygon, color: string) => tile(shape.map(([a, b]) => {
        const u = a > 0 && a < 33 ? .31 * noise(a * 1.37, b * 2) : 0;
        const v = b > 0 && b < 22 ? .36 * noise(a * 2, b * .94) : 0;
        return [x + (a + u) * unit, y + (b + v) * unit];
    }), color, .063, surface);

    const deep = ['#201823', '#381c18', '#2e1613', '#3c2728'];
    const pearl = ['#e3d0a7', '#ffedca', '#dfc2a4', '#bba486'];
    const rim = ['#483b30', '#3f2f25', '#3a2427', '#433634'];
    const iris = round ? ['#7a5744', '#58453a', '#633f34', '#391e1b'] : ['#524f42', '#656054', '#614738', '#574031'];
    const pupil = ['#1a1514', '#120f1b', '#2d2326', '#211c23'];
    const flesh = round ? ['#855361', '#a36b6d', '#70354f', '#804f57', '#b98d7d']
        : ['#8d534a', '#927063', '#c79383', '#927a6d', '#754e54'];
    const light = ['#ab7b62', '#e5b584', '#d4a27e', '#c29472'];
    const center = round ? 16.84 : 17.73;
    const radius = round ? 6.11 : 5.56;
    const white = (u: number, v: number): Point => [u * 33 + 1.49 * Math.cos(v * Math.PI * 2) * Math.sin(2 * Math.PI * u), 3 + 16 * v];
    patch(stone, 32, 15, white, i => mix(i < 6 || i > 27 ? light : pearl));

    // Share the two cuts on either side of each pupil. The tiny
    // light glints are individual pale pieces set into the rings.
    for (let ring = 0; ring < 6; ring++) {
        const count = 5 + 6 * ring;
        const step = Math.PI * 2 / count;
        const colors = ring < 3 ? pupil : ring === 5 ? rim : iris;
        patch(stone, count, 1, (u, v) => {
            const a = u * Math.PI * 2 + ring * .37 * step;
            const r = radius * (ring + v) / 6;
            return [center + r * Math.cos(a), 10.04 + r * Math.sin(a)];
        }, i => ring === 2 && i === (round ? 9 : 14) || ring === 3 && i === (round ? 13 : 17)
            ? mix(pearl) : mix(colors));
    }

    for (const top of [true, false]) {
        const courses = top ? 6 : 7;
        const edge = top ? 0 : 22;
        const lid = (u: number) => {
            const arch = Math.max(0, Math.sin(Math.PI * u));
            const axis = 12.37 + (round ? 1.99 : -1.79) * (u - .5);
            return axis + (top ? -1 : 1) * (round ? top ? 7.38 : 3.96 : top ? 4.58 : 2.03) * arch ** (top ? 1.24 : 1.08);
        };
        for (let i = 0; i < courses; i++) {
            const cuts = (u: number, v: number): Point => {
                const f = (i + v) / courses;
                const a = u + .038 * Math.sin(2 * Math.PI * u) * Math.sin(Math.PI * f);
                return [33 * a, edge * f + (1 - f) * lid(a)];
            };
            const colors = i === 0 ? top ? deep : rim : i === 1 || top && i === 3 ? light : flesh;
            const count = 29 + (i * 3) % 7;
            patch(stone, count, 1, cuts, col => {
                if (col < 2 || col > count - 3) return mix(flesh);
                if (i > 0 && roll() < .29) return mix(flesh);
                return mix(colors);
            });
        }
    }
}
