import { Color } from 'three';
import { facade, type Building } from './buildings.ts';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';

const black = new Color(0x20272c), brass = new Color(0xb69555);
const oak = new Color(0x905335), pane = new Color(0x38444b);
const pale = new Color(0xd2d0c5), clay = new Color(0x9d4a2e);
const leaf = new Color(0x435625), bloom = new Color(0xb04542);

function lantern(b: Exterior, x: number, y: number, z: number) {
    const { v, box, solid } = b;
    box(x, y, z, 0.119, 0.24, 0.26, black);
    const point = (h: number) => v(x, y + h, z + 0.18);
    b.fixtures.push({ position: point(0), spill: v(x, y, z + 0.72), porch: true });
    solid.beam(point(-0.17), point(0.14), 0.083, 0.127, brass);
    solid.beam(point(0.14), point(0.23), 0.157, 0.033, black);
    solid.beam(point(-0.22), point(-0.16), 0.034, 0.092, black);
}

function planter(b: Exterior, x: number, y: number, z: number) {
    const { v, solid } = b;
    const axis = (d: number) => v(x, y + d, z);
    solid.beam(axis(0), axis(0.34), 0.146, 0.232, clay, 10);
    solid.beam(axis(0.32), axis(0.38), 0.248, 0.248, pale, 10);
    for (let i = 0; i < 13; i++) {
        const a = i * 2.4;
        const d = i < 6 ? 0.27 : 0.14;
        const top = v(x + d * Math.cos(a), y + 0.49 + (i % 5) * 0.059, z + d * Math.sin(a));
        solid.beam(axis(0.28), top, 0.079, 0.057, leaf, 4);
        solid.beam(top, top.clone().addScalar(0.053), 0.082, 0.038, i % 4 ? bloom : trim, 5);
    }
}

export function frontDoor(b: Exterior, x: number, top: number, z: number, colour: Color) {
    b.entrance(x, top, z, colour);
    for (const side of [-1, 1]) {
        b.box(x + 0.71 * side, top, z + 0.04, 0.29, 2.21, 0.16, trim);
        b.box(x + 0.71 * side, top + 0.34, z + 0.14, 0.19, 1.72, 0.04, pane);
        lantern(b, x + 1.04 * side, top + 1.61, z);
    }
    for (const y of [1.32, 1.69]) b.box(x, top + y, z + 0.184, 0.74, 0.037, 0.023, colour);
}

export function pictureWindow(b: Exterior, x: number, z: number, width: number, sill: number, height: number) {
    b.box(x, sill - 0.091, z, width + 0.17, height + 0.2, 0.23, trim);
    b.box(x, sill - 0.172, z + 0.1, width + 0.37, 0.11, 0.29, stone);
    const edge = width / 2;
    for (const side of [-1, 1]) {
        const a = side * (edge - 0.18);
        b.box(x + a, sill - 0.045, z + 0.146, 0.34, height + 0.09, 0.1, pale);
    }
    const paneWidth = (width - 0.12) / 3;
    for (let i = -1; i <= 1; i++) {
        const centre = x + i * (paneWidth + 0.06);
        const p = (d: number, h: number) => b.v(centre + d * paneWidth / 2, sill + h, z + 0.217);
        b.glass.quad(p(-1, 0), p(1, 0), p(1, height), p(-1, height), trim, 1, 1, 0.76);
    }
}

