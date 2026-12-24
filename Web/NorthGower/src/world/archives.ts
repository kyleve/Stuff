import { Color, type Texture } from 'three';
import { charcoal, trim, type Exterior } from './exterior.ts';
import { garagePlan, libraryPlan } from './floorPlans.ts';
import { shopFront, signboard } from './shopFront.ts';
import type { Batch } from './tiles.ts';

const burgundy = new Color(0x532823), sage = new Color(0x304c47), iron = new Color(0x28272a);
const wash = new Color(0xe8e3d8), amber = new Color(0xb99862), limestone = new Color(0xd1b784);
const zinc = new Color(0xa6b2b3), ledge = new Color(0x999892);
const sky = new Color(0x637779), white = new Color(0xecebe2);

export function archivesSigns() {
    return {
        garage: signboard("Harrison's Garage", '#682528', '#e8e4d8', 3.07),
        service: signboard('SERVICE', '#f1ece2', '#16316a', 2.72),
        plaque: signboard('TOWNSHIP HALL   1876', '#462d21', '#ddd1af', 6.8),
        name: signboard('NORTH GOWER', '#f8f6eb', '#183659'),
        branch: signboard('LIBRARY   /   BIBLIOTHÈQUE', '#214537', '#f9f7ef', 7.3),
    };
}

type Signs = ReturnType<typeof archivesSigns>;

// A shallow arch of buff brick laid above a recessed wood surround.
function arch(b: Exterior, x: number, z: number, width: number, turn: number, door = false) {
    const { box, v } = b.frame(x, z, turn);
    const { solid, glass } = b;
    const w = width / 2, bottom = door ? 0.27 : 1.24;
    box(0, bottom - 0.08, 0.036, width + 0.21, 4 - bottom, 0.14, burgundy);
    const point = (t: number, lift: number, depth: number) =>
        v(t * (w + 0.1), 3.92 + 0.178 * (1 - t * t) + lift, depth);
    for (let i = 0; i < 11; i++) {
        const a = i * 2 / 11 - 1, c = a + 2 / 11;
        solid.quad(point(a, 0, 0.088), point(c, 0, 0.088), point(c, 0.3, 0.088), point(a, 0.3, 0.088),
            i % 3 === 0 ? amber : limestone);
        solid.quad(v(a * (w + 0.1), 3.87, 0.081), v(c * (w + 0.1), 3.87, 0.081),
            point(c, 0, 0.081), point(a, 0, 0.081), burgundy);
    }
    const glassSill = door ? 3.31 : bottom;
    box(0, glassSill - 0.093, 0.114, width, 3.97 - glassSill, 0.089, wash);
    const edge = w - 0.053;
    glass.quad(v(-edge, glassSill, 0.17), v(edge, glassSill, 0.17), v(edge, 3.824, 0.17),
        v(-edge, 3.824, 0.17), sky);
    const panes = door ? 4 : 3;
    for (let i = 1; i < panes; i++) box(edge * (i * 2 / panes - 1), glassSill, 0.18,
        0.033, 3.841 - glassSill, 0.041, wash);
    if (door) {
        for (const s of [-1, 1]) {
            const x = s * (w / 2 + 0.008);
            box(x, bottom, 0.112, w - 0.033, 2.98, 0.12, sage);
            for (const y of [0.47, 1.86]) {
                box(x, y, 0.173, w - 0.22, 1.17, 0.05, iron);
                box(x, y + 0.035, 0.194, w - 0.276, 1.1, 0.026, sage);
            }
        }
        box(0.08, 1.39, 0.2, 0.058, 0.32, 0.07, limestone);
        return;
    }
    for (let i = 1; i < 4; i++) box(0, bottom + i * 0.64, 0.182, width, i === 2 ? 0.083 : 0.037, 0.054, wash);
    box(0, bottom - 0.13, 0.15, width + 0.42, 0.12, 0.29, burgundy);
    for (const s of [-1, 1]) {
        const side = s * (w + 0.35);
        box(side, 1.18, 0.109, 0.55, 2.79, 0.14, sage);
        for (const y of [1.31, 2.61]) box(side, y, 0.172, 0.4, 1.113, 0.039, new Color(0x3b564f));
    }
}

