import { Color, Vector3 } from 'three';
import { buildingFrame } from './geometry.ts';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';
import type { Elevation } from './elevation.ts';
import { plaza, plazaLamp, plazaLot } from './parking.ts';
import { mix, type Point } from './roads.ts';
import { shopFront, signboard } from './shopFront.ts';
import type { Batch } from './tiles.ts';

const brick = new Color(1.32, 0.84, 0.72), eaves = new Color(0x383438);
const base = new Color(0x855449);
const steel = new Color(0xa9a7a1), chalk = new Color(0xecebe7), tin = new Color(0x605e61);

export function plazaSigns() {
    return [
        signboard('PIZZA', '#fdf2d6', '#92271c'),
        signboard('PHARMACY', '#245d65', '#f1f4ec'),
        signboard('DENTAL', '#f1f6fa', '#275977'),
        signboard('NORTH GOWER', '#21242a', '#efebdf'),
    ];
}

function forecourt(batch: Batch, ground: Elevation) {
    const solid = batch.surface();
    const { box } = buildingFrame({ ...plazaLamp, yaw: plaza.yaw }, ground(plazaLamp), solid);
    box(0, -0.14, 0, 0.47, 0.64, 0.47, stone);
    box(0, 0.46, 0, 0.14, 6.8, 0.14, charcoal);
    box(0, 7, -0.34, 0.48, 0.33, 0.76, eaves);
    box(0, 6.96, -0.38, 0.42, 0.06, 0.59, trim);
    box(0, -0.27, -1.82, 1.56, 1.46, 1.09, steel);
    box(0, 1.16, -1.82, 1.64, 0.087, 1.17, chalk);
    for (const side of [-1, 1]) box(side * 0.33, 0.54, -1.26, 0.048, 0.26, 0.045, eaves);

    const at = (p: Point) => new Vector3(p.x, ground(p) + 0.086, p.z);
    for (const ring of plazaLot.islands) {
        for (let i = 0; i < ring.length; i++) {
            const a = ring[i], b = ring[(i + 1) % ring.length];
            let previous = at(a);
            // A joint every metre keeps both sides of a kerb on grade.
            const count = Math.ceil(previous.distanceTo(at(b)));
            for (let j = 1; j <= count; j++) {
                const end = at(mix(a, b, j / count));
                solid.beam(previous, end, 0.139, 0.139, steel, 6);
                previous = end;
            }
        }
    }
}

export function shops(b: Exterior, batch: Batch, ground: Elevation, signs: ReturnType<typeof plazaSigns>) {
    const { walls, pitched, v, box, solid } = b;
    const wall = { x: -0.52, z: -0.94, width: 52.62, depth: 14.32, eave: 3.15, tint: brick, masonry: 'brick' as const };
    walls({ ...wall, base: { foundation: 0.24 } });
    pitched({ ...wall, roof: tin, peak: 6.1, across: true, overhang: 0.42, hip: 5.42 });
    box(-0.52, -0.74, 7.46, 52.87, 0.896, 2.81, stone);
    box(-0.52, 0.14, 7.46, 52.94, 0.069, 2.84, steel);
    for (let i = -8; i <= 8; i++) box(i * 2.96, 0.207, 7.71, 0.033, 0.007, 2.34, steel);
    box(-0.52, 2.94, 6.64, 52.95, 0.21, 0.12, eaves);

    // The projecting porticoes occur in pairs of retail units. The
    // shallow gables meet the long roof above the shopfronts.
    for (const [i, x] of [-20.1, -7.15, 5.8, 18.85].entries()) {
        for (const side of [-1, 1]) {
            shopFront(b, x + side * 1.33, 6.22, 2.18, 0.21, 2.82, 2, steel, true);
            for (const dx of [3.22, 3.58]) {
                const post = x + dx * side;
                box(post, 0.19, 7.57, 0.291, 0.79, 0.31, base);
                box(post, 0.95, 7.57, 0.31, 0.074, 0.35, chalk);
                box(post, 1, 7.57, 0.209, 2.13, 0.22, trim);
            }
            solid.beam(v(x + side * 4.05, 3.085, 8.03), v(x, 4.66, 8.03), 0.135, 0.135, eaves, 4);
        }
        const cover = { x, z: 5.05, width: 7.65, depth: 5.37, tint: chalk, eave: 3.1 };
        pitched({ ...cover, peak: 4.7, roof: tin, joinedRear: true, overhang: 0.26 });
        box(x, 2.9, 6.97, 7.69, 0.21, 1.67, eaves);
        box(x, 3.05, 7.79, 4.8, 0.77, 0.14, charcoal);
        batch.surface(signs[i]).quad(v(x - 2.32, 3.09, 7.87), v(x + 2.32, 3.09, 7.87),
            v(x + 2.32, 3.78, 7.87), v(x - 2.32, 3.78, 7.87), trim);
    }
    for (const x of [-25.28, -13.64, -0.69, 12.32, 24.2]) {
        const width = Math.abs(x) > 21 ? 2.17 : 3.76;
        shopFront(b, x, 6.22, width, 0.78, 2.76, 2, steel);
        box(x, 0.64, 6.3, width + 0.34, 0.14, 0.33, chalk);
    }
    forecourt(batch, ground);
}
