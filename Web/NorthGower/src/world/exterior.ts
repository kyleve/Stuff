import { Color } from 'three';
import { yard, type Building } from './buildings.ts';
import type { Footprint } from './footprints.ts';
import type { facades } from './facades.ts';
import { roofPanels, type Pitch } from './roofs.ts';
import { buildingFrame, type Faces } from './geometry.ts';
import type { Textures } from './textures.ts';
import type { Batch } from './tiles.ts';

export type HouseTextures = Textures & ReturnType<typeof facades>;
export const trim = new Color(0xfaf6ec);
export const steel = new Color(0xb8babc);
export const stone = new Color(0x8e867a);
export const charcoal = new Color(0x363636);

interface Walls {
    x: number;
    z: number;
    width: number;
    depth: number;
    eave: number;
    tint: Color;
    masonry?: 'brick' | 'limestone' | 'concrete';
    base?: { foundation: number } | { storey: number };
}

interface Roof extends Walls, Pitch {
    cover?: Faces;
    joinedRear?: boolean;
}

// The front of a wing is +z. Turn its local frame for a side entrance,
// a perpendicular roof ridge or a row of windows facing a second street.
export function exterior(house: Building, base: number, batch: Batch, materials: HouseTextures) {
    const solid = batch.surface();
    const boards = batch.surface(materials.siding);
    function cladding({ masonry }: Walls) {
        if (!masonry) return { face: boards, repeatX: 1.2, repeatY: 1.12 };
        const size = masonry === 'limestone' ? 3.6 : masonry === 'concrete' ? 2.65 : 1.2;
        return { face: batch.surface(materials[masonry]), repeatX: size, repeatY: masonry === 'brick' ? 1.12 : size };
    }
    const tiles = batch.surface(materials.shingles), glass = batch.surface(materials.window);
    const shop = batch.surface(materials.shop);
    const frame = (x: number, z: number, yaw = 0) =>
        buildingFrame({ ...yard(house, x, z), yaw: house.yaw + yaw }, base, solid);

    function sheetWalls(p: Footprint, height: number, colour: Color, sheets: Faces) {
        const { v, box } = frame(p.x, p.z, p.yaw);
        box(0, -0.91, 0, p.width + 0.04, 1.05, p.depth + 0.04, steel);
        box(0, height - 0.09, 0, p.width + 0.09, 0.16, p.depth + 0.1, steel);
        for (const s of [-1, 1]) {
            const a = s * p.width / 2, z = s * p.depth / 2;
            sheets.quad(v(-a, 0.11, z), v(a, 0.11, z), v(a, height, z), v(-a, height, z),
                colour, p.width / 2.37, height / 3.8, 0.65);
            sheets.quad(v(a, 0.11, z), v(a, 0.11, -z), v(a, height, -z), v(a, height, z),
                colour, p.depth / 2.37, height / 3.8, 0.65);
        }
    }

    function walls(plan: Walls) {
        const { x, z, width, depth, eave, tint } = plan;
        const base = plan.base ?? { foundation: 0.33 };
        const sill = 'storey' in base ? base.storey : base.foundation;
        const { v, box } = frame(x, z);
        const { face: wall, repeatX, repeatY } = cladding(plan);
        if ('foundation' in base) box(0, -1.75, 0, width + 0.065, 1.75 + sill, depth + 0.065, stone);
        for (const side of [-1, 1]) {
            const a = side * width / 2, b = side * depth / 2;
            wall.quad(v(-a, sill, b), v(a, sill, b), v(a, eave, b), v(-a, eave, b),
                tint, width / repeatX, (eave - sill) / repeatY, 0.74);
            wall.quad(v(a, sill, b), v(a, sill, -b), v(a, eave, -b), v(a, eave, b),
                tint, depth / repeatX, (eave - sill) / repeatY, 0.74);
            if (!plan.masonry) for (const end of [-b, b]) box(a, sill, end, 0.14, eave - sill, 0.14, trim);
        }
    }

    function pitched(plan: Roof) {
        const { x, z, across, peak, eave, tint } = plan;
        const { v, box } = frame(x, z, across ? Math.PI / 2 : 0);
        const { half, end, edge, tip, shift, rise, overhang } = roofPanels(plan, v, plan.cover ?? tiles);
        for (const side of [-1, 1]) {
            const fascia = overhang + 0.06;
            box((edge - fascia / 2) * side, eave - 0.18, 0, fascia, 0.19, tip * 2, trim);
            if (plan.hip) {
                box(0, eave - 0.18, (tip - fascia / 2) * side, edge * 2, 0.19, fascia, trim);
            } else if (side > 0 || !plan.joinedRear) {
                const front = end * side, top = v(shift, peak, front);
                const { face, repeatX, repeatY } = cladding(plan);
                face.quad(v(-half, eave, front), v(half, eave, front), top, top,
                    tint, half * 2 / repeatX, rise / repeatY, 1, side < 0 ? 'reverse' : 'front');
                for (const a of [-edge, edge]) {
                    // The rake board sits under the shingles and the
                    // soffit closes the gap back to the wall.
                    const lip = tip * side;
                    solid.quad(v(a, eave - 0.18, lip), v(shift, peak - 0.18, lip),
                        v(shift, peak, lip), v(a, eave, lip), trim);
                    solid.quad(v(a, eave - 0.18, lip), v(shift, peak - 0.18, lip),
                        v(shift, peak - 0.18, front), v(a, eave - 0.18, front), trim);
                }
                box(0, eave - 0.11, front, half * 2 + 0.1, 0.12, 0.15, trim);
            }
        }
    }

    // A truncated hip ends at a small level deck. The four slopes
    // need the same seam spacing on the long and short edges.
    function clippedHip(plan: Roof, deckWidth: number, deckDepth: number) {
        const { x, z, eave, peak, roof, cover = tiles, overhang = 0.32 } = plan;
        const { v, box } = frame(x, z);
        const w = plan.width / 2 + overhang, d = plan.depth / 2 + overhang;
        const u = deckWidth / 2, t = deckDepth / 2;
        for (const s of [-1, 1]) {
            cover.quad(v(-s * w, eave, s * d), v(s * w, eave, s * d), v(s * u, peak, s * t), v(-s * u, peak, s * t),
                roof, { span: w, inset: (w - u) / 2 }, Math.hypot(peak - eave, d - t) / 2.4);
            cover.quad(v(s * w, eave, s * d), v(s * w, eave, -s * d), v(s * u, peak, -s * t), v(s * u, peak, s * t),
                roof, { span: d, inset: (d - t) / 2 }, Math.hypot(peak - eave, w - u) / 2.4);
            box(0, eave - 0.2, (d - 0.17) * s, w * 2, 0.21, 0.4, trim);
            box((w - 0.17) * s, eave - 0.2, 0, 0.4, 0.21, d * 2, trim);
        }
        box(0, peak - 0.08, 0, deckWidth + 0.15, 0.16, deckDepth + 0.15, stone);
    }

    function sash(x: number, y: number, z: number, width: number, height: number, turn = 0, surround = trim) {
        const { v, box } = frame(x, z, turn);
        const end = width / 2;
        box(0, y - 0.075, 0, width + 0.16, height + 0.15, 0.16, surround);
        box(0, y - 0.13, 0.067, width + 0.31, 0.1, 0.18, stone);
        glass.quad(v(-end, y, 0.092), v(end, y, 0.092), v(end, y + height, 0.092), v(-end, y + height, 0.092),
            trim, 1, 1, 0.65);
    }

    function entrance(x: number, y: number, z: number, tint: Color, turn = 0) {
        const { box } = frame(x, z, turn);
        box(0, y - 0.04, 0, 1.18, 2.32, 0.21, trim);
        box(0, y, 0.12, 0.99, 2.15, 0.07, tint);
        box(0, y + 0.89, 0.16, 0.75, 1.1, 0.033, charcoal);
        for (const side of [-1, 1]) box(side * 0.2, y + 0.15, 0.166, 0.35, 0.59, 0.04, tint);
        box(0.407, y + 0.88, 0.19, 0.053, 0.16, 0.09, stone);
    }

    function steps(x: number, top: number, z: number, width: number, turn = 0) {
        const { box } = frame(x, z, turn);
        const count = Math.max(2, Math.ceil(top / 0.17));
        for (let i = 0; i < count; i++) {
            box(0, -0.61, 0.16 + i * 0.31, width, 0.61 + top * (1 - i / count), 0.32, stone);
        }
    }

    function railing(x: number, y: number, z: number, width: number, tint: Color, turn = 0) {
        const { box } = frame(x, z, turn);
        const count = Math.ceil(width / 0.195);
        for (let i = 0; i <= count; i++) {
            const size = i === 0 || i === count ? 0.094 : 0.046;
            box(width * (i / count - 0.5), y, 0, size, 0.88, size, tint);
        }
        box(0, y + 0.865, 0, width + 0.1, 0.076, 0.13, tint);
        box(0, y + 0.079, 0, width + 0.05, 0.06, 0.081, tint);
    }

    function canopy(x: number, y: number, z: number, width: number, depth: number, rise: number, tint: Color, turn = 0) {
        const { box, v } = frame(x, z, turn);
        const w = width / 2;
        tiles.quad(v(-w, y, depth), v(w, y, depth), v(w, y + rise, 0), v(-w, y + rise, 0),
            tint, width / 1.93, depth / 1.84);
        box(0, y - 0.14, depth, width, 0.16, 0.13, trim);
        for (const side of [-w, w]) {
            solid.quad(v(side, y, depth), v(side, y + rise, 0),
                v(side, y - 0.14, 0), v(side, y - 0.14, depth), trim);
        }
    }

    return { ...frame(0, 0), fixtures: batch.fixtures, solid, tiles, glass, shop, boards, frame, walls, sheetWalls, pitched, clippedHip, sash, entrance, steps, railing, canopy };
}

export type Exterior = ReturnType<typeof exterior>;
