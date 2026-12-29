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

// Horizontal samples revisit the same 256 columns of the noise table.
// Interpolate those columns vertically once per row. The two horizontal
// weights for each output pixel stay fixed for the whole image.
export function noiseRow(width: number, coordinate: (column: number) => number) {
    const cells = new Uint8Array(width);
    const weights = new Float64Array(width);
    for (let column = 0; column < width; column++) {
        const x = coordinate(column);
        const cell = Math.floor(x);
        cells[column] = cell & 255;
        weights[column] = x - cell;
    }
    const knots = new Float64Array(257);
    const values = new Float64Array(width);
    function sample(y: number) {
        const row = Math.floor(y);
        const v = y - row;
        const top = (row & 255) << 8;
        const bottom = (top + 256) & 65535;
        for (let i = 0; i < 256; i++) knots[i] = mix(table[top + i], table[bottom + i], v);
        knots[256] = knots[0];
        for (let i = 0; i < width; i++) {
            const k = cells[i];
            values[i] = mix(knots[k], knots[k + 1], weights[i]);
        }
    }
    return { sample, values };
}
