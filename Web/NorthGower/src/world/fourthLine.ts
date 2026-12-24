import { Color } from 'three';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';

const brick = new Color(1.67, 1.06, 0.79);
const buff = new Color(1.05, 0.98, 0.88);
const boards = new Color(0xcacbc7);
const iron = new Color(0x414044);
const slate = new Color(0x727175);
const brown = new Color(0x8a7164);
const grey = new Color(0x86847e);
const left = -Math.PI / 2, right = Math.PI / 2;

// The brick corner turns its short wall towards Roger Stevens. A glazed
// porch fills the recess beneath the balcony facing Fourth Line.
function balconyHouse(b: Exterior) {
    const { box, walls, pitched, sash, entrance, steps, railing, canopy, v, solid } = b;
    const main = { x: 0, z: 1.79, width: 9.56, depth: 8.48, eave: 6.74, tint: brick, masonry: 'brick' as const };
    const bay = { ...main, x: 2.58, z: 5.69, width: 4.46, depth: 3.9, eave: 6.88 };
    const rear = { x: -0.61, z: -5.07, width: 5.32, depth: 5.19, eave: 3.61, tint: boards };
    walls(main);
    pitched({ ...main, peak: 9.39, roof: slate, hip: 3.63 });
    walls(bay);
    pitched({ ...bay, peak: 8.65, roof: slate, tint: trim, masonry: undefined, joinedRear: true });
    walls(rear);
    pitched({ ...rear, peak: 5.24, roof: brown });
    sash(2.05, 1.06, -5.03, 1.29, 1.27, right);
    for (const y of [1.02, 4.22]) {
        for (const z of [-0.54, 2.03]) sash(4.78, y, z, 0.89, 1.8, right);
        sash(4.81, y, 6.19, 0.89, 1.8, right);
        for (const z of [-0.66, 2.62]) sash(-4.78, y, z, 1, 1.58, left);
    }
    for (const x of [1.23, 3.51]) {
        for (const side of [-1, 1]) {
            solid.beam(v(x, 3.17, 7.71), v(x + side * 0.83, 3.02, 7.71), 0.095, 0.092, brick, 4);
        }
    }
    sash(2.65, 4.42, 7.64, 1.44, 1.88);
    sash(3.51, 0.77, 7.64, 1.5, 2.03);
    entrance(1.23, 0.29, 7.64, trim);
    steps(1.23, 0.26, 7.66, 1.33);
    box(1.23, 2.59, 7.71, 1.03, 0.28, 0.11, iron);
    box(2.58, 6.7, 7.71, 4.66, 0.21, 0.29, trim);
    for (let i = 0; i < 5; i++) box(2.58, 7.22 + i * 0.075, 7.69, 0.38, 0.034, 0.059, grey);

    const porch = { x: -2.22, z: 6.81, width: 5.06, depth: 1.59, eave: 3.04, tint: trim };
    walls(porch);
    for (const x of [-4.08, -2.81, -1.54]) sash(x, 1.06, 7.61, 1.08, 1.56);
    sash(-4.75, 1.06, 6.83, 1.17, 1.56, left);
    entrance(-0.38, 0.45, 7.61, trim);
    steps(-0.38, 0.43, 7.64, 1.25);
    canopy(-2.21, 3.07, 7.04, 5.24, 0.77, 0.41, grey);
    box(-2.23, 3.18, 6.58, 5.09, 0.18, 1.18, stone);
    entrance(-3.11, 3.36, 6.03, boards);
    sash(-0.61, 4.1, 6.03, 0.96, 1.85);
    railing(-2.22, 3.36, 7.11, 4.92, trim);
    railing(-4.68, 3.36, 6.57, 1.08, trim, left);
    for (const x of [-4.65, -2.32, 0.21]) box(x, 3.36, 7.1, 0.128, 3.32, 0.128, trim);
    canopy(-2.19, 6.64, 5.99, 5.28, 1.45, 0.32, slate);
}

function gabledCottage(b: Exterior) {
    const { walls, pitched, sash, entrance, box, steps, v, solid } = b;
    const body = { x: 0.35, z: -1.23, width: 7.65, depth: 10.38, eave: 5.37, tint: boards };
    walls(body);
    pitched({ ...body, peak: 8.4, roof: brown });
    for (const x of [-1.51, 1.99]) sash(x, 3.53, 3.96, 1.07, 1.52);
    sash(-1.51, 1.26, 3.96, 1.18, 1.56);
    for (const z of [-4.47, 1.95]) {
        sash(4.175, 1.51, z, 0.9, 1.37, right);
        sash(-3.475, 1.51, z, 0.9, 1.37, left);
    }
    entrance(1.97, 0.92, 3.96, trim);
    box(1.97, -0.45, 4.67, 2.09, 1.37, 1.49, stone);
    steps(1.97, 0.9, 5.4, 1.99);
    const porch = { x: 1.97, z: 4.68, width: 2.16, depth: 1.56, eave: 3.22, tint: trim };
    pitched({ ...porch, peak: 4.03, roof: slate });
    for (const x of [1.06, 2.88]) {
        box(x, 0.9, 5.28, 0.128, 2.32, 0.13, trim);
        box(x, -0.2, 6.95, 0.11, 1.19, 0.11, iron);
        solid.beam(v(x, 1.86, 5.28), v(x, 0.97, 6.95), 0.059, 0.059, iron);
    }
}

