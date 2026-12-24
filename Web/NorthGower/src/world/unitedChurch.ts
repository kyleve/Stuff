import { Color, type Texture } from 'three';
import { charcoal, trim, type Exterior } from './exterior.ts';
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

// The main gable looks up Fourth Line from the far side of Church Street.
// The surface model resolves the nave ridge and the high return at the
// belfry separately. The needle above it is an estimate from street level.
export function unitedChurch(building: Exterior, batch: Batch, board: Texture) {
    const { v, box, solid, walls, pitched, frame } = building;
    const nave = { x: 0, z: -1.46, width: 13.1, depth: 16.68, eave: 7.91, base: { foundation: 1.28 }, tint: paint };
    const tower = { x: 0, z: 7.54, width: 4.96, depth: 4.52, eave: 14.48, base: { foundation: 1.28 }, tint: paint };
    walls(nave);
    pitched({ ...nave, peak: 12.12, roof: zinc, overhang: 0.42 });
    walls(tower);

    // A pair of curved arch mouldings, with dark glazing between them.
    function lancet(x: number, y: number, z: number, turn: number, width: number, height: number) {
        const { v, box } = frame(x, z, turn);
        const w = width / 2, spring = y + height - width * 0.73;
        box(0, y - 0.1, 0.05, width + 0.18, spring - y + 0.13, 0.16, trim);
        box(0, y, 0.14, width, spring - y, 0.05, stained);
        if (height > 3) {
            const mid = (spring + y) / 2;
            const reflection = new Color(0x4c606e);
            solid.quad(v(-w, mid, 0.17), v(w, mid, 0.17), v(w, spring, 0.17), v(-w, spring, 0.17),
                reflection, 1, 1, 0.53);
        }
        box(0, y - 0.14, 0.12, width + 0.35, 0.1, 0.29, shade);
        for (const side of [-1, 1]) {
            const arch = (t: number) => v(side * w * (1 - t * t), spring + t * (height + y - spring), 0.164);
            for (let i = 0; i < 6; i++) {
                const a = arch(i / 6), b = arch((i + 1) / 6);
                const centre = v(0, spring, 0.164);
                solid.quad(a, b, centre, centre, stained);
                solid.beam(a, b, 0.073, 0.073, trim, 5);
            }
            box(w * side, y, 0.18, 0.085, spring - y, 0.08, trim);
        }
        box(0, y, 0.18, 0.055, height, 0.06, trim);
        for (const level of [spring, (y + spring) / 2]) box(0, level, 0.18, width, 0.061, 0.08, shade);
    }

    for (const s of [-1, 1]) {
        const side = s * nave.width / 2;
        box(side, -1.3, nave.z, 0.11, 2.59, nave.depth, stone);
        for (let row = 0; row < 6; row++) {
            const y = 1.18 - row * 0.285;
            box(side, y, nave.z, 0.14, 0.022, nave.depth, shade);
            for (let j = 0; j < 25; j++) {
                box(side, y, -9.49 + j * 0.63 + (row % 2) * 0.31, 0.14, 0.277, 0.019, shade);
            }
        }
        box(side, 1.24, nave.z, 0.28, 0.14, nave.depth, charcoal);
        box(side, 7.46, nave.z, 0.34, 0.32, nave.depth, trim);
        for (const z of [-7.14, -3.23, 0.68, 4.59]) lancet(side, 2.33, z, s * Math.PI / 2, 1.18, 4.08);
        lancet(4.43 * s, 2.33, 6.88, 0, 1.16, 4.08);
        box(4.5 * s, 7.46, 6.88, 4.18, 0.31, 0.3, trim);
    }
    box(0, 14.08, tower.z, 5.24, 0.4, 4.81, shade);
    lancet(0, 8.18, 9.8, 0, 1.12, 3.05);
    for (const angle of [0, Math.PI / 2, -Math.PI / 2, Math.PI]) {
        const { v } = frame(0, tower.z, angle);
        const face = Math.abs(Math.sin(angle)) > 0.5 ? tower.width / 2 : tower.depth / 2;
        for (let i = 0; i < 16; i++) {
            const p = (k: number) => v(0.44 * Math.sin(k * Math.PI / 8), 13.04 + 0.44 * Math.cos(k * Math.PI / 8), face + 0.04);
            const centre = v(0, 13.04, face + 0.04);
            solid.quad(p(i), p(i + 1), centre, centre, iron);
            solid.beam(p(i), p(i + 1), 0.072, 0.072, trim, 4);
            if (i % 2 === 0) solid.beam(centre, p(i), 0.022, 0.022, zinc, 4);
        }
    }

    // Keep the octagonal open belfry visible against the sky on the approach.
    const axis = (y: number) => v(0, y, tower.z);
    box(0, 14.4, tower.z, 5.75, 0.19, 5.32, trim);
    box(0, 14.59, tower.z, 5.86, 0.1, 5.42, zinc);
    solid.beam(axis(14.63), axis(14.98), 2.02, 1.92, trim, 8);
    for (let i = 0; i < 8; i++) {
        const turn = (i + 0.5) * Math.PI / 4;
        const { box } = frame(1.72 * Math.sin(turn), tower.z + 1.72 * Math.cos(turn), turn);
        box(0, 14.94, 0, 1.43, 2.28, 0.16, paint);
        lancet(1.72 * Math.sin(turn), 14.99, tower.z + 1.72 * Math.cos(turn), turn, 0.89, 1.98);
    }
    solid.beam(axis(17.21), axis(17.55), 1.98, 2.18, trim, 8);
    solid.beam(axis(17.55), axis(17.78), 2.18, 1.43, zinc, 8);
    solid.beam(axis(17.78), axis(24.96), 1.43, 0.035, zinc, 8);
    solid.beam(axis(24.96), axis(25.77), 0.042, 0.029, iron, 6);
    for (let i = 0; i < 8; i++) {
        const angle = i * Math.PI / 4;
        solid.beam(v(1.44 * Math.sin(angle), 17.78, tower.z + 1.44 * Math.cos(angle)), axis(24.96),
            0.028, 0.015, trim, 4);
    }

    lancet(0, 3.47, 9.8, 0, 1.34, 1.23);
    box(0, 1.23, 9.87, 2.18, 2.36, 0.29, trim);
    for (const s of [-1, 1]) {
        box(0.46 * s, 1.25, 10.04, 0.88, 2.18, 0.085, shade);
        box(0.46 * s, 2.31, 10.09, 0.73, 1.01, 0.03, stained);
        box(1.41 * s, 3.66, 9.99, 0.19, 0.38, 0.22, iron);
        for (const z of [10.44, 12.24]) {
            const y = z < 11 ? 1.25 : 0.34;
            solid.beam(v(s * 1.58, y, z), v(s * 1.58, y + 0.96, z), 0.049, 0.049, iron);
        }
        solid.beam(v(s * 1.58, 2.21, 10.44), v(s * 1.58, 1.3, 12.24), 0.061, 0.061, trim);
    }
    box(0, -0.78, 10.09, 3.55, 2.03, 0.61, stone);
    for (let i = 0; i < 7; i++) box(0, -0.78, 10.54 + 0.3 * i, 3.49, 1.89 - 0.146 * i, 0.32, stone);
    for (const x of [-5.66, -3.64]) box(x, -0.4, 12.92, 0.124, 2.39, 0.13, iron);
    box(-4.65, 0.94, 12.92, 2.28, 1.37, 0.14, iron);
    batch.surface(board).quad(v(-5.7, 1.01, 13), v(-3.6, 1.01, 13), v(-3.6, 2.24, 13), v(-5.7, 2.24, 13), trim);
}
