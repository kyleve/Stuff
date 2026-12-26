import { Color } from 'three';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';
import { kitchenPlan, pizzaPlan, twinPlan } from './floorPlans.ts';
import { shopFront, signboard } from './shopFront.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const iron = new Color(0x363438), slate = new Color(0x565962), reveal = new Color(0xacaeab);
const cream = new Color(0xebe9e4), burgundy = new Color(0x641b2b), buff = new Color(1.09, 1.03, 0.91);
const right = Math.PI / 2;

export function twinDoors(b: Exterior) {
    const { walls, pitched, box, sash, v, solid } = b;
    const main = { ...twinPlan.front, eave: 4.76, tint: trim };
    const wing = { ...twinPlan.rear, eave: twinPlan.rear.roofline.eave, tint: cream };
    walls(main);
    walls(wing);
    pitched({ ...main, across: true, roof: slate, peak: main.height, ridgeOffset: -0.29 });
    pitched({ ...wing, roof: slate, peak: wing.height, ridgeOffset: -0.38 });
    pitched({ x: 0.59, z: 5.21, width: 3.81, depth: 3.14, eave: main.eave,
        peak: 6.25, roof: slate, tint: trim, joinedRear: true });
    for (const y of [0.94, 3.73]) for (const z of [1.14, 3.97]) sash(6.12, y, z, 0.79, 1.43, right);
    for (const z of [-3.63, 0.67, 4.24]) sash(-4.94, 0.98, z, 0.94, 1.48, -right);
    sash(1.14, 1.23, -3.62, 0.91, 1.37, right);

    // The transom is below the centre of each broad window, and only
    // the lower lights are divided in quarters.
    for (const x of [-2.44, 3.62]) {
        box(x, 1.06, 6.78, 2.53, 1.96, 0.13, reveal);
        b.shop.quad(v(x - 1.17, 1.14, 6.86), v(x + 1.17, 1.14, 6.86),
            v(x + 1.17, 2.94, 6.86), v(x - 1.17, 2.94, 6.86), trim);
        for (const y of [1.11, 1.73, 2.97]) box(x, y - 0.034, 6.89, 2.51, 0.073, 0.083, trim);
        for (let i = -2; i <= 2; i++) box(x + i * 0.6, 1.11, 6.89, 0.064, i % 2 ? 0.62 : 1.86, 0.082, trim);
    }
    box(0.59, 0.44, 6.76, 2.42, 2.56, 0.19, reveal);
    box(0.59, 0.44, 6.86, 0.215, 2.51, 0.13, cream);
    for (const s of [-1, 1]) {
        const x = 0.59 + s * 0.62;
        box(x, 0.5, 6.87, 0.93, 2.2, 0.059, trim);
        for (const a of [-0.19, 0.19]) for (const y of [0.69, 1.58, 2.24]) {
            box(x + a, y, 6.91, 0.31, y < 1 ? 0.66 : y < 2 ? 0.56 : 0.26, 0.037, cream);
        }
        box(x - s * 0.38, 1.35, 6.93, 0.047, 0.114, 0.09, iron);
        box(0.59 + s * 1.51, 2.3, 6.84, 0.139, 0.32, 0.18, iron);
        box(0.59 + s * 1.51, 2.36, 6.94, 0.109, 0.181, 0.019, trim);
    }
    box(0.59, -0.4, 7.21, 2.89, 0.89, 1.04, stone);
    // There is another 20 cm drop to the foot of the stair on the sloping lot.
    for (let i = 0; i < 3; i++) box(0.59, -0.78, 7.89 + i * 0.31, 2.89, 1.10 - i * 0.17, 0.32, stone);
    for (const x of [-0.77, 0.59, 1.95]) {
        solid.beam(v(x, 1.33, 6.91), v(x, 1.33, 7.71), 0.031, 0.031, iron);
        solid.beam(v(x, 1.33, 7.71), v(x, 0.82, 8.58), 0.031, 0.031, iron);
        for (let i = 0; i < 7; i++) {
            const drop = Math.max(i - 3, 0) * 0.17;
            box(x, 0.38 - drop, 6.92 + 0.27 * i, 0.039, 0.95, 0.039, iron);
        }
    }
}

