import { rectangle, type Material, type PlaceTile } from '../rendering/geometry.ts';

export function surround(
    width: number,
    height: number,
    inset: number,
    thickness: number,
    pitch: number,
    material: Material,
    tile: PlaceTile,
) {
    const edge = inset + thickness;
    const total = width + 2 * edge;
    const across = Math.round(total / pitch);
    const side = height + 2 * inset;
    const down = Math.round(side / pitch);
    for (const y of [-edge, height + inset]) {
        for (let i = 0; i < across; i++) {
            tile(rectangle(-edge + (i * total) / across, y, total / across, thickness), material);
        }
    }
    for (const x of [-edge, width + inset]) {
        for (let i = 0; i < down; i++) {
            tile(rectangle(x, -inset + (i * side) / down, thickness, side / down), material);
        }
    }
}