// At the bend the long white upper storey sits on a separate brick base.
// The side entrance has a raised timber landing. The other porches run
// the length of the front wall under a shallow pent roof.
export function twoStorey(h: Building, b: Exterior, paint: Color, roof: Color) {
    const { width, depth, height } = h;
    const { walls, pitched, box, sash, canopy, steps, railing } = b;
    const { door } = facade(h);
    const landing = h.style?.design === 'landing';
    const front = depth / 2, half = width / 2;
    const lower = h.style?.baseWall === 'buff' ? new Color(1.92, 2.21, 1.48) : new Color(2.03, 1.09, 0.78);
    const wing = { x: 0, z: 0, width, depth };
    walls({ ...wing, tint: lower, eave: 3.21, masonry: 'brick' });
    const upper = { ...wing, tint: paint, eave: h.style?.eave ?? 5.81, base: { storey: 3.21 } };
    walls(upper);
    pitched({ ...upper, roof, peak: height, across: true, overhang: 0.46 });
    canopy(0, 2.96, front - 0.08, width + 0.51, 2.19, 0.67, roof);
    box(0, 2.82, front + 1.98, width + 0.34, 0.14, 0.24, pale);
    const centres = landing ? [-0.394, -0.196, 0.071, 0.284, 0.409] : [-0.377, -0.131, 0.124, 0.375];
    for (const [i, factor] of centres.entries()) {
        const x = factor * width;
        const w = landing ? 0.97 : 1.18;
        sash(x, 3.78, front, w, 1.32);
        for (const s of [-1, 1]) {
            if (landing && ((i === 3 && s > 0) || (i === 4 && s < 0))) continue;
            box(x + s * (w / 2 + 0.24), 3.714, front + 0.07, 0.337, 1.45, 0.083, black);
        }
    }
    for (const s of [-1, 1]) {
        for (const z of [-depth * 0.285, depth * 0.203]) {
            if (!landing || s < 0) sash(s * half, 3.61, z, 1.02, 1.21, s * Math.PI / 2);
        }
        for (const y of [1.13, 3.61]) sash(s * width * 0.298, y, -front, 1.44, 1.26, Math.PI);
        box(s * (half - 0.19), 0.17, front + 0.09, 0.112, 2.76, 0.128, trim);
    }
    const top = landing ? 0.79 : 0.55;
    frontDoor(b, door, top, front, black);
    pictureWindow(b, -3.64, front, 3.04, 0.91, 1.77);
    if (landing) {
        for (const x of [1.54, 4.34]) sash(x, 1.91, front, 1.02, 0.81);
        box(door, -0.41, front + 1.06, 2.64, top + 0.41, 2.19, oak);
        railing(door, top, front + 2.11, 2.52, oak);
        railing(door - 1.23, top, front + 1.09, 2.03, oak, Math.PI / 2);
        steps(door + 1.31, top - 0.12, front + 1.31, 1.6, Math.PI / 2);
    } else {
        for (const x of [1.47, 3.73]) sash(x, 1.76, front, 1.04, 0.87);
        box(0, -0.55, front + 0.93, width - 0.31, top + 0.5, 1.91, stone);
        box(0, top - 0.06, front + 0.93, width - 0.19, 0.078, 1.99, pale);
        steps(door, top - 0.12, front + 1.86, 2.61);
        for (const x of [door - 1.61, door + 1.7, half - 0.59]) planter(b, x, top, front + 1.39);
        box(3.43, top + 0.43, front + 0.49, 1.7, 0.093, 0.54, oak);
        for (const x of [2.69, 4.17]) box(x, top, front + 0.49, 0.083, 0.44, 0.48, black);
    }
}

export function portico(h: Building, b: Exterior, roof: Color) {
    const { width, depth, height } = h;
    const { door } = facade(h);
    const { box, steps, pitched, solid, v, sash } = b;
    const z = depth / 2;
    const top = 0.56;
    const widthRoof = 6.96;
    const canopy = { x: door, z: z - 0.48, width: widthRoof, depth: 4.66, eave: 3.06, tint: trim };
    // Carry the ridge into the main hip. Only the forward gable has a rake board.
    pitched({ ...canopy, peak: height - 0.16, roof, joinedRear: true });
    box(door, 2.86, z + 0.96, widthRoof, 0.21, 2, pale);
    box(door, -0.45, z + 0.97, widthRoof, top + 0.45, 2.02, stone);
    box(door, top - 0.048, z + 0.97, widthRoof + 0.15, 0.098, 2.11, pale);
    steps(door, top - 0.12, z + 1.99, 2.77);
    frontDoor(b, door, top + 0.05, z, new Color(0x273e41));
    for (const s of [-1, 1]) {
        const bay = door + 2.19 * s;
        sash(bay, 1.04, z, 1.21, 1.52);
        const post = door + s * 3.08;
        box(post, top, z + 1.64, 0.4, 0.66, 0.41, stone);
        box(post, top + 0.62, z + 1.64, 0.48, 0.09, 0.48, trim);
        solid.beam(v(post, top + 0.69, z + 1.64), v(post, 2.88, z + 1.64), 0.183, 0.128, trim, 8);
        box(post, 2.7, z + 1.64, 0.36, 0.19, 0.37, trim);
        planter(b, door + s * 1.83, top + 0.05, z + 1.58);
        const centre = (door + s * (width / 2 + widthRoof / 2)) / 2;
        pictureWindow(b, centre, z, 2.71, 0.88, 1.74);
    }
    for (let i = 0; i < 6; i++) box(door, 3.42 + i * 0.078, z + 1.9, 0.87 - i * 0.08, 0.045, 0.058, charcoal);
}