export function pizzaSigns() {
    const ctx = canvas(320, 200);
    ctx.beginPath();
    ctx.ellipse(160, 100, 155, 94, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#6c1823';
    ctx.fill();
    ctx.strokeStyle = ctx.fillStyle = '#f9efd9';
    ctx.lineWidth = 6;
    ctx.stroke();
    ctx.font = 'bold 79px Georgia, serif';
    ctx.textAlign = 'center';
    ctx.fillText('PIZZA', 160, 126, 243);
    return { oval: canvasMap(ctx), fascia: signboard('PIZZA', '#fff3db', '#781927', 5.33) };
}

function terrace({ box, v, solid }: Exterior) {
    const { x, z, width, depth } = pizzaPlan.terrace;
    const edge = z + depth / 2;
    box(x, -0.79, z, width, 1.24, depth, stone);
    box(x, 0.43, z, width + 0.04, 0.08, depth + 0.04, reveal);
    for (const [left, end] of [[-5.32, -0.02], [1.47, 6.51]]) {
        for (const y of [0.57, 0.8, 1.04, 1.29, 1.54]) {
            box((left + end) / 2, y, edge - 0.08 + (y - 0.57) * 0.28, end - left, 0.043, 0.064, iron);
        }
        for (let i = 0; i <= 5; i++) {
            const x = left + (end - left) * i / 5;
            solid.beam(v(x, 0.48, edge - 0.11), v(x, 1.58, edge + 0.2), 0.058, 0.058, iron, 4);
        }
    }
    box(0.72, -0.4, edge + 0.15, 1.48, 0.76, 0.32, stone);
    box(0.72, -0.4, edge + 0.46, 1.48, 0.62, 0.32, stone);
}

export function pizzeria(b: Exterior, batch: Batch, signs: ReturnType<typeof pizzaSigns>) {
    const { box, walls, v, solid, sash } = b;
    const { front, rear } = pizzaPlan;
    walls({ ...front, eave: 6.91, tint: buff, masonry: 'concrete' });
    walls({ ...rear, eave: 3.09, tint: reveal });
    box(front.x, 6.81, front.z, 12.31, 0.17, 8.79, charcoal);
    box(front.x, 6.97, front.z, 12.61, 0.15, 9.04, slate);
    box(rear.x, 3.05, rear.z, 9.64, 0.16, 5.16, slate);
    box(0.06, 3.19, -3.18, 4.64, 3.01, 3.28, stone);
    box(0.06, 6.17, -3.18, 4.73, 0.17, 3.45, charcoal);
    for (const x of [-4.01, -0.97, 2.05, 5.09]) sash(x, 4.4, 6.88, 1.09, 1.59);
    for (const s of [-1, 1]) for (const z of [0.12, 3.74]) {
        sash(0.6 + s * 6, 4.4, z, 1.05, 1.59, s * right);
        sash(0.6 + s * 6, 1.16, z, 0.96, 1.43, s * right);
    }
    for (const x of [-1.26, 5.15]) b.entrance(x, 0.51, 6.87, trim);
    for (const x of [-4.01, 2.35]) shopFront(b, x, 6.87, 2.09, 0.93, 2.94, 1);
    box(0.61, 3.36, 6.95, 5.62, 0.81, 0.18, burgundy);
    batch.surface(signs.fascia).quad(v(-2.14, 3.39, 7.05), v(3.36, 3.39, 7.05),
        v(3.36, 4.13, 7.05), v(-2.14, 4.13, 7.05), trim);
    box(3.59, 5.21, 7.75, 0.09, 0.09, 1.86, iron);
    solid.beam(v(3.59, 5.78, 6.87), v(3.59, 5.26, 8.48), 0.026, 0.026, iron);
    for (const z of [7.69, 8.29]) box(3.59, 4.94, z, 0.031, 0.29, 0.031, iron);
    for (const side of [-1, 1]) {
        const { v } = b.frame(3.59 + side * 0.035, 7.99, side * right);
        batch.surface(signs.oval, true).quad(v(-0.74, 4.11, 0), v(0.74, 4.11, 0),
            v(0.74, 5.04, 0), v(-0.74, 5.04, 0), trim);
    }
    terrace(b);
}

export function kitchen(b: Exterior) {
    const { main } = kitchenPlan;
    b.walls({ ...main, eave: 3.08, tint: reveal });
    b.box(0, 3.04, 0, main.width + 0.24, 0.16, main.depth + 0.24, slate);
    b.entrance(4.7, 0.19, -3.43, cream, right);
    b.sash(4.7, 1.34, 2.91, 1.64, 0.99, right);
    b.entrance(-2.53, 0.19, -8.05, cream, Math.PI);
}
