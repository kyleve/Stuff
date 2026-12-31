import { random } from '../rendering/geometry.ts';

// Keep corrosion tied to physical positions on the plate as the resolution
// changes. Use a finer field over the same patches for broken enamel edges.
const seed = random(1946);
const grain = Float32Array.from({ length: 256 * 256 }, seed);
export function noise(x: number, y: number) {
    const col = Math.floor(x), row = Math.floor(y);
    const a = col & 255, b = (col + 1) & 255;
    const top = (row & 255) * 256, bottom = ((row + 1) & 255) * 256;
    const u = x - col, v = y - row;
    return (grain[top + a] * (1 - u) + grain[top + b] * u) * (1 - v) +
        (grain[bottom + a] * (1 - u) + grain[bottom + b] * u) * v;
}
