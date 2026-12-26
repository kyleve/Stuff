import { Color } from 'three';
import { charcoal, steel, trim, type Exterior } from './exterior.ts';
import { porchPlan, shelterPlan } from './floorPlans.ts';
import { landmarks } from './footprints.ts';
import type { buildingFrame, Faces } from './geometry.ts';
import { roofPanels } from './roofs.ts';

const oxide = new Color(0xc7583d), cedar = new Color(0x925335), clay = new Color(0xb29272);
const brick = new Color(0x965746);
type Frame = ReturnType<typeof buildingFrame>;

export function shelter({ v, box }: Frame, solid: Faces, metal: Faces) {
    // Eight roof planes. Each valley runs from an inside corner of the
    // cross up to the cupola, leaving no intersecting undersides below it.
    const eave = 2.68, crown = 5.84;
    for (const turn of [false, true]) {
        const point = turn ? (x: number, y: number, z: number) => v(z, y, -x) : v;
        const side = turn ? 3.18 : 2.94, valley = turn ? 2.94 : 3.18;
        for (const end of [-1, 1]) {
            const lip = end * (turn ? 4.96 : 3.99);
            const ridge = point(0, crown, lip);
            const left = point(-side, eave, lip), right = point(side, eave, lip);
            solid.beam(left, right, 0.16, 0.16, cedar, 4);
            solid.beam(point(0, eave, lip), ridge, 0.074, 0.074, trim, 4);
            for (const s of [-1, 1]) {
                const edge = point(side * s, eave, lip), corner = point(side * s, eave, end * valley);
                metal.quad(edge, corner, point(0, crown, 0), ridge, oxide,
                    { span: Math.abs(lip - end * valley) / 2, inset: -valley / 4 }, 2, 1, end === s ? 'front' : 'reverse');
                solid.beam(edge, corner, 0.12, 0.12, cedar);
                solid.beam(edge, ridge, 0.11, 0.11, trim);
                solid.beam(point(side * s * 0.22, eave, lip), point(side * s * 0.58, 3.94, lip), 0.066, 0.066, cedar);
            }
        }
    }
    box(0, 5.24, 0, 1.29, 1.32, 1.29, charcoal);
    for (const s of [-0.64, 0.64]) for (const t of [-0.64, 0.64]) box(s, 5.12, t, 0.14, 1.49, 0.14, trim);
    for (let i = 0; i < 4; i++) box(0, 5.93 + i * 0.18, 0, 1.36, 0.08, 1.36, clay);
    box(0, 6.49, 0, 1.83, 0.14, 1.83, trim);
    roofPanels({ width: 1.25, depth: 1.25, hip: 0.94, eave: 6.62, peak: 7.94, roof: oxide }, v, metal);
    box(0, -0.56, 0, 9.45, 0.64, 7.51, new Color(0x918d83));
    for (const { x, z, height, width, depth } of Object.values(shelterPlan)) {
        if (height > 2) {
            box(x, 0, z, width, height, depth, cedar);
            box(x, -0.24, z, 0.48, 0.74, 0.48, clay);
        } else {
            box(x, 0.76, z, width, 0.09, 0.73, clay);
            for (const s of [-1, 1]) {
                box(x, 0.46, z + 0.72 * s, width, 0.08, 0.27, clay);
                const u = x + 0.82 * s;
                box(u, 0.36, z, 0.12, 0.1, depth, cedar);
                for (const t of [-1, 1]) solid.beam(v(u, 0.81, t * 0.23), v(u, 0.08, t * 0.66), 0.084, 0.084, cedar, 4);
            }
        }
    }
}

export const fieldHouse = {
    x: 0, z: 0, width: landmarks.ballHouse.width, depth: landmarks.ballHouse.depth, eave: 2.67,
    peak: 4.27, hip: 3.99, across: true, roof: oxide, tint: clay, masonry: 'concrete' as const,
};

export function clubhouse(b: Exterior, metal: Faces) {
    b.walls(fieldHouse);
    b.pitched({ ...fieldHouse, cover: metal });
    for (const direction of [1, -1]) {
        const wall = b.frame(0, direction * fieldHouse.depth / 2, direction === 1 ? 0 : Math.PI);
        for (const x of [-3.61, 3.61]) {
            wall.box(x, 0.08, 0, 1.19, 2.17, 0.15, brick);
            wall.box(x + 0.4, 0.97, 0.11, 0.06, 0.23, 0.08, steel);
            wall.box(x, 2.32, 0.13, 0.31, 0.17, 0.17, trim);
        }
        wall.box(0, 1.06, 0, 3.91, 1.22, 0.19, charcoal);
        for (let i = 0; i < 7; i++) wall.box(0, 1.09 + i * 0.17, 0.1, 3.79, 0.14, 0.04, steel);
        wall.box(0, 0.98, 0.16, 4, 0.11, 0.6, trim);
    }
}

// The two municipal outlines share one continuous roof. Its ridge
// sits off centre above the enclosed half and the porch has open sides.
export const storeRoof = {
    x: -1.43, z: 0, width: 8.86, depth: landmarks.ballStore.depth, eave: 3.26,
    peak: 4.71, across: false, roof: oxide, tint: clay,
};
export function equipmentStore(b: Exterior, metal: Faces) {
    const { width, depth } = landmarks.ballStore;
    b.sheetWalls({ x: 0, z: 0, width, depth, yaw: 0, height: storeRoof.eave }, storeRoof.eave, clay, metal);
    b.pitched({ ...storeRoof, cover: metal });
    const entrance = b.frame(0, depth / 2);
    entrance.box(0, 0.08, 0, 4.23, 2.84, 0.14, cedar);
    for (let i = 0; i < 12; i++) entrance.box(0, 0.13 + i * 0.23, 0.08, 4.02, 0.22, 0.035, trim);
    for (const z of [-3.84, 3.84]) b.entrance(-width / 2, 0.04, z, cedar, -Math.PI / 2);
}

export function porch({ box }: Frame) {
    for (const { x, z, width, depth } of Object.values(porchPlan)) box(x, -0.48, z, width, 3.74, depth, cedar);
    box(-1.23, 3.02, 0, 0.29, 0.24, 13.12, cedar);
    box(0, -0.62, 0, 2.96, 0.72, 13.3, steel);
}
