import { Color } from 'three';
import { charcoal, steel, stone, trim, type Exterior } from './exterior.ts';
import { beggsPlan, creekHousePlan, kellyPlan } from './floorPlans.ts';
import type { Faces } from './geometry.ts';

const red = { tint: new Color(2.26, 1.17, 0.82), masonry: 'brick' as const };
const buff = new Color(0xd7b681);
const pewter = new Color(0xc1c6c6), slate = new Color(0x696768);
const pine = new Color(0x947d64), green = new Color(0x314542);
const right = Math.PI / 2;

// A shallow brick arch follows the top rail. A short course at the
// springing point steps down the sides of the narrow upstairs windows.
function arch(b: Exterior, x: number, y: number, z: number, w: number, h: number, turn: number, stone: Color) {
    const { v, box } = b.frame(x, z, turn);
    b.sash(x, y, z, w, h, turn);
    const point = (t: number, rise: number) =>
        v(t * (w / 2 + 0.14), y + h + 0.05 + 0.108 * (1 - t * t) + rise, 0.095);
    for (let i = 0; i < 11; i++) {
        const a = i * 2 / 11 - 1, end = a + 2 / 11;
        b.solid.quad(point(a, 0), point(end, 0), point(end, 0.174), point(a, 0.174), stone);
        b.solid.quad(v(a * (w / 2 + 0.14), y + h, 0.091), v(end * (w / 2 + 0.14), y + h, 0.091),
            point(end, 0), point(a, 0), trim);
    }
    for (const side of [-1, 1]) box(side * (w / 2 + 0.125), y + h - 0.31, 0.045, 0.109, 0.53, 0.082, stone);
}

function post(b: Exterior, x: number, z: number, y: number, top: number, along = 0) {
    const { box, v } = b.frame(x, z, along);
    box(0, y, 0, 0.174, 0.85, 0.174, trim);
    b.solid.beam(v(0, y + 0.79, 0), v(0, top, 0), 0.071, 0.062, trim);
    for (const h of [y + 0.79, y + 0.95, top - 0.51, top - 0.17]) box(0, h, 0, 0.172, 0.089, 0.172, trim);
    for (const side of [-1, 1]) {
        b.solid.beam(v(0, top - 0.48, 0), v(0.46 * side, top, 0), 0.048, 0.037, trim, 4);
        b.solid.beam(v(0, top - 0.32, 0), v(0.21 * side, top, 0), 0.036, 0.03, trim, 4);
    }
}

export function beggs(b: Exterior) {
    const { gable, house, back, bay } = beggsPlan;
    const { v, box, walls, pitched } = b;
    for (const wing of [
        { ...gable, eave: gable.roofline.eave }, { ...house, eave: 4.45, across: true }, { ...back, eave: back.roofline.eave },
    ]) {
        walls({ ...wing, ...red });
        pitched({ ...wing, ...red, peak: wing.height, roof: slate, overhang: 0.19 });
    }
    // The buff quoins alternate short and long courses around each edge.
    for (const [x, z] of [[-5.19, 8.01], [-0.12, 8.01], [3.29, 5.83]]) {
        const side = x < -4 ? -1 : 1;
        for (let i = 0; i < 16; i++) {
            const w = i % 2 === 0 ? 0.39 : 0.18;
            const y = 0.34 + i * 0.24;
            box(x - side * (w / 2 - 0.023), y, z, w, 0.231, 0.06, buff);
            box(x, y, z - (0.57 - w) / 2, 0.06, 0.231, 0.57 - w, buff);
        }
    }
    for (const [y, w] of [[5.92, 0.23], [6.01, 0.44], [6.1, 0.61], [6.19, 0.44], [6.28, 0.23]]) {
        box(gable.x, y, 8.021, w, 0.088, 0.045, buff);
    }
    for (const x of [-3.27, -2.03]) arch(b, x, 3.93, 8.01, 0.39, 1.49, 0, buff);
    for (const z of [1.54, 4.86, 6.55]) arch(b, -5.19, 1.06, z, 0.74, 1.83, -right, buff);
    const front = { ...bay, eave: 3.13, ...red };
    walls(front);
    pitched({ ...front, hip: 0.53, overhang: 0.16, peak: bay.height, roof: slate, across: true });
    box(bay.x, 3, 9.08, 2.87, 0.14, 0.21, trim);
    arch(b, bay.x, 0.71, 9, 1.28, 1.86, 0, buff);
    box(bay.x, 1.91, 9.114, 1.24, 0.073, 0.044, trim);
    for (let i = 0; i < 12; i++) {
        const point = (n: number) => v(bay.x + Math.cos(n * Math.PI / 6) * 0.168,
            2.27 + Math.sin(n * Math.PI / 6) * 0.168, 9.129);
        b.solid.beam(point(i), point(i + 1), 0.016, 0.016, buff, 4);
    }

    const dormer = { ...red, x: 1.78, z: 4.85, width: 1.65, depth: 2.38, eave: 5.36, base: { storey: 3.98 } };
    walls(dormer);
    pitched({ ...dormer, roof: slate, peak: 6.43, overhang: 0.16, joinedRear: true });
    arch(b, 1.78, 4.08, 6.04, 0.76, 1.11, 0, buff);
    arch(b, 1.91, 1.08, 5.83, 0.81, 1.51, 0, buff);
    b.entrance(0.57, 0.34, 5.83, green);
    box(2.46, -0.78, 6.88, 5.17, 1.08, 2.16, stone);
    box(4.18, -0.78, 2.86, 1.76, 1.08, 6.09, stone);
    b.steps(0.75, 0.28, 7.95, 1.49);
    for (const z of [1.15, 4.41]) arch(b, 3.29, 1.19, z, 0.84, 1.39, right, buff);
    // Both porch slopes meet at the corner post. Lapping two canopies
    // here would leave a triangle of white fascia sticking out of the hip.
    const hip = v(3.29, 3.71, 5.83), corner = v(5.21, 2.74, 8.15);
    b.tiles.quad(v(-0.12, 2.74, 8.15), corner, hip, v(-0.12, 3.71, 5.83), slate, 2.72, 1.32);
    b.tiles.quad(corner, v(5.21, 2.74, -0.38), v(3.29, 3.71, -0.38), hip, slate, 4.36, 1.1);
    b.solid.beam(hip, corner, 0.066, 0.061, slate, 4);
    box(2.53, 2.59, 8.12, 5.48, 0.16, 0.14, trim);
    box(5.16, 2.59, 3.88, 0.14, 0.16, 8.62, trim);
    b.solid.quad(v(3.29, 3.71, -0.38), v(5.21, 2.74, -0.38),
        v(5.21, 2.59, -0.38), v(3.29, 2.59, -0.38), trim);
    for (const x of [0.04, 2.58, 4.91]) post(b, x, 7.83, 0.29, 2.64);
    for (const z of [-0.04, 2.56, 5.51]) post(b, 4.91, z, 0.29, 2.71, right);
    for (const z of [-2.19, -4.94]) b.sash(3.77, 0.99, z, 0.97, 1.47, right);
}

