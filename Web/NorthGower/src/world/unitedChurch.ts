import { Color, type Texture } from 'three';
import { charcoal, trim, type Exterior } from './exterior.ts';
import { unitedPlan } from './floorPlans.ts';
import { lancets } from './lancets.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const paint = new Color(0xf1f2ef), shade = new Color(0xb6b6af);
const zinc = new Color(0x94999e), iron = new Color(0x2e3134);
const stained = new Color(0x263544), stone = new Color(0x6b6056);

export function churchBoard() {
    const ctx = canvas(600, 342);
    ctx.fillStyle = '#efece0';
    ctx.fillRect(0, 0, 600, 342);
    ctx.textAlign = 'center';
    ctx.fillStyle = '#192423';
    ctx.font = 'bold 63px Georgia, serif';
    ctx.fillText('NORTH GOWER', 300, 85);
    ctx.fillText('UNITED CHURCH', 300, 160, 540);
    ctx.fillRect(24, 188, 552, 8);
    ctx.font = '38px Arial, sans-serif';
    ctx.fillText('CHURCH STREET', 300, 274);
    return canvasMap(ctx);
}

// The front tower projects beyond the footprint of the nave. Use the
// same offset as the collision walls and the silhouette in the distance.
export function unitedChurch(building: Exterior, batch: Batch, board: Texture) {
    const { v, box, walls, pitched } = building;
    const lancet = lancets(building);
    const nave = { ...unitedPlan.nave, eave: unitedPlan.nave.roofline.eave, base: { foundation: 1.28 }, tint: paint };
    walls(nave);
    pitched({ ...nave, peak: nave.height, roof: zinc, overhang: 0.42 });
    walls({ ...unitedPlan.tower, eave: 15.01, base: { foundation: 1.28 }, tint: paint });

    for (const s of [-1, 1]) {
        const side = nave.x + s * nave.width / 2;
        box(side, -1.3, nave.z, 0.11, 2.59, nave.depth, stone);
        for (let row = 0; row < 6; row++) {
            const y = 1.18 - row * 0.285;
            box(side, y, nave.z, 0.14, 0.022, nave.depth, shade);
            for (let j = 0; j < 25; j++) {
                box(side, y, -9.39 + j * 0.715 + (row % 2) * 0.31, 0.14, 0.277, 0.019, shade);
            }
        }
        box(side, 1.24, nave.z, 0.28, 0.14, nave.depth, charcoal);
        box(side, 7.46, nave.z, 0.34, 0.32, nave.depth, trim);
        for (const z of [-6.97, -2.51, 1.95, 6.41]) lancet(side, 2.33, z, s * Math.PI / 2, 1.18, 4.08);
        lancet(nave.x + 4.43 * s, 2.33, 9.04, 0, 1.16, 4.08);
        box(nave.x + 4.5 * s, 7.46, 9.04, 4.18, 0.31, 0.3, trim);
    }
    belfry(building, lancet);
    for (const x of [-5.66, -3.64]) box(x, -0.4, 12.92, 0.124, 2.39, 0.13, iron);
    box(-4.65, 0.94, 12.92, 2.28, 1.37, 0.14, iron);
    batch.surface(board).quad(v(-5.7, 1.01, 13), v(-3.6, 1.01, 13), v(-3.6, 2.24, 13), v(-5.7, 2.24, 13), trim);
}

function belfry({ frame, solid }: Exterior, lancet: ReturnType<typeof lancets>) {
    const tower = unitedPlan.tower;
    const shoulder = tower.roofline.eave;
    const { v, box } = frame(tower.x, tower.z);
    box(0, 14.61, 0, 5.24, 0.4, 4.81, shade);
    lancet(tower.x, 8.18, 11.56, 0, 1.12, 3.05);
    for (const angle of [0, Math.PI / 2, -Math.PI / 2, Math.PI]) {
        const { v } = frame(tower.x, tower.z, angle);
        const face = Math.abs(Math.sin(angle)) > 0.5 ? tower.width / 2 : tower.depth / 2;
        for (let i = 0; i < 16; i++) {
            const p = (k: number) => v(0.44 * Math.sin(k * Math.PI / 8), 13.49 + 0.44 * Math.cos(k * Math.PI / 8), face + 0.04);
            const centre = v(0, 13.49, face + 0.04);
            solid.quad(p(i), p(i + 1), centre, centre, iron);
            solid.beam(p(i), p(i + 1), 0.072, 0.072, trim, 4);
            if (i % 2 === 0) solid.beam(centre, p(i), 0.022, 0.022, zinc, 4);
        }
    }

    // Keep the octagonal open belfry visible against the sky on the approach.
    const axis = (y: number) => v(0, y, 0);
    box(0, 14.93, 0, 5.75, 0.19, 5.32, trim);
    box(0, 15.12, 0, 5.86, 0.1, 5.42, zinc);
    solid.beam(axis(15.16), axis(15.51), 2.02, 1.92, trim, 8);
    for (let i = 0; i < 8; i++) {
        const turn = (i + 0.5) * Math.PI / 4;
        const { box } = frame(tower.x + 1.72 * Math.sin(turn), tower.z + 1.72 * Math.cos(turn), turn);
        box(0, 15.47, 0, 1.43, 2.86, 0.16, paint);
        lancet(tower.x + 1.72 * Math.sin(turn), 15.61, tower.z + 1.72 * Math.cos(turn), turn, 0.92, 2.52);
    }
    solid.beam(axis(18.31), axis(18.65), 1.98, 2.18, trim, 8);
    solid.beam(axis(18.65), axis(shoulder), 2.18, 1.43, zinc, 8);
    solid.beam(axis(shoulder), axis(26.14), 1.43, 0.035, zinc, 8);
    solid.beam(axis(26.14), axis(tower.height), 0.042, 0.029, iron, 6);
    for (let i = 0; i < 8; i++) {
        const angle = i * Math.PI / 4;
        solid.beam(v(1.44 * Math.sin(angle), shoulder, 1.44 * Math.cos(angle)), axis(26.14),
            0.028, 0.015, trim, 4);
    }

    lancet(tower.x, 3.47, 11.56, 0, 1.34, 1.23);
    box(0, 1.23, 2.33, 2.18, 2.36, 0.29, trim);
    for (const s of [-1, 1]) {
        box(0.46 * s, 1.25, 2.5, 0.88, 2.18, 0.085, shade);
        box(0.46 * s, 2.31, 2.55, 0.73, 1.01, 0.03, stained);
        box(1.41 * s, 3.66, 2.45, 0.19, 0.38, 0.22, iron);
        for (const z of [2.9, 4.7]) {
            const y = z < 3 ? 1.25 : 0.34;
            solid.beam(v(s * 1.58, y, z), v(s * 1.58, y + 0.96, z), 0.049, 0.049, iron);
        }
        solid.beam(v(s * 1.58, 2.21, 2.9), v(s * 1.58, 1.3, 4.7), 0.061, 0.061, trim);
    }
    box(0, -0.78, 2.55, 3.55, 2.03, 0.61, stone);
    for (let i = 0; i < 7; i++) box(0, -0.78, 3 + 0.3 * i, 3.49, 1.89 - 0.146 * i, 0.32, stone);
}
