import { Color } from 'three';
import { yard, type Building } from './buildings.ts';
import type { facades } from './facades.ts';
import { buildingFrame } from './geometry.ts';
import type { Textures } from './textures.ts';
import type { Batch } from './tiles.ts';

export type HouseTextures = Textures & ReturnType<typeof facades>;
export const trim = new Color(0xfaf6ec);
export const stone = new Color(0x8e867a);
export const charcoal = new Color(0x363636);

interface Walls {
    x: number;
    z: number;
    width: number;
    depth: number;
    eave: number;
    tint: Color;
    brick?: boolean;
    foundation?: number;
    above?: number;
}

interface Roof extends Walls {
    peak: number;
    roof: Color;
    hip?: number;
    overhang?: number;
    across?: boolean;
}

// The front of a wing is +z. Turn its local frame for a side entrance,
// a perpendicular roof ridge or a row of windows facing a second street.
export function exterior(house: Building, base: number, batch: Batch, materials: HouseTextures) {
    const solid = batch.surface();
    const brick = batch.surface(materials.brick), boards = batch.surface(materials.siding);
    const tiles = batch.surface(materials.shingles), glass = batch.surface(materials.window);
    const frame = (x: number, z: number, yaw = 0) =>
        buildingFrame({ ...yard(house, x, z), yaw: house.yaw + yaw }, base, solid);

    function walls(plan: Walls) {
        const { x, z, width, depth, eave, tint } = plan;
        const sill = plan.above ?? plan.foundation ?? 0.33;
        const { v, box } = frame(x, z);
        const wall = plan.brick ? brick : boards;
        if (plan.above === undefined) box(0, -1.75, 0, width + 0.065, 1.75 + sill, depth + 0.065, stone);
        for (const side of [-1, 1]) {
            const a = side * width / 2, b = side * depth / 2;
            wall.quad(v(-a, sill, b), v(a, sill, b), v(a, eave, b), v(-a, eave, b),
                tint, width / 1.2, (eave - sill) / 1.12, 0.74);
            wall.quad(v(a, sill, b), v(a, sill, -b), v(a, eave, -b), v(a, eave, b),
                tint, depth / 1.2, (eave - sill) / 1.12, 0.74);
            if (!plan.brick) for (const end of [-b, b]) box(a, sill, end, 0.14, eave - sill, 0.14, trim);
        }
    }

    function pitched(plan: Roof) {
        const { x, z, across, peak, eave, tint, roof, hip = 0, overhang = 0.32 } = plan;
        const { v, box } = frame(x, z, across ? Math.PI / 2 : 0);
        const half = (across ? plan.depth : plan.width) / 2;
        const end = (across ? plan.width : plan.depth) / 2;
        const edge = half + overhang, tip = end + overhang, ridge = tip - hip;
        const rise = peak - eave;
        for (const side of [-1, 1]) {
            const lip = edge * side;
            tiles.quad(v(lip, eave, tip), v(lip, eave, -tip), v(0, peak, -ridge), v(0, peak, ridge),
                roof, tip, Math.hypot(rise, edge) / 2.4);
            box(lip - 0.14 * side, eave - 0.18, 0, 0.36, 0.19, tip * 2, trim);
            if (hip) {
                const top = v(0, peak, ridge * side);
                tiles.quad(v(-edge, eave, tip * side), v(edge, eave, tip * side), top, top,
                    roof, edge, Math.hypot(rise, hip) / 2.4);
                box(0, eave - 0.18, (tip - 0.14) * side, edge * 2, 0.19, 0.36, trim);
            } else {
                const front = end * side, top = v(0, peak, front);
                const face = plan.brick ? brick : boards;
                face.quad(v(-half, eave, front), v(half, eave, front), top, top, tint, half * 1.67, rise / 1.12);
                for (const a of [-edge, edge]) {
                    solid.beam(v(a, eave, tip * side), v(0, peak, tip * side), 0.132, 0.132, trim, 4);
                }
                box(0, eave - 0.11, front, half * 2 + 0.1, 0.12, 0.15, trim);
            }
        }
    }

    return { ...frame(0, 0), solid, tiles, glass, frame, walls, pitched };
}

export type Exterior = ReturnType<typeof exterior>;
