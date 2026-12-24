import { Color, type Texture } from 'three';
import type { Elevation } from './elevation.ts';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';
import { trinityPlan as plan } from './floorPlans.ts';
import { buildingFrame } from './geometry.ts';
import { lancets } from './lancets.ts';
import { parishSign } from './parking.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const coping = new Color(0xc3b7a0), stonework = new Color(1.06, 1.09, 1.19), zinc = new Color(0xe0e0db);
const red = new Color(0x7a201c), brass = new Color(0xc3a865), blue = new Color(0x24538d);

export function trinityBoard() {
    const ctx = canvas(600, 280);
    ctx.fillStyle = '#184778';
    ctx.fillRect(0, 0, 600, 280);
    ctx.strokeStyle = ctx.fillStyle = '#fbf8f1';
    ctx.lineWidth = 5;
    ctx.strokeRect(10, 10, 580, 260);
    ctx.textAlign = 'center';
    ctx.font = 'bold 76px Georgia, serif';
    ctx.fillText('HOLY TRINITY', 300, 119, 540);
    ctx.font = '44px Georgia, serif';
    ctx.fillText('Anglican Church', 300, 181, 530);
    ctx.font = '26px Arial, sans-serif';
    ctx.fillText('N O R T H   G O W E R', 300, 237);
    return canvasMap(ctx);
}

function noticeboard(solid: Exterior['solid'], batch: Batch, board: Texture, ground: Elevation) {
    const { box, v } = buildingFrame(parishSign, ground(parishSign), solid);
    for (const s of [-1, 1]) {
        box(0.95 * s, -0.39, 0, 0.108, 2.62, 0.108, blue);
        box(0.95 * s, 2.23, 0, 0.13, 0.064, 0.13, zinc);
        const x = 0.91 * s, z = 0.077 * s;
        batch.surface(board).quad(v(-x, 1.2, z), v(x, 1.2, z), v(x, 2.04, z), v(-x, 2.04, z), trim);
    }
    box(0, 1.16, 0, 1.8, 0.92, 0.14, blue);
    box(0, 0.78, 0, 1.36, 0.32, 0.084, trim);
}

function tower(b: Exterior) {
    const { x, z, width, depth, height, roofline } = plan.tower;
    const top = roofline.eave, front = z + depth / 2;
    const { solid, frame, steps } = b;
    const { box, v } = frame(x, z);
    const lancet = lancets(b, coping);
    b.walls({ ...plan.tower, eave: top, tint: stonework, masonry: 'limestone' });
    for (const y of [0.36, 5.6, 10.14, 10.34, 14.57]) {
        box(0, y, 0, width + 0.22, 0.16, depth + 0.22, coping);
    }
    for (const side of [-1, 1]) {
        const wall = side * width / 2;
        for (const end of [-1, 1]) {
            box(wall, 14.74, end * depth / 2, 0.46, 0.95, 0.46, stone);
            box(wall, 15.64, end * depth / 2, 0.53, 0.1, 0.53, coping);
        }
        for (const dx of [-0.67, 0.67]) {
            lancet(x + dx, 10.92, z + side * depth / 2, side === 1 ? 0 : Math.PI, 0.84, 3.15);
            lancet(x + wall, 10.92, z + dx, side * Math.PI / 2, 0.84, 3.15);
            lancet(x + wall, 5.96, z + dx, side * Math.PI / 2, 0.59, 2.4);
            for (let i = 0; i < 13; i++) {
                const y = 10.94 + 0.183 * i;
                box(dx, y, side * (depth / 2 + 0.205), 0.81, 0.087, 0.06, stone);
                box(wall + side * 0.205, y, dx, 0.06, 0.087, 0.81, stone);
            }
        }
        box(1.72 * side, -0.31, depth / 2 + 0.18, 0.51, 5.23, 0.52, stone);
        box(1.72 * side, 4.92, depth / 2 + 0.18, 0.57, 0.17, 0.59, coping);
    }

    // Three smaller lights sit above the arched west door.
    for (const dx of [-0.88, 0, 0.88]) lancet(x + dx, 6.06, front, 0, 0.49, 1.61);
    lancet(x, 0.38, front, 0, 2.12, 3.91);
    for (const side of [-1, 1]) {
        const edge = depth / 2 + 0.29;
        const point = (a: number, y: number) => v(side * a, y, edge);
        solid.quad(point(0, 0.36), point(1.01, 0.36), point(0.98, 2.82), point(0, 4.09), red);
        solid.beam(point(1.23, 3.06), point(0, 4.63), 0.14, 0.14, coping, 5);
        box(1.23 * side, 0.27, edge, 0.31, 2.81, 0.29, coping);
        for (let i = 1; i < 6; i++) {
            const t = i / 6;
            box(side * t, 0.39, edge + 0.006, 0.013, 3.68 - 1.26 * t, 0.02, charcoal);
        }
        box(0.12 * side, 1.41, edge + 0.02, 0.054, 0.24, 0.085, brass);
        for (const y of [0.91, 2.36]) box(0.73 * side, y, edge + 0.02, 0.58, 0.059, 0.032, charcoal);
    }
    box(0, 0.34, depth / 2 + 0.312, 0.04, 3.75, 0.02, charcoal);
    steps(x, 0.36, front + 0.41, 3.19);
    box(0, top - 0.58, 0, width + 0.11, 0.57, depth + 0.11, stone);
    box(0, top - 0.04, 0, width + 0.27, 0.13, depth + 0.27, coping);
    const peak = v(0, height - 0.92, 0);
    solid.beam(v(0, top + 0.08, 0), peak, 1.99, 0.049, zinc, 8);
    for (let i = 0; i < 8; i++) {
        const a = i * Math.PI / 4;
        solid.beam(v(2 * Math.cos(a), top + 0.08, 2 * Math.sin(a)), peak, 0.047, 0.021, trim, 4);
    }
    solid.beam(peak, v(0, height, 0), 0.061, 0.043, trim);
    box(0, height - 0.34, 0, 0.68, 0.084, 0.114, trim);
}

