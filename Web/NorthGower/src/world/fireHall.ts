import { Color } from 'three';
import type { Elevation } from './elevation.ts';
import { charcoal, stone, trim, type Exterior } from './exterior.ts';
import { canadianFlag } from './flag.ts';
import { fireHallPlan, officePlan } from './floorPlans.ts';
import { stationFlag } from './parking.ts';
import { shopFront, signboard } from './shopFront.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const buff = new Color(0xd3b482), lintel = new Color(0xded1b4), coping = new Color(0x656f77);
const blue = new Color(0x4c6582), seam = new Color(0x324762), steel = new Color(0xa3b2c1);
const black = new Color(0x242331), yellow = new Color(0xf2af27);

export function stationSigns() {
    const c = canvas(192, 192);
    c.translate(96, 96);
    c.fillStyle = '#f9f7e9';
    c.strokeStyle = '#202533';
    c.lineWidth = 9;
    c.beginPath();
    c.arc(0, 0, 91, 0, Math.PI * 2);
    c.fill();
    c.stroke();
    c.fillStyle = c.strokeStyle;
    for (let i = 0; i < 12; i++) {
        c.fillRect(-2, -82, 4, 13);
        c.rotate(Math.PI / 6);
    }
    c.beginPath();
    c.moveTo(34, -53);
    c.lineTo(0, 0);
    c.lineTo(-41, -13);
    c.stroke();
    return {
        clock: canvasMap(c),
        number: signboard('83', '#faf8ed', '#1f3059', 1.36),
        station: signboard('FIRE STATION   83', '#faf8ed', '#1f3059', 4.5),
    };
}

type Signs = ReturnType<typeof stationSigns>;

function apparatusBay(b: Exterior, x: number, width: number, height: number) {
    const { v, box } = b.frame(x, 6.24);
    const edge = width / 2;
    box(0, -0.23, 0.04, width + 0.21, height + 0.32, 0.14, black);
    box(0, -0.23, 0.126, width, height + 0.23, 0.06, blue);
    for (let i = 1; i < 32; i++) {
        const y = height * i / 32;
        if (y < 1.12 || y > 1.65) box(0, y, 0.16, width, 0.013, 0.013, seam);
    }
    for (const s of [-1, 1]) box(s * (edge + 0.155), -0.29, 0.19, 0.27, height + 0.5, 0.15, lintel);
    box(0, height, 0.19, width + 0.58, 0.24, 0.14, lintel);
    box(0, 1.1, 0.187, width, 0.55, 0.044, steel);
    for (let i = 0; i < 6; i++) {
        const a = -edge + width * i / 6 + 0.022, c = a + width / 6 - 0.044;
        b.shop.quad(v(a, 1.135, 0.219), v(c, 1.135, 0.219), v(c, 1.62, 0.219), v(a, 1.62, 0.219), charcoal);
    }
}

function clockEntrance(b: Exterior, batch: Batch, signs: Signs) {
    const { entrance } = fireHallPlan;
    const { v, box } = b.frame(entrance.x, 7.1);
    const cap = entrance.height;
    shopFront(b, entrance.x, 6.42, 2.36, 0.06, 2.76, 2, steel, true);
    for (const s of [-1, 1]) {
        box(1.43 * s, -0.34, 1.02, 0.39, 5.93, 0.38, lintel);
        box(1.48 * s, 2.78, 0.12, 0.37, 2.78, 2.09, lintel);
        box(1.46 * s, 3.32, 1.23, 0.15, 0.4, 0.18, coping);
    }
    box(0, 2.76, 0.05, 2.65, 2.88, 2.11, buff);
    box(0, 2.74, 0.04, 3.24, 0.28, 2.3, lintel);
    batch.surface(signs.clock, true).quad(v(-0.51, 4.07, 1.15), v(0.51, 4.07, 1.15),
        v(0.51, 5.09, 1.15), v(-0.51, 5.09, 1.15), trim);
    batch.surface(signs.station).quad(v(-1.12, 3.21, 1.16), v(1.12, 3.21, 1.16),
        v(1.12, 3.94, 1.16), v(-1.12, 3.94, 1.16), trim);
    box(0, 5.19, 0, 3.49, 0.39, 3.44, lintel);
    box(0, 5.56, 0, 3.76, 0.25, 3.73, seam);
    for (let i = 0; i < 4; i++) {
        const { v } = b.frame(entrance.x, 7.1, i * Math.PI / 2);
        const peak = v(0, cap, 0);
        b.solid.quad(v(-2.16, 5.79, 2.16), v(2.16, 5.79, 2.16), peak, peak, steel);
        for (let j = -3; j < 4; j++) {
            const x = j * 0.54, top = Math.abs(x);
            b.solid.beam(v(x, 5.81, 2.16), v(x, cap - (cap - 5.79) * top / 2.16 + 0.02, top), 0.035, 0.035, seam, 4);
        }
        b.solid.beam(v(-2.16, 5.79, 2.16), peak, 0.062, 0.043, seam, 4);
    }
}

