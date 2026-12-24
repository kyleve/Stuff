import { Color, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { facades } from './facades.ts';
import { lots, randomAt, type Lot } from './neighbourhood.ts';
import { clamp } from './roads.ts';
import { tiles, type Batch } from './tiles.ts';
import type { Textures } from './textures.ts';

const cream = new Color(0xeee8d9), soffit = new Color(0xb2a99c), shadow = new Color(0x342f2d);
const masonry = new Color(0xa09a8d);
const siding = [0xf5eddb, 0xb7c1c3, 0xd5c5b6, 0xf6f2e8, 0x858c80, 0xb7ad9f, 0xc8ced0, 0xe2d6b9];
const shingles = [0x705e55, 0x4d4e51, 0x4f433c, 0x864b3f, 0x504d48, 0x4b5358];
const shutters = [0x444d45, 0x592e2a, 0x26343d, 0x6e6862, 0x303437];

function build(house: Lot, baseY: number, batch: Batch, materials: Textures & ReturnType<typeof facades>) {
    const random = randomAt(house);
    const pick = (options: number[]) => new Color(options[Math.floor(random() * options.length)]);
    const { width, depth, height, yaw, drive } = house;
    const front = depth / 2;
    const half = width / 2;
    const paint = pick(siding), roof = pick(shingles).multiplyScalar(2.15), accent = pick(shutters);
    const brick = random() < 0.51;
    const storeys = height > 6.35 ? 2 : 1;
    const eave = Math.min(height * 0.81, storeys === 1 ? 3.15 : 5.86);
    const garageWidth = drive ? drive.width + 1.17 : 0;
    const porch = !!drive && width >= 14 && random() < 0.74;
    const solid = batch.surface();
    const clapboard = batch.surface(materials.siding);
    const roofTiles = batch.surface(materials.shingles);
    const wall = brick ? batch.surface(materials.brick) : clapboard;
    const glass = batch.surface(materials.window);
    const brickColor = new Color(0xfce7d2).multiplyScalar(0.62 + random() * 0.58);
    const color = brick ? brickColor : paint;
    const sin = Math.sin(yaw), cos = Math.cos(yaw);
    const v = (x: number, y: number, z: number) =>
        new Vector3(house.x + x * cos + z * sin, baseY + y, house.z - x * sin + z * cos);
    const box = (x: number, base: number, z: number, w: number, h: number, d: number, tint: Color) => {
        const a = x - w / 2, b = x + w / 2, c = z - d / 2, f = z + d / 2, y = base + h;
        solid.quad(v(a, base, f), v(b, base, f), v(b, y, f), v(a, y, f), tint, 1, 1, 0.79);
        solid.quad(v(b, base, c), v(a, base, c), v(a, y, c), v(b, y, c), tint);
        solid.quad(v(b, base, f), v(b, base, c), v(b, y, c), v(b, y, f), tint);
        solid.quad(v(a, base, c), v(a, base, f), v(a, y, f), v(a, y, c), tint);
        solid.quad(v(a, y, f), v(b, y, f), v(b, y, c), v(a, y, c), tint);
    };
    const wallColor = color.clone().multiplyScalar(0.87);
    const repeat = brick ? 1.2 : 1.07;
    const overhang = 0.43;
    const extent = half + overhang;
    const edge = front + overhang;
    const garden = randomAt({ x: house.z, z: house.x });
    const hip = width > 13 && depth > 7 && garden() < 0.42 ? Math.min(depth * 0.38, width * 0.29) : 0;
    const ridge = extent - hip;
    const bushes = batch.surface(materials.maple, true);
    const evergreen = batch.surface(materials.spruce, true);
    function shrub(x: number, z: number, yew: boolean) {
        const foliage = yew ? evergreen : bushes;
        const h = yew ? 1.2 + garden() * 1.1 : 0.62 + garden() * 0.64;
        const tint = yew ? new Color(0x94ad93) : new Color(0xb4aa8d);
        for (let k = 0; k < 15; k++) {
            const a = k * 2.4;
            const u = x + Math.cos(a) * (yew ? 0.36 : 0.71) * garden();
            const w = z + Math.sin(a) * 0.45;
            const dx = Math.sin(a) * 0.76, dz = Math.cos(a) * 0.76;
            const top = h * (0.76 + 0.33 * garden());
            foliage.quad(v(u + dx, -0.04, w + dz), v(u - dx, -0.04, w - dz),
                v(u - dx, top, w + 0.22 - dz), v(u + dx, top, w + 0.22 + dz), tint, 1, 1, 0.12);
        }
    }
    box(0, -2.4, 0, width + 0.05, 2.72, depth + 0.05, masonry);
    for (const side of [-1, 1]) {
        const z = side * front, x = side * half;
        wall.quad(v(-x, 0.3, z), v(x, 0.3, z), v(x, eave, z), v(-x, eave, z),
            color, width / repeat, (eave - 0.3) / repeat, 0.76);
        wall.quad(v(x, 0.3, z), v(x, 0.3, -z), v(x, eave, -z), v(x, eave, z),
            wallColor, depth / repeat, (eave - 0.3) / repeat, 0.77);
        if (hip) {
            const peak = v(ridge * side, height, 0);
            roofTiles.quad(v(extent * side, eave, edge * side), v(extent * side, eave, -edge * side),
                peak, peak, roof, edge / 1.02, Math.hypot(hip, height - eave) / 2.6);
            box((extent - 0.24) * side, eave - 0.17, 0, 0.49, 0.18, edge * 2, cream);
        } else {
            clapboard.quad(v(x, eave, z), v(x, eave, -z), v(x, height, 0), v(x, height, 0),
                paint, 1, height - eave);
        }
        roofTiles.quad(v(-extent * side, eave, edge * side), v(extent * side, eave, edge * side),
            v(ridge * side, height, 0), v(-ridge * side, height, 0), roof,
            extent / 1.02, Math.hypot(edge, height - eave) / 2.6);
        box(0, eave - 0.17, (edge - 0.24) * side, extent * 2, 0.18, 0.49, cream);
        for (const incline of [-1, 1]) {
            const outer = extent * side;
            if (!hip) solid.quad(v(outer, eave - 0.15, edge * incline), v(outer, height - 0.15, 0),
                v(outer, height, 0), v(outer, eave, edge * incline), cream);
            box(x, 0.32, front * incline, 0.11, eave - 0.32, 0.11, soffit);
            const drain = x - 0.18 * side;
            box(drain, 0.25, edge * incline - 0.34 * incline, 0.093, eave - 0.25, 0.09, cream);
            solid.beam(v(drain, 0.28, (front + 0.09) * incline), v(drain, 0.064, (front + 0.54) * incline),
                0.064, 0.064, soffit, 4);
        }
        if (width > 7 && depth > 4) {
            const windows = Math.max(1, Math.floor(depth / 4));
            const sideShutters = garden() < 0.45;
            const landscaped = garden() < 0.68;
            for (let i = 0; i < windows; i++) {
                const z0 = depth * ((i + 0.5) / windows - 0.5);
                if (landscaped) {
                    shrub(x + side, z0, false);
                    if (garden() < 0.45) shrub(x + side, z0 + 1.47, true);
                }
                for (let floor = 0; floor < storeys; floor++) {
                    const y = floor * 2.68 + 1.15;
                    box(x, y - 0.08, z0, 0.14, 1.34, 1.29, cream);
                    const wx = x + 0.076 * side;
                    if (sideShutters) for (const trim of [-1, 1])
                        box(wx, y - 0.06, z0 + trim * 0.81, 0.078, 1.29, 0.31, accent);
                    glass.quad(v(wx, y, z0 + 0.55), v(wx, y, z0 - 0.55),
                        v(wx, y + 1.19, z0 - 0.55), v(wx, y + 1.19, z0 + 0.55),
                        cream.clone().multiplyScalar(0.42 + garden() * 0.76));
                }
            }
        }
    }
    if (width < 7 || depth < 4 || eave < 2.43) return;
    if (random() > 0.39) {
        const x = (random() - 0.5) * width * 0.86;
        box(x, height - 1.8, -0.89, 0.81, 2.61, 0.74, brick ? new Color(0x805240) : masonry);
        box(x, height + 0.8, -0.89, 0.92, 0.13, 0.83, shadow);
    }
    const entrance = drive ? -Math.sign(drive.door) * garageWidth / 2 : 0;
    const bays = clamp(Math.floor((width - garageWidth) / 3), 3, 9);
    const spacing = (width - garageWidth) / bays;
    const slot = Math.floor(bays / 2);
    const door = entrance + (slot - (bays - 1) / 2) * spacing;
    const shuttersOn = random() > 0.28;
    for (let i = 0; i < bays; i++) {
        const x = entrance + (i - (bays - 1) / 2) * spacing;
        if (i !== slot && random() < 0.9) {
            shrub(x, front + (porch ? 2.36 : 0.92), random() < 0.33);
        }
        for (let floor = i === slot ? 1 : 0; floor < storeys; floor++) {
            const y = 0.95 + floor * 2.7;
            const w = Math.min(2.2, spacing * 0.565);
            box(x, y - 0.095, front, w + 0.185, 1.571, 0.19, cream);
            glass.quad(v(x - w / 2, y, front + 0.1), v(x + w / 2, y, front + 0.1),
                v(x + w / 2, y + 1.39, front + 0.1), v(x - w / 2, y + 1.39, front + 0.1), cream);
            box(x, y - 0.14, front + 0.1, w + 0.34, 0.094, 0.19, soffit);
            if (shuttersOn) for (const side of [-1, 1])
                box(x + side * (w / 2 + 0.274), y - 0.036, front + 0.07, 0.32, 1.51, 0.088, accent);
        }
    }
    box(door, 0.309, front, 1.24, 2.135, 0.25, cream);
    box(door, 0.32, front + 0.14, 1.027, 2.04, 0.066, accent);
    box(door, 1.4, front + 0.18, 0.6, 0.72, 0.03, shadow);
    box(door + 0.4, 1.21, front + 0.18, 0.072, 0.154, 0.115, new Color(0xbf9564));
    if (porch) {
        const w = Math.min(7.4, width - garageWidth - 0.2);
        box(door, 0, front + 0.845, w, 0.32, 1.77, masonry);
        box(door, 2.56, front + 0.88, w, 0.19, 1.89, cream);
        roofTiles.quad(v(door - w / 2, 2.75, front + 1.82), v(door + w / 2, 2.75, front + 1.82),
            v(door + w / 2, 3.14, front), v(door - w / 2, 3.14, front), roof, w / 2, 0.85);
        for (const side of [-1, 1]) for (const spacing of [0.2, 0.46]) {
            const x = door + side * w * spacing;
            box(x, 0.32, front + 1.54, 0.19, 2.24, 0.19, cream);
            box(x, 0.32, front + 1.54, 0.33, 0.68, 0.33, masonry);
        }
    }
    box(door, 0, front + (porch ? 1.88 : 0.45), 1.86, 0.164, 0.84, soffit);
    if (drive) {
        const x = drive.door;
        const w = Math.min(drive.width, 5.28);
        const z = front + 0.48;
        box(x, 0.01, front + 0.21, garageWidth, 2.64, 0.51, paint);
        box(x, 0.01, z, w + 0.21, 2.43, 0.16, shadow);
        batch.surface(materials.garage).quad(v(x - w / 2, 0.016, z + 0.11), v(x + w / 2, 0.016, z + 0.11),
            v(x + w / 2, 2.35, z + 0.11), v(x - w / 2, 2.35, z + 0.11), cream);
        const peak = Math.min(4.44, height - 0.08), run = garageWidth / 2 + 0.18;
        const tip = front + 0.91;
        clapboard.quad(v(x - run, 2.628, z), v(x + run, 2.628, z), v(x, peak, z), v(x, peak, z), paint, 1, peak - 2.628);
        for (const side of [-1, 1]) {
            const sideX = x + run * side;
            roofTiles.quad(v(sideX, 2.64, tip), v(sideX, 2.64, front - 3.4),
                v(x, peak, front - 3.4), v(x, peak, tip), roof, 2, 1.55);
            solid.quad(v(sideX, 2.48, tip), v(x, peak - 0.16, tip),
                v(x, peak, tip), v(sideX, 2.64, tip), cream);
            box(x + side * (w / 2 + 0.11), 0.012, z + 0.09, 0.14, 2.44, 0.091, cream);
        }
    }
}

export function houses(textures: Textures, elevation: Elevation) {
    const materials = { ...textures, ...facades(textures) };
    return tiles(lots, 273, (h, batch) => build(h, elevation(h.drive?.front ?? h), batch, materials));
}
