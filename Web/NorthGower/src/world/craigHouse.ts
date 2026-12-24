import { Color, type Texture } from 'three';
import { yard, type Building } from './buildings.ts';
import { buildingFrame } from './geometry.ts';
import type { Textures } from './textures.ts';
import type { Batch } from './tiles.ts';

const red = new Color(1.72, 1.19, 0.88), cream = new Color(0xffefd2);
const buff = new Color(0xe3c18c), stone = new Color(0x827a70);
const slate = new Color(0x898b91), wood = new Color(0x362e2c);

// The old shop faces Fourth Line. Its projecting bay, recessed porch
// and return wing share a single foundation inside the surveyed outline.
export function craigHouse(h: Building, base: number, batch: Batch, materials: Textures & { window: Texture }) {
    const solid = batch.surface(), brick = batch.surface(materials.brick);
    const roof = batch.surface(materials.shingles), glass = batch.surface(materials.window);
    const { v, box } = buildingFrame(h, base, solid);
    const eave = 5.38;

    function wing(x: number, z: number, w: number, d: number, peak: number, turn: number) {
        const { v, box } = buildingFrame({ ...yard(h, x, z), yaw: h.yaw + turn }, base, solid);
        const half = w / 2, end = d / 2, tip = end + 0.28;
        box(0, -0.86, 0, w + 0.07, 1.24, d + 0.07, stone);
        for (const s of [-1, 1]) {
            const side = half * s, front = end * s;
            brick.quad(v(-side, 0.36, front), v(side, 0.36, front), v(side, eave, front), v(-side, eave, front),
                red, w / 1.33, 4.1, 0.74);
            brick.quad(v(side, 0.36, front), v(side, 0.36, -front), v(side, eave, -front), v(side, eave, front),
                red, d / 1.33, 4.1, 0.74);
            brick.quad(v(-side, eave, front), v(side, eave, front), v(0, peak, front), v(0, peak, front),
                red, w / 1.33, (peak - eave) / 1.22);
            const lip = side + s * 0.26;
            // The projecting gable meets a wider cross-gable. End its
            // eaves at the valley, before they cross the side windows.
            const start = turn === 0 && s < 0 ? 1.09 : -tip;
            roof.quad(v(lip, eave, start), v(lip, eave, tip), v(0, peak, tip), v(0, peak, -tip),
                slate, d / 1.9, Math.hypot(half, peak - eave) / 2.1);
            box(lip, eave - 0.12, (start + tip) / 2, 0.14, 0.16, tip - start, cream);
            for (const face of turn === 0 ? [tip] : [-tip, tip]) {
                const a = v(lip, eave, face), b = v(0, peak, face);
                solid.beam(a, b, 0.094, 0.094, cream, 4);
                const point = (t: number, drop: number) => v(lip * (1 - t), eave + (peak - eave) * t - drop, face);
                for (let i = 0; i < 12; i++) {
                    const low = point((i + 0.5) / 12, 0.27);
                    solid.beam(point(i / 12, 0.04), low, 0.036, 0.036, cream, 4);
                    solid.beam(low, point((i + 1) / 12, 0.04), 0.036, 0.036, cream, 4);
                }
            }
            if (turn === 0 && s < 0) continue;
            solid.beam(v(0, peak - 0.4, tip * s), v(0, peak + 0.62, tip * s), 0.069, 0.021, cream);
        }
    }
    wing(0.36, -1.52, 10.9, 12.11, 8.55, Math.PI / 2);
    wing(-2.26, 3.04, 6.85, 8.88, h.height, 0);

    function sash(x: number, y: number, z: number, turn = 0) {
        const { v, box } = buildingFrame({ ...yard(h, x, z), yaw: h.yaw + turn }, base, solid);
        box(0, y - 0.09, 0, 0.87, 1.84, 0.16, cream);
        box(0, y - 0.14, 0.066, 1.04, 0.12, 0.22, stone);
        glass.quad(v(-0.36, y, 0.093), v(0.36, y, 0.093), v(0.36, y + 1.67, 0.093), v(-0.36, y + 1.67, 0.093), cream);
        for (const s of [-1, 1]) {
            solid.beam(v(0, y + 1.96, 0.056), v(s * 0.56, y + 1.82, 0.056), 0.115, 0.107, buff, 4);
        }
    }
    for (const s of [-1, 1]) {
        sash(-2.26 + 1.31 * s, 4.02, 7.5);
        for (const z of [-4.61, -0.89, 2.23]) {
            for (const y of [1, 3.63]) sash(s < 0 ? -5.71 : 6.42, y, z, s * Math.PI / 2);
        }
        for (let i = 0; i < 18; i++) {
            const w = i % 2 ? 0.41 : 0.21;
            box(-2.26 + s * (3.42 - w / 2), i * 0.27 + 0.42, 7.49, w, 0.25, 0.07, buff);
        }
    }

    box(-2.26, 0.74, 7.53, 5.19, 2.71, 0.22, wood);
    box(-2.26, 3.42, 7.61, 5.65, 0.18, 0.55, wood);
    for (const x of [-3.87, -2.26, -0.65]) {
        glass.quad(v(x - 0.74, 0.92, 7.66), v(x + 0.74, 0.92, 7.66),
            v(x + 0.74, 3.21, 7.66), v(x - 0.74, 3.21, 7.66), new Color(1.43, 1.28, 1.04));
        box(x, 1.35, 7.68, 1.48, 0.095, 0.08, wood);
        box(x, 2.98, 7.68, 1.48, 0.112, 0.08, wood);
    }

    box(3.78, -0.3, 5.14, 5.38, 0.54, 2.4, stone);
    box(2.46, 0.21, 3.98, 1.23, 2.38, 0.19, wood);
    const blue = new Color(0x304451);
    for (const x of [2.24, 2.68]) {
        for (const y of [0.38, 1.04]) box(x, y, 4.09, 0.39, 0.57, 0.036, blue);
        box(x, 1.73, 4.09, 0.39, 0.7, 0.036, new Color(0x596d74));
    }
    box(2.55, -0.37, 6.57, 1.48, 0.48, 0.46, stone);
    sash(4.73, 0.78, 3.99);
    for (const x of [1.44, 3.84, 6.18]) {
        solid.beam(v(x, 0.21, 6.01), v(x, 2.89, 6.01), 0.128, 0.085, cream, 8);
        for (const y of [0.23, 2.66]) box(x, y, 6.01, 0.3, 0.18, 0.3, cream);
    }
    roof.quad(v(1, 2.87, 6.28), v(6.66, 2.87, 6.28), v(6.66, 3.79, 3.83), v(1, 3.79, 3.83), slate, 3, 1);
    box(3.83, 2.74, 6.28, 5.66, 0.16, 0.16, cream);
    for (const s of [-1, 1]) {
        const x = 3.42 + 1.09 * s;
        brick.quad(v(x, 5.17, 4.31), v(3.42, 5.17, 4.31), v(3.42, 6.73, 4.31), v(x, 5.58, 4.31), red);
        brick.quad(v(x, 5.17, 4.31), v(x, 5.17, 3.94), v(x, 5.58, 3.94), v(x, 5.58, 4.31), red);
        roof.quad(v(x, 5.58, 4.48), v(x, 5.58, 1.26), v(3.42, 6.73, 1.26), v(3.42, 6.73, 4.48), slate);
        solid.beam(v(x, 5.58, 4.48), v(3.42, 6.73, 4.48), 0.083, 0.083, cream, 4);
    }
    sash(3.42, 4.43, 4.33);
}
