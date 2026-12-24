import { Color } from 'three';
import { charcoal, trim, type Exterior } from './exterior.ts';
import { doubleGalleryPlan, hillHousePlan, whiteGablePlan } from './floorPlans.ts';

const slate = new Color(0x51575c).multiplyScalar(1.68);
const right = Math.PI / 2;

export function hillHouse(b: Exterior) {
    const { front, rear, door } = hillHousePlan;
    const base = { foundation: 0.51 };
    for (const [section, eave] of [[front, 4.41], [rear, 3.08], [door, 3.17]] as const) {
        const block = { ...section, tint: trim, eave, base };
        b.walls(block);
        b.pitched({ ...block, roof: slate, peak: section.height, across: section !== door, joinedRear: section === door });
    }
    b.entrance(door.x, 0.47, 10.36, charcoal);
    b.steps(door.x, 0.43, 10.47, 1.83);
    for (const x of [-4.79, 2.81]) b.sash(x, 1.27, 8.34, 1.56, 1.69);
    for (const side of [-1, 1]) {
        const x = front.x + side * front.width / 2, angle = side * right;
        for (const z of [2.36, 6.1]) b.sash(x, 1.29, z, 1.37, 1.68, angle);
        b.sash(x, 4.51, 4.26, 1.12, 1.41, angle);
        for (const z of [-7.26, -2.76]) b.sash(rear.x + side * rear.width / 2, 1.31, z, 1.7, 1.18, angle);
    }
    for (const x of [-6.4, -1.86, 3.61]) b.sash(x, 1.33, -9.38, 1.84, 1.24, Math.PI);
}

// Across from the lumber yard the house has two galleries stacked
// in front of the wall. The stairs are at the west end, off the drive.
export function doubleGallery(b: Exterior) {
    const { main, back, leanTo, porch } = doubleGalleryPlan;
    const { walls, pitched, box, solid, v, railing, sash } = b;
    const roof = new Color(0x846255), iron = new Color(0x252c36);
    walls({ ...main, tint: trim, eave: 5.23 });
    pitched({ ...main, eave: 5.23, peak: main.height, across: true, tint: trim, roof });
    walls({ ...back, tint: trim, eave: 5.61 });
    pitched({ ...back, peak: back.height, tint: trim, roof, eave: 5.61 });
    walls({ ...leanTo, tint: trim, eave: 3.46 });
    b.canopy(leanTo.x, 3.51, -1.18, leanTo.width + 0.51, 5.56, 2.16, roof, Math.PI);
    box(porch.x, -0.69, porch.z, porch.width, 1.35, porch.depth, iron);
    box(porch.x, 3.03, porch.z, porch.width + 0.11, 0.22, porch.depth + 0.05, iron);
    const left = -4.56, end = 3.02, lip = 7.91;
    walls({ x: porch.x, z: 4.45, width: porch.width, depth: 1.62, eave: 6.43, base: { storey: 5.17 }, tint: trim });
    b.canopy(porch.x, 5.84, 4.8, porch.width + 0.57, 3.38, 0.76, roof);
    box(porch.x, 5.54, 6.57, porch.width + 0.09, 0.16, 2.91, trim);
    b.entrance(-3.68, 0.67, 5.22, iron);
    b.entrance(-3.68, 3.27, 5.22, iron);
    b.steps(-3.68, 0.65, 8.03, 1.69);
    for (const x of [left, -2.81, -0.86, 1.09, end]) {
        box(x, 0.63, lip, 0.136, 5.09, 0.136, trim);
        box(x, 3.19, lip, 0.16, 1.13, 0.16, iron);
    }
    for (const y of [0.67, 3.23]) {
        railing(0.11, y, lip, 5.78, trim);
        for (const x of [left, end]) railing(x, y, 6.6, 2.53, trim, right);
        for (const x of [-1.76, 0.01, 1.82]) sash(x, y + 0.56, 5.23, 1.16, 1.59, 0, iron);
    }
    railing(-3.67, 3.23, lip, 1.7, trim);
    for (const x of [left, -2.81]) {
        solid.beam(v(x, 1.59, 7.94), v(x, 0.93, 9.28), 0.064, 0.064, iron, 4);
        box(x, 0, 9.28, 0.13, 0.97, 0.13, iron);
    }
    box(0.11, 2.54, 7.94, 5.78, 0.54, 0.133, iron);
    for (const x of [left, end]) box(x, 3.18, 6.61, 0.17, 0.99, 2.61, iron);
    box(-3.67, 4.17, lip, 1.86, 0.097, 0.18, iron);
    for (const y of [1.26, 3.67]) {
        for (const z of [0.26, 3.61]) sash(-5.88, y, z, 1.09, 1.38, -right, iron);
        for (const z of [-4.98, -2.29, 0.68]) sash(5.86, y, z, 1.02, 1.34, right, iron);
    }
    sash(-5.88, 5.78, 2, 0.96, 1.46, -right);
    sash(-5.88, 1.14, -4.01, 1.29, 1.45, -right);
}

export function whiteGable(b: Exterior) {
    const { front, back, porch } = whiteGablePlan;
    const { walls, pitched, sash, box } = b;
    const black = new Color(0x393438), brown = new Color(0x715447);
    walls({ ...front, eave: 4.98, tint: trim });
    pitched({ ...front, peak: front.height, roof: brown, tint: trim, eave: 4.98, ridgeOffset: 0.06 });
    walls({ ...back, eave: 3.32, tint: trim });
    pitched({ ...back, peak: back.height, roof: black, tint: trim, eave: 3.32 });
    walls({ ...porch, eave: 2.94, tint: trim });
    b.canopy(porch.x, 2.94, 7.46, porch.width + 0.43, 2.48, 1.07, brown);
    b.entrance(0.35, 0.39, 9.72, black);
    b.steps(0.35, 0.37, 9.8, 1.43);
    for (const x of [-4.11, -3.09, -2.07, -1.05]) sash(x, 1.18, 9.72, 0.85, 1.33);
    for (const x of [-3.04, 0.06]) sash(x, 4.42, 7.64, 1.04, 1.65);
    for (const x of [-4.91, 1.81]) {
        const turn = Math.sign(x) * right;
        for (const z of [-3.04, 0.03, 4.91]) sash(x, 1.29, z, 1.19, 1.61, turn);
        sash(x, 1.22, 8.65, 1.44, 1.34, turn);
    }
    box(-1.55, 7.71, -2.76, 0.59, 1.33, 0.86, brown);
    box(-1.55, 8.99, -2.76, 0.7, 0.14, 0.98, black);
}
