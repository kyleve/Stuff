import { Color, RepeatWrapping } from 'three';
import { buildingFrame } from './geometry.ts';
import { canvas, canvasMap } from './textures.ts';
import { charcoal, trim, type Exterior, type HouseTextures } from './exterior.ts';
import { flagpole, schoolSign, wings } from './schoolSite.ts';
import type { Elevation } from './elevation.ts';
import type { Batch } from './tiles.ts';

const silver = new Color(0xbfc0b5), lintel = new Color(0xe0d5bd);
const gravel = new Color(0x846052), concrete = new Color(0xc0b39f);
const red = new Color(0x9d342b), shadow = new Color(0x242220);

export function schoolMaterials(textures: HouseTextures) {
    const sign = canvas(840, 352);
    sign.fillStyle = '#dddcd6';
    sign.fillRect(0, 0, 840, 352);
    sign.fillStyle = '#422b44';
    sign.beginPath();
    sign.moveTo(0, 256);
    sign.bezierCurveTo(255, 255, 601, 194, 840, 30);
    sign.lineTo(840, 0);
    sign.lineTo(0, 0);
    sign.fill();
    sign.font = 'bold 45px Arial, sans-serif';
    sign.fillStyle = '#fff';
    sign.fillText('NORTH GOWER MARLBOROUGH', 30, 68, 697);
    sign.font = 'bold 36px Arial, sans-serif';
    sign.fillText('PUBLIC SCHOOL', 30, 116);
    sign.fillStyle = '#422b44';
    sign.font = 'bold 33px Arial, sans-serif';
    sign.fillText('2403 CHURCH STREET', 428, 307);

    const name = canvas(1536, 256);
    name.fillStyle = '#fcf9ee';
    name.font = 'bold 51px Arial, sans-serif';
    name.fillText('2403', 35, 59);
    name.font = 'bold 75px Arial, sans-serif';
    name.fillText('N O R T H   G O W E R     M A R L B O R O U G H', 34, 152, 1460);
    name.fillText('P U B L I C   S C H O O L', 34, 244, 725);

    const panels = canvas(512, 512);
    for (let i = 0; i < 8; i++) {
        panels.fillStyle = i % 3 ? '#c0ae94' : '#bba990';
        panels.fillRect(i * 64, 0, 64, 512);
        panels.fillStyle = '#856e56';
        panels.fillRect(i * 64, 0, 2, 512);
        panels.fillStyle = '#dfcfb6';
        panels.fillRect(i * 64 + 2, 0, 2, 512);
    }
    const cladding = canvasMap(panels);
    cladding.wrapS = RepeatWrapping;

    const pane = canvas(384, 256);
    const shade = pane.createLinearGradient(0, 0, 0, 256);
    shade.addColorStop(0, '#29383e');
    shade.addColorStop(0.62, '#7f9297');
    shade.addColorStop(1, '#303e42');
    pane.fillStyle = shade;
    pane.fillRect(0, 0, 384, 256);
    pane.globalAlpha = 0.19;
    pane.drawImage(textures.maple.image, -40, 65, 324, 312);
    pane.drawImage(textures.spruce.image, 170, 19, 318, 370);
    const block = canvas(512, 256);
    block.fillStyle = '#b4ac9e';
    block.fillRect(0, 0, 512, 256);
    block.globalAlpha = 0.11;
    block.drawImage(textures.concrete.image, 0, 0, 512, 256);
    block.globalAlpha = 0.51;
    for (let j = 0; j < 8; j++) {
        const y = 32 * j;
        block.fillStyle = '#978d7d';
        block.fillRect(0, y, 512, 1.4);
        for (let i = 0; i < 6; i++) block.fillRect(512 / 6 * (i + j % 2 / 2), y, 1.5, 32);
    }
    const masonry = canvasMap(block);
    masonry.wrapS = masonry.wrapT = RepeatWrapping;
    return { sign: canvasMap(sign), name: canvasMap(name), cladding, pane: canvasMap(pane), masonry };
}

type Materials = ReturnType<typeof schoolMaterials>;