// One survey rectangle covers a flat stone-fronted hall, a narrower gable
// and a low extension behind it. The flat roof ends at the party wall.
function stoneHall(b: Exterior) {
    const { walls, box, pitched, entrance, sash, steps } = b;
    walls({ x: -5.14, z: 2.07, width: 11.75, depth: 13.92, eave: 6.48, tint: buff, masonry: 'limestone' });
    box(-5.14, 6.47, 2.07, 12.04, 0.22, 14.25, iron);
    box(-2.07, 6.59, -2.01, 1.21, 2.92, 1.23, grey);
    box(-2.07, 9.47, -2.01, 1.46, 0.17, 1.46, charcoal);
    for (const x of [-8.53, -3.03]) {
        box(x, 0.19, 9.066, 2.65, 6.25, 0.145, grey);
        for (const offset of [-0.61, 0.61]) sash(x + offset, 4.06, 9.15, 0.97, 1.44, 0, iron);
        if (x < -5) {
            for (const offset of [-0.61, 0.61]) sash(x + offset, 0.92, 9.15, 0.97, 1.53, 0, iron);
        } else {
            entrance(x, 0.15, 9.14, iron);
            steps(x, 0.14, 9.21, 1.65);
        }
    }
    for (const z of [-2.4, 2.12, 6.38]) for (const y of [0.92, 4.06]) sash(-11.015, y, z, 1.25, 1.46, left, iron);
    const wing = { x: 4.91, z: 3.12, width: 8.3, depth: 12.69, eave: 5.6, tint: grey };
    walls(wing);
    pitched({ ...wing, peak: 8.67, roof: slate });
    for (const x of [3.31, 6.54]) sash(x, 3.82, 9.47, 1.38, 1.18, 0, charcoal);
    sash(3.31, 1.05, 9.47, 1.46, 1.24, 0, charcoal);
    entrance(6.54, 0.3, 9.47, charcoal);
    steps(6.54, 0.28, 9.5, 1.51);
    for (const z of [0, 5.72]) for (const y of [1.11, 3.96]) sash(9.06, y, z, 1.37, 1.2, right);
    const dormer = { x: 7.4, z: 3.12, width: 3.6, depth: 2.34, eave: 6.95, tint: grey, base: { storey: 5.57 } };
    walls(dormer);
    pitched({ ...dormer, peak: 7.94, across: true, roof: slate, joinedRear: true });
    sash(9.2, 5.74, 3.12, 1.04, 1.07, right, iron);
    const rear = { x: 4.98, z: -6.33, width: 8.02, depth: 6.36, eave: 3.37, tint: boards };
    walls(rear);
    pitched({ ...rear, peak: 4.79, roof: slate, across: true });
}