export function fireHall(b: Exterior, batch: Batch, signs: Signs, elevation: Elevation) {
    const { v, box, solid } = b;
    const { east, west, office, tower } = fireHallPlan;
    for (const p of [east, west, office, tower]) {
        const depth = p === east || p === west ? p.depth - 0.33 : p.depth;
        const z = p.z - (p.depth - depth) / 2;
        box(p.x, -1.05, z, p.width, p.height + 1.05, depth, buff);
        box(p.x, p.height - 0.11, z, p.width + 0.07, 0.16, depth + 0.08, coping);
    }
    box(-3.37, 3.86, 6.21, 30.63, 1.37, 0.46, buff);
    box(-3.37, 5.18, 6.21, 30.69, 0.14, 0.53, coping);
    // The survey resolves six piers. Five doors fill the gaps between
    // them, with a taller opening under the higher western roof.
    const piers = [[-18.68, -17.14], [-12.81, -11.51], [-7.11, -5.74], [-1.16, 1.03], [5.49, 6.6], [11.1, 11.95]];
    for (const [i, [left, right]] of piers.entries()) {
        const x = (left + right) / 2;
        box(x, -0.5, 6.21, right - left, 4.41, 0.46, buff);
        if (right - left > 0.93) {
            box(x, 3.35, 6.53, 0.36, 0.19, 0.22, charcoal);
            box(x, 3.31, 6.56, 0.28, 0.057, 0.18, trim);
        }
        if (i > 0) {
            const end = piers[i - 1][1];
            apparatusBay(b, (left + end) / 2, left - end, end < 0 ? 3.75 : 3.98);
        }
    }
    clockEntrance(b, batch, signs);
    b.sash(16.14, 0.52, 6.49, 1.17, 1.85, 0, steel);
    for (const z of [-5.91, 1.29, 4.4]) b.sash(18.67, 0.52, z, 1.16, 1.85, Math.PI / 2, steel);
    box(16.19, -0.14, 7, 0.86, 0.54, 0.61, yellow);
    box(16.19, 0.39, 7, 0.99, 0.11, 0.72, yellow);
    canadianFlag(solid, { ...stationFlag, yaw: -1.92 }, elevation(stationFlag), 10.64);
    batch.surface(signs.number).quad(v(-2.78, 9.1, -5.79), v(-1.23, 9.1, -5.79),
        v(-1.23, 10.51, -5.79), v(-2.78, 10.51, -5.79), trim);
    const top = (y: number) => v(-2.1, y, -6.8);
    solid.beam(top(tower.height), top(12.23), 0.066, 0.063, charcoal);
    for (let i = 0; i < 4; i++) solid.beam(top(11.5 + 0.16 * i), top(11.6 + 0.16 * i), 0.31, 0.35, coping, 10);
}

export function westOffice(b: Exterior) {
    const { wall, porch } = officePlan;
    const { box, v, solid } = b;
    b.walls({ ...wall, eave: 3.18, tint: new Color(0xc4c2bd), base: { foundation: 0.11 } });
    box(wall.x, 3.14, wall.z, wall.width + 0.18, 0.24, wall.depth + 0.28, coping);
    for (const x of [-6.47, -2.46, 6.4]) b.sash(x, 1.04, 3.25, 1.85, 1.24);
    b.sash(8.85, 1.07, 0.13, 1.63, 1.16, Math.PI / 2);
    b.entrance(porch.x, 0.13, 3.31, trim);
    box(porch.x, -0.46, 4.14, porch.width, 0.6, 1.96, stone);
    for (const s of [-1, 1]) {
        const x = porch.x + s * 1.57;
        box(x, 0.13, 4.97, 0.115, 2.59, 0.115, trim);
        const a = v(x, 2.68, 5.31), c = v(porch.x, porch.height, 5.31);
        solid.quad(a, c, v(porch.x, porch.height, 3), v(x, 2.68, 3), coping);
        solid.quad(a, v(porch.x, 2.68, 5.31), c, c, trim);
        solid.beam(a, c, 0.078, 0.078, steel, 4);
    }
}