function cupola(b: Exterior) {
    const { box, solid, v } = b;
    const x = -0.25, z = 0.21;
    const axis = (y: number) => v(x, y, z);
    box(x, 6.98, z, 3.39, 2.11, 3.39, zinc);
    box(x, 9.04, z, 3.54, 0.14, 3.54, white);
    solid.beam(axis(9.16), axis(11.23), 1.37, 1.37, white, 8);
    const face = 1.37 * Math.cos(Math.PI / 8);
    for (let j = 0; j < 8; j++) {
        const angle = Math.PI / 8 + j * Math.PI / 4;
        const { box, v } = b.frame(x, z, angle);
        box(0, 9.47, face, 0.51, 1.12, 0.051, sky);
        for (let i = 0; i < 8; i++) {
            const p = (a: number) => v(0.26 * Math.cos(a), 10.58 + 0.32 * Math.sin(a), face + 0.031);
            const centre = v(0, 10.58, face + 0.031);
            solid.quad(centre, p(i * Math.PI / 8), p((i + 1) * Math.PI / 8), centre, sky);
            box(0, 9.47 + 0.141 * i, face + 0.046, 0.51, 0.047, 0.055, ledge);
        }
        for (const side of [-1, 1]) box(side * 0.458, 9.21, face, 0.093, 1.93, 0.093, trim);
    }
    solid.beam(axis(11.12), axis(11.31), 1.51, 1.6, trim, 8);
    solid.beam(axis(11.31), axis(11.59), 1.6, 1.41, zinc, 8);
    solid.beam(axis(11.59), axis(11.89), 1.41, 0.94, zinc, 8);
    solid.beam(axis(11.89), axis(12.12), 0.94, 0.04, trim, 8);
    solid.beam(axis(12.01), axis(12.93), 0.065, 0.021, zinc, 6);
}

export function townHall(b: Exterior, batch: Batch, signs: Signs) {
    const { walls, box, pitched, solid, v } = b;
    const hall = { x: 0, z: 0, width: 10.9, depth: 16.8, eave: 5.31, tint: new Color(1.43, 0.84, 0.78), masonry: 'brick' as const };
    walls({ ...hall, base: { foundation: 0.19 } });
    pitched({ ...hall, peak: 8.71, roof: zinc, cover: solid, hip: 5.31, overhang: 0.48 });
    for (const [y, h, out, colour] of [
        [3.53, 0.096, 0.06, limestone], [4.86, 0.21, 0.14, wash], [5.05, 0.135, 0.28, ledge], [5.17, 0.129, 0.51, trim],
    ] as const) box(0, y, 0, hall.width + 2 * out, h, hall.depth + 2 * out, colour);
    for (const s of [-1, 1]) {
        arch(b, 3.19 * s, 8.4, 1.23, 0);
        for (const z of [-8.4, 8.4]) for (let i = 0; i < 15; i++) {
            const w = i % 2 === 0 ? 0.46 : 0.24;
            box(s * (5.48 - w / 2), 0.22 + 0.31 * i, z - Math.sign(z) * (w / 2 - 0.03), w, 0.28, w, amber);
        }
    }
    for (const z of [-5.73, -2.03, 1.72, 5.47]) arch(b, 5.45, z, 1.14, Math.PI / 2);
    arch(b, 0, 8.4, 1.73, 0, true);
    batch.surface(signs.plaque).quad(v(-0.97, 4.44, 8.51), v(0.97, 4.44, 8.51),
        v(0.97, 4.78, 8.51), v(-0.97, 4.78, 8.51), trim);
    solid.beam(v(0, 4.89, 8.4), v(0, 5.08, 8.99), 0.038, 0.034, iron);
    solid.beam(v(0, 5.08, 8.99), v(0, 4.74, 9.25), 0.034, 0.028, iron);
    solid.beam(v(0, 4.72, 9.25), v(0, 4.49, 9.25), 0.066, 0.292, charcoal, 12);
    box(0, -0.63, 9.34, 2.58, 0.91, 1.93, ledge);
    b.steps(0, 0.14, 10.29, 2.53);
    cupola(b);
}