function entrance(b: Exterior, batch: Batch, materials: Materials) {
    const { box, v, solid } = b;
    // The main door sits below the upper floor. The retaining wall closes
    // the uphill side of this recess while the parking aisle stays level.
    box(4, -0.4, 9.25, 5.2, 3.57, 11.9, shadow);
    box(8.3, -0.6, 14.92, 3.4, 3.77, 0.56, concrete);
    for (const x of [6.8, 7.92, 9.04]) box(x, 0.04, 15.21, 0.014, 3.1, 0.04, silver);
    box(8.3, 3.05, 9.25, 3.5, 0.13, 11.9, lintel);
    box(8.39, -0.31, 9.35, 4.11, 0.405, 11.7, concrete);
    for (const z of [7.09, 11.23]) {
        solid.beam(v(9.53, 0, z), v(9.53, 1.84, z), 0.39, 0.39, concrete, 14);
        solid.beam(v(9.53, 1.84, z), v(9.53, 3.11, z), 0.19, 0.19, trim, 12);
    }
    for (const z of [4.55, 10.15]) {
        solid.beam(v(9.78, 0.05, z), v(9.78, 0.52, z), 0.23, 0.38, charcoal, 12);
        for (let i = 0; i < 11; i++) {
            const x = 9.78 + Math.sin(i * 2.4) * 0.25;
            const d = z + Math.cos(i * 2.4) * 0.25;
            solid.beam(v(x, 0.5, d), v(x, 0.72 - 0.06 * Math.cos(i), d),
                0.09, 0.13, new Color(i % 3 ? 0x526735 : 0xc64c7a));
        }
    }
    for (const z of [8.66, 9.69]) {
        box(6.66, 0, z, 0.13, 2.44, 1.01, red);
        box(6.74, 0.66, z, 0.08, 1.57, 0.87, charcoal);
        box(6.82, 0.95, z, 0.07, 0.06, 0.8, silver);
    }
    const face = b.frame(10.09, 10.22, Math.PI / 2);
    const letters = batch.surface(materials.name, true);
    letters.quad(face.v(-4.05, 4.26, 0), face.v(4.05, 4.26, 0),
        face.v(4.05, 5.61, 0), face.v(-4.05, 5.61, 0), trim.clone().multiplyScalar(1.54));
}

function schoolLawn(b: Exterior, batch: Batch, materials: Materials, elevation: Elevation) {
    const { solid } = b;
    const { box, v } = buildingFrame(schoolSign, elevation(schoolSign), solid);
    for (const side of [-1, 1]) {
        box(side * 1.48, -0.36, 0, 0.15, 2.23, 0.15, silver);
        box(side * 1.48, -0.26, 0, 0.37, 0.43, 0.38, concrete);
    }
    box(0, 0.49, 0, 2.92, 1.26, 0.13, trim);
    batch.surface(materials.sign).quad(v(-1.43, 0.51, 0.08), v(1.43, 0.51, 0.08),
        v(1.43, 1.73, 0.08), v(-1.43, 1.73, 0.08), trim);

    const pole = buildingFrame({ ...flagpole, yaw: schoolSign.yaw }, elevation(flagpole), solid);
    solid.beam(pole.v(0, -0.16, 0), pole.v(0, 8.3, 0), 0.076, 0.04, silver, 10);
    solid.beam(pole.v(0, -0.16, 0), pole.v(0, 0.22, 0), 0.29, 0.26, concrete);
    const crimson = new Color(0xd6272c);
    const cloth = (t: number, y: number) => pole.v(t * 1.86, 8.22 + y - 0.34 * t, 0.15 * Math.sin(t * 8));
    for (let i = 0; i < 12; i++) {
        const a = i / 12, c = (i + 1) / 12;
        solid.quad(cloth(a, -0.93), cloth(c, -0.93), cloth(c, 0), cloth(a, 0), i < 3 || i >= 9 ? crimson : trim);
    }
    const leaf = [[0, 0.37], [0.08, 0.21], [0.09, 0.13], [0.24, 0.19], [0.2, 0.04],
        [0.28, 0.04], [0.13, -0.09], [0.16, -0.17], [0.02, -0.14], [0.02, -0.29], [0, -0.29]];
    for (const side of [-1, 1]) {
        const p = (x: number, y: number) => pole.v(0.93 + x, 7.55 + y - x * 0.18, -0.11 - x * 0.39 + 0.036 * side);
        for (let i = 1; i < leaf.length; i++) {
            for (const sign of [-1, 1]) {
                const [x, y] = leaf[i - 1], [u, w] = leaf[i], origin = p(0, 0);
                solid.quad(origin, p(sign * x, y), p(sign * u, w), origin, crimson);
            }
        }
    }
}