// On the opposite side of the road the porch wraps the gable. The outer
// posts follow the long side as well as the short street-facing edge.
function wrapPorch(b: Exterior) {
    const { walls, pitched, box, sash, entrance, canopy, railing, steps } = b;
    const main = { x: 0.61, z: 6.59, width: 10.16, depth: 9.28, eave: 5.36, tint: new Color(0xb4a99b) };
    walls(main);
    pitched({ ...main, peak: 8.24, roof: charcoal, across: true });
    const rear = { x: -2.14, z: -5.57, width: 6.51, depth: 15.47, eave: 3.17, tint: boards };
    walls(rear);
    pitched({ ...rear, peak: 5.28, roof: slate });
    for (const x of [-2.96, 0.55, 3.98]) {
        sash(x, 3.69, 11.23, 1.04, 1.36);
        if (x === 0.55) entrance(x, 0.58, 11.23, iron);
        else sash(x, 0.97, 11.23, 1.29, 1.46);
    }
    for (const side of [left, right]) {
        const x = side === left ? -4.47 : 5.69;
        for (const z of [3.44, 6.59, 9.76]) {
            sash(x, 1.12, z, 1.12, 1.32, side);
            sash(x, 3.73, z, 1.07, 1.44, side);
        }
        sash(x, 5.92, 6.59, 0.72, 1.16, side);
    }
    for (const z of [-2.79, -6.76, -10.91]) sash(1.115, 1.02, z, 1.26, 1.46, right);
    canopy(0.61, 2.91, 11.16, 10.16, 2.68, 0.62, slate);
    box(0.32, -0.74, 12.32, 13.46, 1.32, 2.27, grey);
    for (const s of [-1, 1]) {
        const x = s > 0 ? 5.69 : -4.47;
        const d = s > 0 ? 1.48 : 2.01;
        canopy(x, 2.91, 6.2, 10.02, d, 0.62, slate, s * right);
        // Two triangles meet along the hip above each corner post.
        const corner = b.v(x, 3.53, 11.17);
        const outer = b.v(x + s * d, 2.91, 13.84);
        const side = b.v(x + s * d, 2.91, 11.21);
        const front = b.v(x, 2.91, 13.84);
        b.tiles.quad(side, outer, corner, corner, slate);
        b.tiles.quad(outer, front, corner, corner, slate);
        box(x + s * d, 2.77, 12.5, 0.13, 0.16, 2.7, trim);
        box(x + s * d / 2, 2.77, 13.84, d, 0.16, 0.13, trim);
        box(x + s * d / 2, -0.74, 7.22, d, 1.32, 12.41, grey);
        for (const z of [1.31, 4.35, 7.34, 10.26]) {
            box(x + s * (d - 0.27), 0.57, z, 0.14, 2.41, 0.14, trim);
            railing(x + s * (d - 0.27), 0.58, z + 1.51, 2.98, trim, right);
        }
    }
    steps(0.54, 0.55, 13.41, 1.91);
    for (const x of [-6.21, -3.36, -0.46, 1.55, 4.23, 6.9]) box(x, 0.57, 13.3, 0.167, 2.4, 0.167, trim);
    for (const x of [-3.33, 4.22]) railing(x, 0.58, 13.3, 5.34, trim);
}

function brickAnnex(b: Exterior) {
    const { walls, pitched, sash } = b;
    const main = { x: 0, z: 0, width: 7.38, depth: 13.62, eave: 5.95, tint: brick, masonry: 'brick' as const };
    walls(main);
    pitched({ ...main, peak: 7.79, roof: grey, across: true, masonry: undefined, tint: boards });
    for (const s of [-1, 1]) for (const z of [-4.33, 4.86]) {
        for (const y of [0.92, 3.92]) sash(3.69 * s, y, z, 0.86, 1.57, s * right);
    }
    for (const x of [-2.01, 1.92]) for (const y of [0.92, 3.92]) sash(x, y, 6.81, 0.94, 1.47);
}

function galleryHouse(b: Exterior) {
    const { walls, pitched, sash, entrance, box } = b;
    const main = { x: 0, z: 0, width: 9.4, depth: 12.71, eave: 5.97, tint: brick, masonry: 'brick' as const };
    walls(main);
    pitched({ ...main, peak: 7.71, across: true, roof: grey });
    for (const s of [-1, 1]) {
        for (const z of [-4.58, 3.81]) for (const y of [0.97, 3.87]) sash(4.7 * s, y, z, 0.94, 1.52, s * right);
        box(4.7 * s, 5.94, 0, 0.24, 0.18, 12.77, trim);
    }
    for (const x of [-3.23, 0, 3.23]) sash(x, 3.88, 6.36, 1.03, 1.49);
    entrance(0, 0.41, 6.36, trim);
}

function gallery(b: Exterior) {
    const { walls, pitched, sash, entrance, steps, box, canopy } = b;
    const body = { x: 0, z: 0, width: 9.46, depth: 2.24, eave: 2.98, tint: trim };
    walls(body);
    canopy(0, 2.97, -1.12, 9.76, 2.61, 0.85, slate);
    const upper = { x: 1.91, z: -0.13, width: 4.05, depth: 1.94, eave: 6.09, base: { storey: 3.19 }, tint: trim };
    walls(upper);
    pitched({ ...upper, peak: 7.5, roof: grey, joinedRear: true });
    for (const x of [0.58, 1.91, 3.24]) sash(x, 3.57, 0.84, 1.14, 2.09, 0, iron);
    for (const x of [-4.02, -2.7, -1.38, 1.39, 2.71, 4.03]) sash(x, 1.12, 1.12, 1.09, 1.41);
    for (const s of [-1, 1]) sash(s * 4.73, 1.12, 0, 1.64, 1.41, right * s);
    entrance(0, 0.41, 1.12, trim);
    steps(0, 0.39, 1.15, 1.44);
    box(1.91, 5.93, 0.91, 4.18, 0.13, 0.22, trim);
}

export const fourthLine = { balconyHouse, gabledCottage, stoneHall, wrapPorch, brickAnnex, galleryHouse, gallery };