export function library(b: Exterior, batch: Batch, signs: Signs) {
    const { v, box, solid, glass } = b;
    const red = new Color(0x934037), grout = new Color(0x803732), teal = new Color(0x235049);
    const amber = new Color(0xedac27), navy = new Color(0x1b354f);
    const { main, entrance } = libraryPlan;
    const z = main.z + main.depth / 2;
    box(main.x, -0.92, main.z, main.width, main.height + 0.92, main.depth, red);
    for (let i = 0; i < 20; i++) box(main.x, 0.23 * i, z, main.width, 0.016, 0.025, grout);
    box(main.x, 4.97, main.z, main.width + 0.23, 0.17, main.depth + 0.21, white);
    box(entrance.x, -0.69, entrance.z, entrance.width, entrance.height + 0.69, entrance.depth, wash);
    box(entrance.x, 4.25, entrance.z + 0.72, entrance.width, 0.48, entrance.depth + 1.49, white);

    // Recess the doors behind the return wall. The hatching outside
    // continues along the same side of the neighbouring parking bays.
    const entry = entrance.z + entrance.depth / 2;
    shopFront(b, entrance.x, entry, 2.8, 0.06, 2.91, 3, white, true);
    for (const s of [-1, 1]) {
        const x = entrance.x + s * 0.94;
        box(x, 0.018, entry + 0.224, 0.93, 1.03, 0.09, white);
        box(x, 1.5, entry + 0.224, 0.91, 0.067, 0.057, white);
    }
    box(entrance.x, 0.93, entry + 0.209, 0.94, 0.09, 0.044, white);
    box(entrance.x, 2.99, entry, 2.64, 1.11, 0.4, navy);
    batch.surface(signs.branch).quad(v(-4.99, 3.54, entry + 0.211), v(-2.48, 3.54, entry + 0.211),
        v(-2.48, 4, entry + 0.211), v(-4.99, 4, entry + 0.211), white);
    batch.surface(signs.name).quad(v(-5, 3.04, entry + 0.211), v(-2.48, 3.04, entry + 0.211),
        v(-2.48, 3.55, entry + 0.211), v(-5, 3.55, entry + 0.211), white);
    for (const x of [0.27, 4.79]) {
        const w = 3.89;
        box(x, 1.18, z + 0.04, w, 1.96, 0.22, trim);
        for (let i = 0; i < 4; i++) {
            const a = x - w / 2 + 0.09 + 0.945 * i;
            glass.quad(v(a, 1.32, z + 0.163), v(a + 0.876, 1.32, z + 0.163),
                v(a + 0.876, 2.98, z + 0.163), v(a, 2.98, z + 0.163), white);
        }
        for (const y of [1.73, 2.54]) box(x, y, z + 0.185, w, 0.036, 0.041, white);
        for (let i = -3; i <= 3; i++) box(x + 0.4725 * i, 1.31, z + 0.185, 0.037, 1.74, 0.041, white);
        box(x, 0.91, z + 0.17, 2.34, 0.29, 0.36, teal);
        for (let i = 0; i < 39; i++) {
            const a = x - 1.996 + i * 3.992 / 39, c = a + 3.992 / 39;
            const tint = i % 2 ? white : teal;
            solid.quad(v(a, 3.97, z), v(c, 3.97, z), v(c, 2.94, z + 0.96), v(a, 2.94, z + 0.96), tint);
            solid.quad(v(a, 2.94, z + 0.96), v(c, 2.94, z + 0.96), v(c, 2.72, z + 0.96), v(a, 2.72, z + 0.96), tint);
        }
        for (const s of [-1, 1]) {
            const a = x + 1.992 * s;
            solid.quad(v(a, 3.97, z), v(a, 2.94, z + 0.95), v(a, 2.94, z), v(a, 3.97, z), teal);
        }
    }
    for (const x of [-1.81, -0.34, 0.89, 2.23, 2.71, 4.07, 5.4, 6.8]) {
        solid.beam(v(x, -0.39, z + 0.38), v(x, 1.02, z + 0.38), 0.075, 0.072, amber, 8);
        solid.beam(v(x, 1.015, z + 0.38), v(x, 1.071, z + 0.38), 0.076, 0.009, amber, 8);
    }
    box(2.5, 4.06, z, 0.19, 0.31, 0.38, charcoal);
    box(2.5, 4.08, z + 0.16, 0.158, 0.16, 0.14, white);
}