export function kelly(b: Exterior, cover: Faces) {
    const { house, side, back, bay } = kellyPlan;
    const { walls, pitched, box, solid } = b;
    for (const p of [house, side, bay]) walls({ ...p, eave: 7.18, ...red });
    const roof = { eave: 7.32, cover, roof: pewter, ...red };
    b.clippedHip({ ...roof, x: -0.94, z: 2.93, width: 9.3, depth: 12.21, peak: house.height }, 4.1, 6.8);
    pitched({ ...bay, z: 7.45, depth: 3.32, ...roof, peak: bay.height, joinedRear: true });
    walls({ ...back, tint: trim, eave: 3.7 });
    pitched({ ...back, eave: 3.7, peak: back.height, tint: trim, cover, roof: pewter, hip: 2.12 });
    for (const z of [-8.2, -5.32]) b.sash(-6.12, 1.29, z, 1.19, 1.75, -right);
    const dormer = { x: -3.71, z: 0.78, width: 2.25, depth: 1.71, eave: 8.83,
        base: { storey: 7.52 }, tint: trim };
    walls(dormer);
    pitched({ ...dormer, across: true, peak: 9.59, cover, roof: pewter, overhang: 0.15 });
    b.sash(-4.84, 7.75, 0.78, 0.88, 1.06, -right);
    for (const y of [1.42, 4.63]) {
        arch(b, -5.59, y, -0.39, 0.92, 1.88, -right, buff);
        arch(b, -3.61, y, 6.01, 0.9, 1.81, -right, buff);
        arch(b, -1.19, y, 7.01, 0.84, 1.88, 0, buff);
        for (const x of [0.78, 2.61]) arch(b, x, y, 9.04, 1.08, 1.91, 0, buff);
        for (const z of [-1.14, 2.11, 5.65, 7.99]) arch(b, 3.71, y, z, 0.94, 1.86, right, buff);
    }
    b.sash(bay.x, 7.53, 9.12, 0.9, 1.09);
    box(-3.97, -0.45, 8.04, 3.24, 1.29, 2.02, stone);
    box(-4.59, -0.45, 4.62, 2.03, 1.29, 5.13, stone);
    box(-1.29, -0.45, 8.04, 2.13, 1.29, 2.02, stone);
    for (const [x, z, width, yaw] of [[-4.51, 9.09, 2.15, 0], [-1.07, 9.09, 1.55, 0], [-5.64, 6.54, 5.03, -right]]) {
        const { box, v } = b.frame(x, z, yaw);
        box(0, -0.14, 0, width, 0.92, 0.07, green);
        for (let i = 0.085; i < width + 0.77; i += 0.15) {
            const low = Math.max(0, i - 0.77), high = Math.min(width, i);
            for (const up of [-1, 1]) {
                const end = (s: number) => v(s - width / 2, 0.4 + up * (s - i + 0.385), 0.06);
                solid.beam(end(low), end(high), 0.027, 0.027, trim, 4);
            }
        }
        for (const y of [0, 0.74]) box(0, y, 0.046, width, 0.1, 0.11, trim);
    }
    // Two perpendicular flights meet under the return of the balcony.
    for (const [x, z, turn] of [[-2.67, 9.08, 0], [-5.65, 3.32, -right]]) {
        const step = b.frame(x, z, turn);
        b.steps(x, 0.84, z, 1.52, turn);
        for (const s of [-0.74, 0.74]) {
            step.box(s, 0.83, 0.02, 0.11, 0.93, 0.11, pine);
            step.box(s, 0.04, 1.53, 0.11, 1.02, 0.11, pine);
            solid.beam(step.v(s, 1.71, 0), step.v(s, 0.99, 1.57), 0.069, 0.069, pine, 4);
        }
    }
    b.entrance(-2.67, 0.87, 7.01, trim);
    for (const y of [0.86, 4.07]) b.entrance(-3.61, y, 3.32, trim, -right);
    box(-2.96, 3.82, 8.03, 5.36, 0.23, 2.17, trim);
    box(-4.63, 3.82, 4.58, 2.01, 0.23, 5.06, trim);
    box(-2.97, 7.06, 8.04, 5.54, 0.18, 2.23, trim);
    box(-4.64, 7.06, 4.65, 2.14, 0.18, 4.96, trim);
    b.railing(-2.94, 4.04, 9.02, 5.17, trim);
    b.railing(-5.54, 4.04, 5.59, 6.75, trim, -right);
    for (const [y, top] of [[0.83, 3.71], [4.05, 6.97]]) {
        for (const x of [-5.53, -3.5, -1.82, -0.42]) post(b, x, 9, y, top);
        for (const z of [2.25, 4.38, 6.64]) post(b, -5.54, z, y, top, -right);
        box(-2.96, top, 9.01, 5.37, 0.14, 0.24, trim);
        box(-5.55, top, 5.57, 0.24, 0.14, 6.87, trim);
        for (let i = 0; i < 36; i++) box(-5.57, top - 0.078, 2.31 + i * 0.186, 0.17, 0.095, 0.093, trim);
        for (let i = 0; i < 28; i++) box(-5.49 + i * 0.184, top - 0.078, 9, 0.093, 0.095, 0.17, trim);
    }
}

