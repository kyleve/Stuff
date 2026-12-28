import { random, rectangle, type Polygon } from '../../rendering/geometry.ts';
import { indSquare as pitch } from '../ind-tablet.ts';
import type { WallContext, WallSubject } from './geometry.ts';

// Traces of square lettering on a patch of discolored tiles immediately
// beside the blue tablet. The small line starts under the Y in CITY.
// https://commons.wikimedia.org/wiki/File:Elmhurst_Avenue_-_City_Hospital_Mosaic-1.jpg
const traces: Record<string, Polygon[]> = {
    C: [[[4, 0], [4, 1], [1, 1], [1, 3], [4, 3], [4, 4], [.6, 4], [0, 3.5], [0, .5], [.6, 0]]],
    I: [rectangle(0, 0, 1, 4)],
    T: [[[0, 0], [4, 0], [4, 1], [2.5, 1], [2.5, 4], [1.5, 4], [1.5, 1], [0, 1]]],
    Y: [[[0, 0], [1.2, 0], [2, 1.4], [2.8, 0], [4, 0], [2.5, 2.4], [2.5, 4], [1.5, 4], [1.5, 2.4]]],
    H: [rectangle(0, 0, 1, 4), rectangle(1, 1.5, 2, 1), rectangle(3, 0, 1, 4)],
    O: [[[.5, 0], [3.5, 0], [4, .5], [4, 3.5], [3.5, 4], [.5, 4], [0, 3.5], [0, .5],
        [.5, 0], [1, 1], [1, 3], [3, 3], [3, 1], [1, 1]]],
    S: [[[4, 0], [4, 1], [1, 1], [1, 1.5], [3.5, 1.5], [4, 2], [4, 3.5], [3.5, 4], [0, 4],
        [0, 3], [3, 3], [3, 2.5], [.5, 2.5], [0, 2], [0, .5], [.5, 0]]],
    P: [[[0, 0], [3.4, 0], [4, .6], [4, 2.1], [3.4, 2.7], [1, 2.7], [1, 4], [0, 4],
        [0, 0], [1, 1], [1, 1.7], [3, 1.7], [3, 1], [1, 1]]],
    A: [[[0, 4], [1.4, 0], [2.6, 0], [4, 4], [2.8, 4], [2, 1.1], [1.2, 4]], rectangle(1, 2.45, 2, .85)],
    L: [rectangle(0, 0, 1, 4), rectangle(1, 3, 3, 1)],
    E: [rectangle(0, 0, 1, 4), rectangle(1, 0, 3, 1), rectangle(1, 1.5, 2.5, .9), rectangle(1, 3, 3, 1)],
    M: [[[0, 0], [1, 0], [2, 2], [3, 0], [4, 0], [4, 4], [3, 4], [3, 2], [2, 3.7], [1, 2], [1, 4], [0, 4]]],
    U: [[[0, 0], [1, 0], [1, 3], [3, 3], [3, 0], [4, 0], [4, 3.4], [3.4, 4], [.6, 4], [0, 3.4]]],
    R: [[[0, 0], [3.4, 0], [4, .6], [4, 2.1], [3, 2.5], [4, 4], [2.7, 4], [1.9, 2.5], [1, 2.5], [1, 4],
        [0, 4], [0, 0], [1, 1], [1, 1.6], [3, 1.6], [3, 1], [1, 1]]],
};

// Keep the stencil on whole tile columns even when a new caption
// overhangs the right edge of a short name.
export function hospitalEdge({ sign, bounds }: WallSubject) {
    const end = sign.x + sign.width;
    return end + Math.max(0, Math.round((bounds.x + bounds.width - end) / pitch)) * pitch;
}

export function hospital(context: WallContext) {
    const { tile, sign, stencil } = context;
    const x = hospitalEdge(context), y = sign.y;
    const roll = random(172);
    for (let row = 0; row < 3; row++) {
        for (let i = 0; i < (row === 2 ? 14 : 15); i++) {
            tile(rectangle(x + i * pitch, y + row * pitch, pitch, pitch), roll() < .24 ? '#ddd1bb' : '#ded5c6');
        }
    }
    function line(text: string, at: number, top: number, height: number, pigments: string[]) {
        for (const ch of text) {
            if (ch !== ' ') {
                const color = pigments[Math.floor(roll() * pigments.length)];
                for (const shape of traces[ch]) {
                    stencil(shape.map(([u, v]) => [x + (at + u * height / 4) * pitch, y + (top + v * height / 4) * pitch]), color);
                }
            }
            at += (ch === 'I' ? .61 : 1.25) * height;
        }
    }
    // Fragments of a fine red arrow survive on the joint through AT.
    for (let i = 0; i < 15; i++) {
        if (roll() < .28) continue;
        stencil(rectangle(x + (i + .06) * pitch, y + 1.96 * pitch, (.33 + roll() * .6) * pitch, .045 * pitch), '#a67b67');
    }
    line('CITY HOSPITAL', .18, .34, .99, ['#634833', '#453c32', '#73624a', '#6c5c47']);
    line('AT ELMHURST', 2.65, 1.61, .73, ['#4f4a40', '#393632', '#2d2b27']);
}
