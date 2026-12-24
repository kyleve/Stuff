import { Color, type Texture } from 'three';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';
import { gambrelPlan, innPlan, pairedPlan } from './floorPlans.ts';
import { shopFront } from './shopFront.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const brick = new Color(1.65, 1.75, 1.87), iron = new Color(0x494949);
const rust = new Color(0xb67555), silver = new Color(0xb5b9bc);
const porch = new Color(0xd2c1a8), shadow = new Color(0x574943);
const slate = new Color(0x484e54), taupe = new Color(0xb0a99e);
const russet = new Color(0x9d6042), cedar = new Color(0x8c7361);
const right = Math.PI / 2;

export function innSign() {
    const ctx = canvas(560, 112);
    ctx.fillStyle = '#ebe6db';
    ctx.fillRect(0, 0, 560, 112);
    ctx.font = '900 90px Arial, sans-serif';
    ctx.fillStyle = '#9b2022';
    ctx.fillText('Bide-A-Wee', 12, 88, 355);
    ctx.fillStyle = '#132a61';
    ctx.font = '900 42px Arial, sans-serif';
    ctx.fillText('Resto-Bar', 378, 52, 168);
    ctx.font = '700 23px Arial, sans-serif';
    ctx.fillText('NORTH GOWER', 378, 87, 168);
    return canvasMap(ctx);
}

// The old sign band turns the corner under the two gables. The upper
// brick wall is set back behind the shallow, single-storey shop.
export function cornerInn(b: Exterior, batch: Batch, metal: Texture, sign: Texture) {
    const { box, frame, walls, pitched, sash } = b;
    const { main, back } = innPlan;
    const cover = batch.surface(metal);
    const masonry = { tint: brick, masonry: 'brick' as const };
    const body = { ...main, ...masonry, eave: 7.41 };
    walls(body);
    b.clippedHip({ ...body, cover, roof: rust, peak: main.height }, 5.05, 5.39);
    const rear = { ...back, ...masonry, eave: back.roofline.eave };
    walls(rear);
    pitched({ ...rear, peak: back.height, cover, roof: silver });
    for (const x of [-5.635, 1.585]) {
        const gable = { ...body, x, width: 6.17, depth: 6.19 };
        pitched({ ...gable, across: true, eave: 7.39, peak: 10.79, cover, roof: rust });
    }
    pitched({ ...body, width: 5.56, depth: 6.62, z: 5.81, joinedRear: true,
        eave: 7.39, peak: 10.47, cover, roof: rust });
    sash(-2.03, 7.73, 9.12, 0.61, 1.15);
    for (const x of [-6.31, -2.06, 2.22]) {
        sash(x, 4.64, 9.12, 0.94, 1.78);
        if (x < 0) sash(x, 1.17, 9.12, 1.11, 1.83);
    }
    for (const [side, x] of [[1, 4.67], [-1, -8.72]]) {
        const turn = side * right;
        for (const z of [-1.56, 1.23, 4.02, 6.83]) {
            sash(x, 4.64, z, 0.95, 1.78, turn);
            if (side < 0) sash(x, 1.14, z, 0.95, 1.78, turn);
        }
        sash(x, 7.87, 2.6, 0.66, 1.22, turn);
    }
    sash(6.65, 1.35, -7.07, 1.93, 1.25, right);
    for (const wing of [innPlan.shop, innPlan.door]) {
        box(wing.x, -0.85, wing.z, wing.width, 3.55, wing.depth, porch);
        box(wing.x, -0.78, wing.z, wing.width + 0.05, 1.02, wing.depth + 0.05, stone);
    }
    for (let z = -2.86; z < 9.98; z += 0.28) box(7.52, 0.25, z, 0.056, 2.41, 0.034, porch);
    for (let x = 3.06; x < 7.52; x += 0.28) box(x, 0.25, 9.98, 0.034, 2.41, 0.056, porch);
    box(4.76, 2.66, 3.58, 6.24, 0.3, 13.45, shadow);
    box(7.77, 2.76, 3.57, 0.27, 0.32, 13.58, iron);
    shopFront(b, 4.2, 9.98, 1.43, 0.09, 2.47, 1, iron, true);
    shopFront(b, 6.18, 9.98, 1.77, 0.86, 2.38, 2, iron);
    for (const z of [-0.81, 2.52, 6.24]) sash(7.52, 0.84, z, 2.15, 1.37, right, shadow);
    for (const [x, z, turn, w] of [[5.09, 10.28, 0, 5.58], [7.89, 7.42, right, 5.71]]) {
        const { v, box } = frame(x, z, turn);
        box(0, 2.39, 0, w + 0.12, 1.27, 0.21, iron);
        batch.surface(sign).quad(v(-w / 2, 2.46, 0.121), v(w / 2, 2.46, 0.121),
            v(w / 2, 3.6, 0.121), v(-w / 2, 3.6, 0.121), trim);
    }
}