export function publicSchool(b: Exterior, batch: Batch, textures: HouseTextures, materials: Materials, elevation: Elevation) {
    const { v, box } = b;
    const wall = batch.surface(textures.brick);
    const masonry = batch.surface(materials.masonry);
    const panels = batch.surface(materials.cladding);
    const windows = batch.surface(materials.pane);
    for (const { x, z, width, depth, height, base } of wings) {
        const bottom = Math.min(3.15, height - 1.54);
        if (base < 0) box(x, base, z, width, bottom - base, depth, concrete);
        box(x, bottom, z, width + 0.12, 0.83, depth + 0.12, lintel);
        box(x, bottom + 0.82, z, width, height - bottom - 0.83, depth, lintel);
        box(x, height - 0.39, z, width + 0.23, 0.41, depth + 0.23, charcoal);
        box(x, height, z, width + 0.04, 0.041, depth + 0.04, gravel);
        for (const turn of [0, Math.PI / 2, Math.PI, -Math.PI / 2]) {
            const front = Math.abs(turn) % Math.PI === 0;
            const span = front ? width : depth, out = (front ? depth : width) / 2;
            const { v } = b.frame(x, z, turn);
            const u = span / 2, sill = bottom + 0.815;
            panels.quad(v(-u, sill, out + 0.026), v(u, sill, out + 0.026),
                v(u, height - 0.36, out + 0.026), v(-u, height - 0.36, out + 0.026), trim, span / 2.26, 1, 0.85);
            if (base < 0) {
                masonry.quad(v(-u, -0.6, out + 0.013), v(u, -0.6, out + 0.013),
                    v(u, bottom, out + 0.013), v(-u, bottom, out + 0.013),
                    trim, span / 2.93, 2.18, 0.77);
            }
        }
    }

    function classroom(x: number, z: number, turn: number, count: number, lower = true) {
        const { v, box } = b.frame(x, z, turn);
        const w = 1.04 * count / 2;
        wall.quad(v(-w - 0.36, 3.95, 0.044), v(w + 0.36, 3.95, 0.044),
            v(w + 0.36, 6.57, 0.044), v(-w - 0.36, 6.57, 0.044), trim, (2 * w + 0.72) / 1.35, 2.15);
        for (const y of lower ? [0.68, 4.56] : [4.56]) {
            box(0, y - 0.46, 0.065, w * 2 + 0.24, 2.45, 0.19, new Color(0x695e51));
            box(0, y - 0.5, 0.13, w * 2 + 0.39, 0.091, 0.33, silver);
            box(0, y + 1.94, 0.14, w * 2 + 0.29, 0.11, 0.42, silver);
            for (let i = 0; i <= count; i++) {
                const a = i * 1.04 - w;
                box(a, y - 0.43, 0.16, 0.059, 2.4, 0.084, silver);
                if (i === count) continue;
                const tint = new Color(i % 4 === 0 ? 0x9ea2a4 : 0xe2e1da);
                windows.quad(v(a, y, 0.177), v(a + 1.04, y, 0.177),
                    v(a + 1.04, y + 1.9, 0.177), v(a, y + 1.9, 0.177), tint);
            }
            for (const level of [0, 1.48]) box(0, y + level, 0.18, 2 * w, 0.061, 0.084, silver);
        }
    }

    classroom(14.1, 3.3, 0, 5);
    classroom(20.3, 3.3, 0, 4);
    classroom(4.96, 15.2, 0, 5, false);
    classroom(1.45, 21.9, Math.PI / 2, 7, false);
    classroom(-3.4, 28.2, 0, 6, false);
    classroom(-12.4, 28.2, 0, 6, false);
    classroom(23.7, -11.06, Math.PI / 2, 5);
    classroom(-2.5, -26.9, Math.PI, 13);
    classroom(-17.4, 23.3, -Math.PI / 2, 5, false);
    wall.quad(v(24.46, 3.9, 2.4), v(24.46, 3.9, -6.4), v(24.46, 6.84, -6.4),
        v(24.46, 6.84, 2.4), new Color(1.09, 1.13, 1.18), 6.8, 2.3);
    box(24.46, -0.73, 1.3, 0.17, 3.38, 1.65, shadow);
    box(24.57, -0.63, 1.3, 0.09, 3.13, 1.46, new Color(0x655957));
    for (const z of [0.95, 1.65]) {
        box(24.63, 1.35, z, 0.06, 0.71, 0.52, charcoal);
        box(24.67, 1, z, 0.041, 0.062, 0.43, silver);
    }
    for (const z of [-5.7, 1.9]) {
        box(24.5, 5.41, z, 0.28, 0.35, 0.56, charcoal);
        box(24.55, 5.36, z, 0.27, 0.12, 0.48, trim);
    }
    for (const [x, z] of [[23.81, 2.63], [10.12, 3.66], [1.62, 16.64], [23.81, -14.6]]) {
        box(x, -0.18, z, 0.14, 7.44, 0.16, new Color(0x685b50));
    }
    for (const [x, z] of [[-3.4, 1.35], [-3.4, -14.6], [10.8, -7.8], [-3.2, 18.6]]) {
        box(x, 7.59, z, 2.1, 1.02, 3.21, silver);
        box(x, 8.57, z, 2.22, 0.095, 3.3, trim);
        for (let i = 0; i < 8; i++) box(x + 1.06, 7.86 + i * 0.072, z, 0.07, 0.039, 2.52, charcoal);
    }
    entrance(b, batch, materials);
    const bushes = batch.surface(textures.maple, true);
    for (const [x, z] of [[2.9, 17.6], [2.2, 19.5], [2.64, 25.5], [3, 26.9], [-1, 29.6]]) {
        const root = v(x, 0, z);
        root.y = elevation(root);
        const bush = buildingFrame({ x: root.x, z: root.z, yaw: x }, root.y, b.solid);
        for (let i = 0; i < 16; i++) {
            const a = i * 2.4, dx = Math.cos(a), dz = Math.sin(a);
            const y = 1.32 + 0.43 * Math.sin(i * 1.74);
            const w = 0.61 + 0.32 * Math.cos(i * 3.2);
            const leaf = (u: number, h: number) => bush.v(dx * u + dz * w, h, dz * u - dx * w);
            bushes.quad(leaf(-0.88, -0.2), leaf(0.88, -0.2), leaf(0.85, y), leaf(-0.85, y),
                new Color(0x9eb487), 1, 1, 0.21);
        }
    }
    schoolLawn(b, batch, materials, elevation);
}
