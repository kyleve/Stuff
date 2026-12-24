import { Color, type Texture } from 'three';
import type { facades } from './facades.ts';
import { buildingFrame } from './geometry.ts';
import { grocery } from './parking.ts';
import { canvas, canvasMap, type Textures } from './textures.ts';
import type { Batch } from './tiles.ts';

export function shopSign() {
    const ctx = canvas(1536, 164);
    ctx.fillStyle = '#f6f1d9';
    ctx.fillRect(0, 0, 1536, 164);
    ctx.strokeStyle = ctx.fillStyle = '#a32921';
    ctx.lineWidth = 6;
    ctx.strokeRect(10, 10, 1516, 144);
    ctx.font = '900 120px Arial, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText('MULLIGAN’S  GROCERY', 768, 126, 1440);
    return canvasMap(ctx);
}

// The surface survey steps down from the taller gable at the north end
// to a flat shop roof. The fittings, lettering and colours are illustrative.
export function storefront(base: number, batch: Batch, materials: Textures & ReturnType<typeof facades>, sign: Texture) {
    const solid = batch.surface();
    const { v, box } = buildingFrame(grocery, base, solid);
    const red = new Color(0xa6352c), cream = new Color(0xf5eddc), slate = new Color(0x464446);
    const trim = new Color(0xccc6b8), steel = new Color(0x7b7971), shadow = new Color(0x25282a);
    const front = grocery.depth / 2, end = grocery.width / 2;
    const join = -7.1;
    const wall = batch.surface(materials.siding), roof = batch.surface(materials.shingles);
    const brick = batch.surface(materials.brick), glass = batch.surface(materials.window);
    const ridge = (join - end) / 2;
    box(0, -0.7, 0, grocery.width, 4.38, grocery.depth, trim);
    box(0, -0.35, front + 0.33, grocery.width, 0.42, 0.79, trim);

    for (const s of [-1, 1]) {
        const z = s * (front + 0.015);
        wall.quad(v(-end, 0.14, z), v(join, 0.14, z), v(join, 4.7, z), v(-end, 4.7, z), cream, 1, 4);
        wall.quad(v(-end, 4.7, z), v(join, 4.7, z), v(ridge, grocery.height, z),
            v(ridge, grocery.height, z), cream, 1, 2);
        const x = s < 0 ? -end - 0.29 : join + 0.29;
        roof.quad(v(x, 4.7, front + 0.28), v(x, 4.7, -front - 0.28),
            v(ridge, grocery.height, -front - 0.28), v(ridge, grocery.height, front + 0.28),
            slate.clone().multiplyScalar(1.6), 6, 2.4);
        box(x, 4.5, 0, 0.18, 0.21, grocery.depth + 0.62, cream);
        for (const side of [-1, 1]) {
            const lip = (front + 0.27) * side;
            solid.quad(v(x, 4.52, lip), v(ridge, grocery.height - 0.18, lip),
                v(ridge, grocery.height, lip), v(x, 4.7, lip), cream);
        }
        brick.quad(v(join, 0.1, z), v(end, 0.1, z), v(end, 3.7, z), v(join, 3.7, z),
            cream, 18, 2.7, 0.66);
        const side = (end + 0.018) * s;
        wall.quad(v(side, 0.05, -front), v(side, 0.05, front), v(side, 3.76, front),
            v(side, 3.76, -front), cream, 1, 3);
        for (const x0 of [ridge - 2.9, ridge + 2.9]) {
            for (const y of [0.96, 3.16]) {
                box(x0, y - 0.08, z, 1.44, 1.43, 0.18, cream);
                const face = z + 0.1 * s;
                glass.quad(v(x0 - 0.61, y, face), v(x0 + 0.61, y, face),
                    v(x0 + 0.61, y + 1.25, face), v(x0 - 0.61, y + 1.25, face), cream);
            }
        }
    }
    box(-end, 3.67, 0, 0.1, 1, grocery.depth, cream);
    box((join + end) / 2, 3.66, 0, end - join + 0.34, 0.24, grocery.depth + 0.28, slate);
    for (const x of [-2, 10]) {
        box(x, 3.86, -1, 2.1, 0.74, 1.93, steel);
        box(x, 4.58, -1, 2.23, 0.085, 2.04, trim);
    }

    // Set the panes behind the awning. Thin transoms catch the light
    // without adding another transparent surface for every window.
    const z = front + 0.13;
    box(5, 0.1, z, 19.91, 2.59, 0.14, shadow);
    for (let i = -6; i <= 6; i++) {
        const x = 5 + i * 1.52;
        const entrance = i === 0 || i === 1;
        const low = entrance ? 0.16 : 0.49;
        const face = z + 0.08;
        if (!entrance) box(x, 0.1, face, 1.52, 0.38, 0.13, red);
        glass.quad(v(x - 0.72, low, face), v(x + 0.72, low, face), v(x + 0.72, 2.59, face), v(x - 0.72, 2.59, face), trim);
        box(x - 0.76, 0.1, face, 0.085, 2.59, 0.095, cream);
        box(x, 2.19, face, 1.52, 0.082, 0.1, cream);
        if (entrance) {
            box(x, 0.08, face, 1.48, 0.16, 0.12, steel);
            box(x, 1.05, face + 0.052, 1.39, 0.065, 0.09, cream);
        }
    }
    box(5.6, 2.6, z + 0.38, 22.6, 0.23, 1.32, red);
    box(5.6, 2.61, z + 1.04, 22.59, 0.067, 0.025, cream);
    solid.quad(v(-5.7, 2.83, z + 1.04), v(16.9, 2.83, z + 1.04), v(16.9, 3.2, z), v(-5.7, 3.2, z), red);
    box(5.6, 3.04, z, 22.61, 0.68, 0.21, red);
    box(5.6, 3.08, z + 0.15, 12.33, 1.43, 0.29, shadow);
    batch.surface(sign).quad(v(-0.49, 3.14, z + 0.31), v(11.69, 3.14, z + 0.31),
        v(11.69, 4.45, z + 0.31), v(-0.49, 4.45, z + 0.31), new Color(1.32, 1.32, 1.32));
    for (const x of [0.45, 5.6, 10.75]) {
        solid.beam(v(x, 4.36, z + 0.34), v(x, 4.62, z + 0.78), 0.024, 0.024, shadow);
        solid.beam(v(x, 4.62, z + 0.78), v(x, 4.53, z + 0.78), 0.05, 0.19, shadow);
    }
    box(end, 0.07, -1.8, 0.17, 2.44, 1.38, slate);
    box(end + 0.09, 0.09, -1.8, 0.1, 2.34, 1.23, steel);
    box(end + 0.17, 1.15, -2.28, 0.11, 0.07, 0.22, trim);
    for (const x of [join, end - 0.26]) {
        solid.beam(v(x, 0.1, z), v(x, 3.85, z), 0.08, 0.08, steel);
    }
}
