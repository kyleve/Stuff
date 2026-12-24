import { Color, RepeatWrapping, Vector3, type Texture } from 'three';
import type { Elevation } from './elevation.ts';
import { buildingFrame } from './geometry.ts';
import { climbers, fencing, goals, hoops, playShed } from './schoolSite.ts';
import { mix } from './roads.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const iron = new Color(0x687375), zinc = new Color(0x9a9c93), white = new Color(0xeeeae1);
const primary = new Color(0x18539c), sand = new Color(0xcfa96c), red = new Color(0xb43a30);

export function chainLink() {
    const ctx = canvas(128, 128);
    ctx.strokeStyle = 'white';
    ctx.lineWidth = 4.2;
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.lineTo(128, 128);
    ctx.moveTo(128, 0);
    ctx.lineTo(0, 128);
    ctx.stroke();
    const wire = canvasMap(ctx);
    wire.wrapS = wire.wrapT = RepeatWrapping;
    return wire;
}

export function schoolyard(batch: Batch, elevation: Elevation, wire: Texture) {
    const solid = batch.surface();
    const mesh = batch.surface(wire, true);
    const frame = (p: { x: number; z: number; yaw: number }) => buildingFrame(p, elevation(p), solid);
    for (const { a, b, depth, height } of fencing) {
        const steps = Math.ceil(depth / 2.84);
        const point = (i: number) => {
            const p = mix(a, b, i / steps);
            return new Vector3(p.x, elevation(p), p.z);
        };
        let last = point(0);
        for (let i = 1; i <= steps; i++) {
            const end = point(i);
            const c = end.clone(), d = last.clone();
            c.y += height;
            d.y += height;
            mesh.quad(last, end, c, d, iron, depth / steps * 6.5, height * 6.5);
            solid.beam(last, d, 0.036, 0.036, iron);
            solid.beam(d, c, 0.031, 0.031, zinc);
            if (i === steps) solid.beam(end, c, 0.036, 0.036, iron);
            last = end;
        }
    }
    for (const goal of goals) {
        const { v } = frame(goal);
        const w = goal.width / 2, h = goal.height;
        solid.beam(v(-w, h, 0), v(w, h, 0), 0.058, 0.058, white);
        for (const x of [-w, w]) {
            solid.beam(v(x, -0.28, 0), v(x, h, 0), 0.059, 0.059, white);
            solid.beam(v(x, h, 0), v(x, 0, -1.26), 0.033, 0.033, zinc);
        }
        mesh.quad(v(-w, 0, -1.26), v(w, 0, -1.26), v(w, h, 0), v(-w, h, 0), white, 18, 9);
    }

    const shed = frame(playShed);
    shed.box(0, -0.28, 0, playShed.width, 2.8, playShed.depth, new Color(0xb2a78c));
    shed.box(0, 2.47, 0, 3.39, 0.24, 3.34, iron);
    shed.box(0.38, -0.28, 1.54, 1.4, 2.51, 0.09, zinc);
    for (const [i, p] of hoops.entries()) {
        const { box, v } = frame({ ...p, yaw: i ? -1.14 : 2.25 });
        solid.beam(v(0, -0.13, 0), v(0, 3.72, 0), 0.078, 0.067, iron);
        box(0, 2.75, 0.16, 1.78, 1.14, 0.12, white);
        const ring = (i: number) => v(Math.cos(i) * 0.23, 3.02, 0.5 + Math.sin(i) * 0.23);
        for (let j = 0; j < 12; j++) {
            solid.beam(ring(j * Math.PI / 6), ring((j + 1) * Math.PI / 6), 0.021, 0.021, red, 4);
        }
    }

    for (const tower of climbers) {
        const { v, box } = frame(tower);
        for (const x of [-2, 1.8]) {
            for (const dx of [-0.73, 0.73]) for (const z of [-0.72, 0.72]) {
                solid.beam(v(x + dx, -0.55, z), v(x + dx, 2.81, z), 0.083, 0.083, primary);
            }
            box(x, 1.46, 0, 1.59, 0.16, 1.6, sand);
            box(x, 1.61, -0.71, 1.44, 0.88, 0.08, sand);
            const peak = v(x, 3.42, 0);
            for (const side of [-1, 1]) {
                const d = 0.98 * side;
                solid.quad(v(-d + x, 2.78, d), v(d + x, 2.78, d), peak, peak, primary);
                solid.quad(v(d + x, 2.78, -d), v(d + x, 2.78, d), peak, peak, primary);
            }
        }
        box(-0.1, 1.47, 0, 2.36, 0.14, 1.24, sand);
        for (const z of [-0.6, 0.6]) {
            box(-0.1, 2.31, z, 2.4, 0.076, 0.076, primary);
            for (let i = 0; i < 10; i++) box(-1.15 + i * 0.23, 1.61, z, 0.047, 0.71, 0.046, iron);
        }
        for (let i = 0; i < 7; i++) box(-2, 1.37 - 0.21 * i, 0.85 + i * 0.19, 1.12, 0.11, 0.27, sand);
        const slide = (t: number, side: number) => v(1.8 + side * 0.53, 0.24 + 1.38 * (1 - t * t * (3 - 2 * t)), 0.7 + 2.49 * t);
        for (let i = 0; i < 8; i++) {
            const a = i / 8, b = (i + 1) / 8;
            solid.quad(slide(a, -1), slide(a, 1), slide(b, 1), slide(b, -1), primary);
            for (const side of [-1, 1]) solid.beam(slide(a, side), slide(b, side), 0.116, 0.116, primary);
        }
    }
}
