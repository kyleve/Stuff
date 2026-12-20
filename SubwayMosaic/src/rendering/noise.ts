import { random } from './geometry.ts';

const dice = random(1977);
const table = Float32Array.from({ length: 65536 }, () => dice() - 0.5);
const mix = (a: number, b: number, t: number) => a + (b - a) * t;

// Bilinear value noise. World coordinates keep tile imperfections in place on zoom.
export function noise(x: number, y: number): number {
    const i = Math.floor(x),
        j = Math.floor(y),
        u = x - i,
        v = y - j;
    const a = (i & 255) + ((j & 255) << 8),
        b = ((i + 1) & 255) + ((j & 255) << 8);
    return mix(mix(table[a], table[b], u), mix(table[(a + 256) & 65535], table[(b + 256) & 65535], u), v);
}