export function gambrelCottage(b: Exterior) {
    const { walls, box, v, canopy, sash, boards, tiles } = b;
    const { main, leanTo } = gambrelPlan;
    walls({ ...main, tint: trim, eave: 3.04 });
    // The short, steep skirt changes pitch just below the dormer sills.
    const profile = [[-2.97, 3.04], [-0.88, 5.92], [1, 6.84], [3.1, 5.92], [5.19, 3.04]];
    for (let i = 1; i < profile.length; i++) {
        const [z, y] = profile[i - 1], [end, top] = profile[i];
        const rise = Math.hypot(top - y, end - z);
        tiles.quad(v(-4.94, y, z), v(5.38, y, z), v(5.38, top, end), v(-4.94, top, end), slate, 5.16, rise / 2.4);
        for (const edge of [-4.94, 5.38]) {
            b.solid.quad(v(edge, y - 0.16, z), v(edge, top - 0.16, end), v(edge, top, end), v(edge, y, z), trim);
        }
    }
    for (const z of [-2.83, 5.07]) box(0.21, 2.87, z, 10.38, 0.18, 0.36, trim);
    for (const x of [-2.95, 3.38]) {
        const dormer = { x, z: 3.96, width: 2.34, depth: 1.2, base: { storey: 3.52 }, eave: 5.29, tint: trim };
        walls(dormer);
        canopy(x, 5.32, 2.03, 2.69, 2.78, 1.13, slate);
        for (const a of [-0.55, 0.55]) sash(x + a, 3.98, 4.56, 0.87, 1.03);
        sash(x, 0.93, 4.83, 1.97, 1.59);
    }
    for (const side of [-1, 1]) {
        const x = side < 0 ? -4.68 : 5.1;
        const peak = v(x, 6.84, 1);
        boards.quad(v(x, 3.04, -2.97), v(x, 3.04, 5.19), v(x, 5.92, 3.1), v(x, 5.92, -0.88),
            trim, { span: 8.16 / 1.2, inset: 2.09 / 1.2 }, 2.88 / 1.12);
        boards.quad(v(x, 5.92, -0.88), v(x, 5.92, 3.1), peak, peak,
            trim, 3.98 / 1.2, [2.88 / 1.12, 3.8 / 1.12]);
        for (const z of [-0.76, 2.94]) sash(x, 1.01, z, 1.27, 1.51, side * right);
        sash(x, 4.02, 1.08, 1.74, 1.5, side * right);
    }
    walls({ ...leanTo, tint: trim, eave: 2.46 });
    canopy(leanTo.x, 2.46, -2.41, 6.11, 3.54, 1.09, slate, Math.PI);
    walls({ ...gambrelPlan.porch, tint: trim, eave: 2.81 });
    canopy(0.35, 2.8, 4.42, 4.64, 2.26, 0.96, slate);
    b.entrance(0.35, 0.24, 6.41, charcoal);
    b.steps(0.35, 0.22, 6.47, 1.31);
    for (const x of [-0.95, 1.65]) sash(x, 0.77, 6.4, 1.19, 1.64);
    for (const [x, turn] of [[-1.71, -right], [2.4, right]]) sash(x, 0.77, 5.61, 1.17, 1.64, turn);
    for (const rail of [gambrelPlan.westRail, gambrelPlan.eastRail]) {
        for (const side of [-0.5, 0, 0.5]) box(rail.x + side * rail.width, -0.48, rail.z, 0.12, 1.35, 0.12, cedar);
        for (const y of [0.18, 0.63]) box(rail.x, y, rail.z, rail.width + 0.1, 0.11, 0.1, cedar);
    }
}

export function pairedHips(b: Exterior) {
    const { walls, box, sash, v, solid } = b;
    const { left, right: inset, link, back } = pairedPlan;
    for (const wing of [left, inset, link, back]) {
        const block = { ...wing, tint: taupe, eave: Math.min(7.23, wing.height) };
        walls(block);
        if (wing === left || wing === inset) {
            b.pitched({ ...block, roof: russet, peak: wing.height, hip: 4.02 });
        } else {
            box(wing.x, wing.height - 0.16, wing.z, wing.width + 0.24, 0.21, wing.depth + 0.24, iron);
        }
    }
    for (const y of [1.24, 5.03]) {
        for (const x of [-5.91, -1.03, 2.45, 6.3]) {
            const z = x < 0 ? 9.1 : 7.12;
            if (x > 0 && x < 3 && y < 2) continue;
            for (const offset of [-0.52, 0.52]) sash(x + offset, y, z, 0.89, 1.43, 0, iron);
        }
        for (const z of [-6.35, -3.48]) sash(6.49, y, z, 1.25, 1.41, right);
        for (const z of [0.29, 4.61]) sash(8.19, y, z, 1.18, 1.51, right, iron);
        for (const z of [2.81, 6.81]) sash(-7.64, y, z, 1.26, 1.41, -right);
    }
    b.canopy(4.48, 3.17, 7.01, 7.88, 2.45, 0.91, iron);
    box(4.52, -0.95, 8.15, 7.42, 1.5, 2.07, stone);
    b.entrance(3.15, 0.59, 7.12, shadow);
    b.steps(3.15, 0.54, 9.18, 1.68);
    for (const x of [0.95, 2.26, 4.04, 6.13, 8.11]) box(x, 0.54, 9.09, 0.13, 2.54, 0.13, cedar);
    b.railing(1.61, 0.54, 9.12, 1.29, cedar);
    b.railing(6.07, 0.54, 9.12, 4.06, cedar);
    b.railing(8.13, 0.54, 8.14, 1.98, cedar, right);
    solid.beam(v(0.43, 0, 9.36), v(0.43, 12.02, 9.36), 0.049, 0.021, iron);
    for (const y of [11.27, 12]) solid.beam(v(0.04, y, 9.36), v(0.82, y, 9.36), 0.023, 0.023, iron);
}