export function creekHouse(b: Exterior, cover: Faces) {
    const { house, gable, back, veranda } = creekHousePlan;
    const { box, walls, pitched, solid, v } = b;
    walls({ ...house, ...red, eave: 4.48 });
    pitched({ ...house, ...red, across: true, ridgeOffset: 0.43, cover, eave: 4.48, roof: steel, peak: house.height });
    const front = { ...gable, ...red, eave: gable.roofline.eave };
    walls(front);
    pitched({ ...front, z: 2.68, depth: 8.6, ridgeOffset: -0.18, cover, peak: gable.height,
        roof: steel, joinedRear: true });
    walls({ ...back, tint: trim, eave: 3.11 });
    b.canopy(back.x, 3.11, -5.34, 4.28, 2.61, 1.12, steel, Math.PI);
    for (const y of [1.12, 4.84]) {
        arch(b, 4.64, y, -1.64, 0.86, 1.65, right, trim);
        arch(b, -3.59, y, -1.64, 0.86, 1.65, -right, trim);
        arch(b, 1.47, y, 6.98, y > 4 ? 0.87 : 1.61, 1.68, 0, trim);
    }
    for (const z of [2.26, 5.41]) arch(b, 4.65, 1.09, z, 0.78, 1.75, right, trim);
    box(veranda.x, -0.81, veranda.z, veranda.width, 1.48, veranda.depth, stone);
    b.canopy(-1.28, 3.1, veranda.z, 5.61, 2.27, 0.72, steel, -right);
    for (const z of [1.31, 3.68, 6.09]) post(b, -3.24, z, 0.66, 3.02, -right);
    b.entrance(-1.34, 0.71, 4.48, green, -right);
    b.railing(-3.27, 0.66, veranda.z, 4.96, trim, -right);
    b.steps(veranda.x, 0.66, 6.26, 1.85);
    for (const x of [-3.86, 4.93]) solid.beam(v(x, 7.67, -1.73), v(x, 8.17, -1.73), 0.062, 0.017, charcoal);
    solid.beam(v(1.47, 7.63, 7.24), v(1.47, 8.14, 7.24), 0.062, 0.017, charcoal);
}