export function oldGarage(b: Exterior, batch: Batch, signs: Signs, metal: Texture) {
    const { box, v, sash, frame } = b;
    const { shop, bay, sign } = garagePlan;
    const cover = batch.surface(metal);
    const tin = new Color(0x8996a4);
    for (const wing of [shop, bay]) {
        const eave = wing === shop ? 2.94 : 3.62;
        b.sheetWalls(wing, eave, tin, cover);
        b.pitched({ ...wing, eave, peak: wing.height, cover, tint: tin, roof: zinc, overhang: 0.25 });
    }
    for (const z of [-11.07, -6.48, 0.86, 5.37, 9.16]) sash(4.48, 1.02, z, 1.03, 1.64, Math.PI / 2);
    box(-0.55, 2.57, 12.95, 10.48, 0.27, 1.49, iron);
    box(-0.55, 2.65, 13.66, 10.49, 0.12, 0.14, white);
    box(-0.55, 2.69, 12.98, 10.21, 2.34, 0.32, zinc);
    cover.quad(v(-5.64, 2.79, 13.15), v(4.54, 2.79, 13.15), v(4.54, 5.01, 13.15),
        v(-5.64, 5.01, 13.15), tin, 3.9, 0.49);
    box(-0.55, 4.99, 12.99, 10.46, 0.15, 0.54, wash);
    shopFront(b, -3.99, 12.63, 1.94, 0.86, 2.26, 2, zinc);
    b.entrance(-1.85, 0.12, 12.65, trim);
    box(1.35, 0, 12.66, 3.84, 2.57, 0.17, iron);
    for (let i = 0; i < 5; i++) box(1.35, 0.04 + i * 0.49, 12.74, 3.61, 0.47, 0.086, wash);
    shopFront(b, 1.35, 12.73, 3.03, 1.21, 1.74, 3, zinc);
    const fascia = batch.surface(signs.garage);
    fascia.quad(v(-2.07, 3.03, 13.18), v(1.64, 3.03, 13.18), v(1.64, 4.74, 13.18), v(-2.07, 4.74, 13.18), trim);
    batch.surface(signs.service).quad(v(1.79, 3.04, 13.18), v(4.13, 3.04, 13.18),
        v(4.13, 4.7, 13.18), v(1.79, 4.7, 13.18), trim);

    const post = frame(sign.x, sign.z, Math.PI / 2);
    post.box(0, -0.59, 0, sign.depth, sign.height + 0.59, sign.width, zinc);
    post.box(-0.86, 5.09, 0, 2.09, 0.16, 0.21, zinc);
    post.box(-1, 2.59, 0, 1.63, 2.27, 0.23, iron);
    for (const side of [-1, 1]) {
        const { v } = frame(sign.x, sign.z + 1, side * Math.PI / 2);
        fascia.quad(v(-0.77, 2.65, 0.127), v(0.77, 2.65, 0.127), v(0.77, 3.69, 0.127), v(-0.77, 3.69, 0.127), trim);
        batch.surface(signs.service).quad(v(-0.77, 3.73, 0.127), v(0.77, 3.73, 0.127),
            v(0.77, 4.81, 0.127), v(-0.77, 4.81, 0.127), trim);
    }
}
