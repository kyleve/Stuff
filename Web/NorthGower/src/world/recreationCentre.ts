import { Color, type Texture, type Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { charcoal, steel, trim, type Exterior } from './exterior.ts';
import { taylorPlan } from './floorPlans.ts';
import { buildingFrame, type Faces } from './geometry.ts';
import { parkSign } from './recreationSite.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const cocoa = new Color(0x865f50), fascia = new Color(0x5f4236);
const sand = new Color(0xe1c9a5), bronze = new Color(0x3e382f);
const crest = -2.34;
const { main, entry, lobby } = taylorPlan;
const { eave } = main;
const west = -14.24, east = 15.69, back = -19.74, front = 18.48;

// Four fitted planes meet at two different heights along the same line.
// The west slope stops below a high band of windows. Keep both ridges
// in the distance mesh so the profile holds when the detailed hall loads.
export function hallRoof(v: (x: number, y: number, z: number) => Vector3, tiles: Faces, wall: Faces) {
    const lower = 7.19, upper = main.height;
    const a = v(crest, lower, -13.54), b = v(crest, lower, 8.3);
    const c = v(crest, upper, -10.36), d = v(crest, upper, 3.05);
    const nw = v(west, eave, back), sw = v(west, eave, front);
    const ne = v(east, eave, back), se = v(east, eave, front);
    const rearLip = v(crest, eave, back), frontLip = v(crest, eave, front);
    tiles.quad(nw, sw, b, a, cocoa, { span: 17.44, inset: 3.47 }, 5.21);
    tiles.quad(se, ne, c, d, cocoa, { span: 17.44, inset: 5.66 }, 7.92);
    tiles.quad(sw, frontLip, b, b, cocoa, 5.39, 4.54);
    tiles.quad(frontLip, se, d, d, cocoa, 8.19, 6.9);
    tiles.quad(rearLip, nw, a, a, cocoa, 5.39, 3.04);
    tiles.quad(ne, rearLip, c, c, cocoa, 8.19, 4.59);
    wall.quad(a, b, d, c, fascia, 9.1, 1.3);
}

export function parkBoard() {
    const ctx = canvas(800, 352);
    ctx.fillStyle = '#133682';
    ctx.fillRect(0, 0, 800, 352);
    ctx.fillStyle = '#00bac7';
    ctx.fillRect(0, 0, 800, 92);
    ctx.fillStyle = '#fff';
    ctx.font = 'italic 54px Georgia, serif';
    ctx.fillText('Ottawa', 602, 70);
    for (const [name, address, y] of [
        ['Alfred Taylor Recreation Centre', '2300 Community Way', 158],
        ['Centre récréatif Alfred-Taylor', '2300, voie Community', 263],
    ] as const) {
        ctx.font = 'bold 45px Arial, sans-serif';
        ctx.fillText(name, 85, y, 646);
        ctx.font = 'bold 29px Arial, sans-serif';
        ctx.fillText(address, 85, y + 39);
    }
    return canvasMap(ctx);
}

function sign(batch: Batch, label: Texture, elevation: Elevation) {
    const { box, v } = buildingFrame(parkSign, elevation(parkSign), batch.surface());
    const post = (parkSign.width - 0.12) / 2;
    for (const x of [-post, post]) box(x, -0.25, 0, 0.12, parkSign.height + 0.25, 0.12, trim);
    box(0, 0.55, 0, 2.5, 0.74, 0.06, trim);
    const w = 1.085;
    box(0, 0.51, 0, w * 2, 0.88, 0.086, steel);
    batch.surface(label).quad(v(-w, 0.47, 0.05), v(w, 0.47, 0.05), v(w, 1.42, 0.05), v(-w, 1.42, 0.05), trim);
}

export function recreationCentre(b: Exterior, batch: Batch, label: Texture, elevation: Elevation) {
    const { walls, v, box, frame, tiles, glass, solid, sash } = b;
    const masonry = { tint: sand, masonry: 'brick' as const, base: { foundation: 0.24 } };
    walls({ ...main, ...masonry });
    for (const wing of [entry, lobby]) walls({ ...wing, ...masonry, eave: wing.height });
    hallRoof(v, tiles, solid);
    // Continue the shallow west slope over the doors and the little return
    // facing Community Way. The main entrance opens onto the west lot.
    const lip = -16.08;
    tiles.quad(v(lip, 2.62, -10.3), v(lip, 2.62, front), v(west, eave, front), v(west, eave, -10.3), cocoa, 13.08, 0.84);
    tiles.quad(v(lip, 2.62, 20.09), v(-8.42, 2.62, 20.09), v(-8.42, eave, front), v(west, eave, front), cocoa, 3.17, 0.76);
    const corner = v(west, eave, front);
    tiles.quad(v(lip, 2.62, front), v(lip, 2.62, 20.09), corner, corner, cocoa);
    for (const z of [front, back]) box(0.72, eave - 0.21, z, 30.06, 0.22, 0.14, fascia);
    for (const x of [west, east]) box(x, eave - 0.21, -0.63, 0.15, 0.22, 38.39, fascia);
    box(lip, 2.41, 4.88, 0.13, 0.22, 30.43, fascia);
    box(-12.25, 2.41, 20.09, 7.77, 0.22, 0.14, fascia);
    for (const z of [-10.28, 19.99]) solid.beam(v(lip, 2.48, z), v(lip, -0.42, z), 0.076, 0.076, fascia);

    for (let i = 0; i < 10; i++) {
        const z = -9.5 + 1.27 * i;
        sash(crest, 7.51, z, 1.1, 1.22, -Math.PI / 2, bronze);
    }
    const vent = frame(-5.02, -6.56, -Math.PI / 2);
    vent.box(0, 6.07, 0, 1.19, 1.6, 1.12, steel);
    vent.box(0, 7.12, 0.56, 1.12, 0.44, 0.03, charcoal);
    for (let i = 0; i < 5; i++) vent.box(0, 7.16 + 0.086 * i, 0.58, 1.12, 0.04, 0.06, steel);
    vent.box(0, 7.63, 0, 1.32, 0.086, 1.28, charcoal);
    for (const z of [-8.91, 17.72]) {
        box(-15.74, -0.12, z, 0.11, 2.48, 0.11, bronze);
        solid.beam(v(-15.74, 2.27, z), v(-16.08, 2.5, z), 0.057, 0.057, bronze);
        solid.beam(v(-15.74, 0.25, z), v(-16.21, 0.13, z), 0.062, 0.062, bronze);
    }
    const door = frame(-15.58, 7.21, -Math.PI / 2);
    door.box(0, 0.04, 0, 4.38, 2.35, 0.13, bronze);
    for (let i = 0; i < 4; i++) {
        const x = (i - 1.5) * 1.05;
        const left = x - 0.48, right = x + 0.48;
        glass.quad(door.v(left, 0.31, 0.09), door.v(right, 0.31, 0.09),
            door.v(right, 2.27, 0.09), door.v(left, 2.27, 0.09), trim);
        if (i === 1 || i === 2) {
            door.box(x, 0.94, 0.14, 0.98, 0.09, 0.09, bronze);
            door.box(Math.sign(x) * 0.16, 0.79, 0.21, 0.04, 0.45, 0.04, steel);
        }
    }
    door.box(0, -0.23, 0.59, 6.57, 0.37, 1.29, steel);
    for (const x of [-2.75, 2.75]) {
        door.box(x, 1.87, 0.07, 0.32, 0.27, 0.25, bronze);
        door.box(x, 1.83, 0.12, 0.26, 0.15, 0.17, trim);
    }
    b.entrance(-14.05, 0.06, -13.76, fascia, -Math.PI / 2);
    for (const z of [0.51, 2.35, 12.9, 14.73]) sash(-15.61, 0.89, z, 1.58, 1.19, -Math.PI / 2, bronze);
    for (const x of [-4.2, -2.51, 7.89, 9.58]) sash(x, 1.21, 18.12, 1.41, 1.27, 0, bronze);
    for (const z of [-13.2, -8.09, -2.98, 2.13, 7.24, 12.35]) {
        box(15.24, 0.05, z, 0.24, 3.14, 0.37, sand);
        sash(15.27, 1.57, z + 1.96, 2.87, 0.93, Math.PI / 2, bronze);
    }
    sign(batch, label, elevation);
}