export function holyTrinity(b: Exterior, batch: Batch, sheet: Texture, sign: Texture, ground: Elevation) {
    const { walls, pitched, box, solid, v } = b;
    const { nave, annex, passage, porch } = plan;
    const cover = batch.surface(sheet);
    const lancet = lancets(b, coping);
    const body = { ...nave, eave: nave.roofline.eave, tint: stonework, masonry: 'limestone' as const };
    walls(body);
    pitched({ ...body, peak: nave.height, roof: zinc, cover, ridgeOffset: -0.09, overhang: 0.23 });
    for (const wing of [annex, passage]) {
        const block = { ...wing, tint: new Color(0xe2dad0), eave: wing.roofline.eave };
        walls(block);
        pitched({ ...block, peak: wing.height, roof: new Color(0x8e8a84) });
    }
    for (const x of [-5.37, -2.17]) b.sash(x, 0.87, -16.93, 1.54, 1.24, Math.PI);
    for (const dx of [-1.3, 0, 1.3]) {
        lancet(nave.x + dx, 2.23, -8.72, Math.PI, 0.94, dx === 0 ? 4.63 : 3.58);
    }
    for (const side of [-1, 1]) {
        const x = nave.x + side * nave.width / 2;
        const lip = x + 0.19 * side;
        box(x, 0.31, nave.z, 0.29, 0.18, nave.depth, coping);
        box(lip, 3.87, nave.z, 0.21, 0.095, nave.depth + 0.5, charcoal);
        lancet(nave.x + 3.73 * side, 0.71, 15.98, 0, 1.26, 3.27);
        for (let i = 0; i < 6; i++) {
            const z = 15.6 - i * 3.78;
            if (side < 0 && z < 1.2) continue;
            walls({ x: lip, z, width: 0.59, depth: 0.66, eave: 2.82, tint: stonework, masonry: 'limestone' });
            box(lip, 0.28, z, 0.73, 0.26, 0.78, coping);
            box(lip, 2.81, z, 0.63, 0.19, 0.71, coping);
            solid.quad(v(x, 3.31, z - 0.37), v(x, 3.31, z + 0.37),
                v(x + side * 0.535, 2.99, z + 0.37), v(x + side * 0.535, 2.99, z - 0.37), coping);
            if (i < 5) lancet(x, 1.02, z - 1.88, side * Math.PI / 2, 1.08, 2.16);
        }
    }
    // The ground drops nearly 40 cm from the tower to the side door.
    // Follow the fall beside the church with an open flight of timber steps.
    const turn = Math.PI / 2;
    b.entrance(6.8, 0.52, porch.z, trim, turn);
    const entry = b.frame(6.8, porch.z, turn);
    const oak = new Color(0xa87955);
    for (let i = 0; i < 5; i++) {
        const z = 0.43 + 0.326 * i, y = 0.47 - 0.173 * i;
        entry.box(0, y, z, 1.96, 0.054, 0.353, oak);
        for (const s of [-1, 1]) {
            const edge = 0.91 * s;
            if (i === 0 || i === 4) entry.box(edge, -0.53, z, 0.104, y + 1.47, 0.11, oak);
            for (const offset of [-0.083, 0.083]) entry.box(edge, y, z + offset, 0.04, 0.86, 0.046, oak);
        }
    }
    for (const s of [-1, 1]) {
        const x = s * 1.22, y = porch.roofline.eave, peak = porch.height;
        const { v } = entry;
        for (const level of [1.32, 0.38]) {
            solid.beam(v(0.91 * s, level, 0.43), v(0.91 * s, level - 0.69, 1.74), 0.072, 0.072, oak, 4);
        }
        cover.quad(v(x, y, 1.54), v(x, y, -0.11), v(0, peak, -0.11), v(0, peak, 1.54), zinc);
        solid.beam(v(x, y, 1.54), v(0, peak, 1.54), 0.086, 0.086, trim, 4);
        solid.beam(v(0.9 * s, 2.23, 0), v(0.9 * s, y, 1.39), 0.086, 0.086, trim, 4);
        solid.beam(v(0, y, 1.54), v(x * 0.43, y + 0.44, 1.54), 0.045, 0.045, trim, 4);
    }
    entry.box(0, 2.98, 1.54, 2.44, 0.11, 0.11, trim);
    tower(b);
    noticeboard(solid, batch, sign, ground);
}
