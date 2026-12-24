import { Color, type Texture } from 'three';
import { charcoal, trim, type Exterior } from './exterior.ts';
import { lumberPlan } from './floorPlans.ts';
import { shopFront, signboard } from './shopFront.ts';
import type { Batch } from './tiles.ts';

const steel = new Color(0xb8babc), paper = new Color(1.11, 1.12, 1.11);
const red = new Color(0xa82e2e), oxide = new Color(0x953d36), shade = new Color(0x642226);

export function lumberSigns() {
    const sign = (label: string, width: number) => signboard(label, '#fff8eb', '#ae2626', width);
    return { name: sign('Perkins Lumber', 7.1), yard: sign('LUMBER', 4.2), stock: sign('HARDWARE', 5.8) };
}

export function lumberYard(b: Exterior, batch: Batch, signs: ReturnType<typeof lumberSigns>, metal: Texture) {
    const { box, v, solid } = b;
    const sheets = batch.surface(metal);
    const { barn, leanTo, shop, entry } = lumberPlan;

    function siding(p: typeof barn, height: number, colour: Color) {
        const { v, box } = b.frame(p.x, p.z, p.yaw);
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
    const eave = 5.71;
    siding(shop, shop.height, paper);
    siding(entry, entry.height, paper);
    siding(leanTo, leanTo.height, oxide);
    siding(barn, eave, oxide);
    const shed = b.frame(barn.x, barn.z, barn.yaw);
    for (const s of [-1, 1]) {
        const { v } = shed;
        const a = s * (barn.width / 2 + 0.36), z = s * (barn.depth / 2 + 0.29);
        const peak = v(0, barn.height, z);
        sheets.quad(v(a, eave, z), v(a, eave, -z), v(0, barn.height, -z), peak, steel, 9.6, 1.6);
        sheets.quad(v(-a, eave, z), v(a, eave, z), peak, peak, oxide, 4.1, 0.64);
        for (const x of [-a, a]) solid.beam(v(x, eave, z), peak, 0.101, 0.084, steel, 4);
    }
    shed.box(4.74, 0.12, 3.1, 0.24, 4.49, 6.8, shade);
    for (const z of [1.42, 4.78]) shed.box(4.87, 0.12, z, 0.085, 4.4, 3.31, oxide);
    shed.box(4.85, 4.59, 3.1, 0.45, 0.16, 7.14, steel);

    // The broad fascia tilts out over the sidewalk. The smaller sign
    // beside the door stands proud of both the awning and the roofline.
    sheets.quad(v(-12.89, 3.12, 19.42), v(7.36, 3.12, 19.42),
        v(7.36, 4.52, 19.42), v(-12.89, 4.52, 19.42), paper, 8.5, 0.4);
    box(-2.77, 4.47, 19.42, 20.34, 0.12, 0.3, trim);
    box(-2.77, 2.35, 20.1, 20.39, 0.17, 1.57, steel);
    solid.quad(v(-12.96, 2.38, 20.89), v(7.42, 2.38, 20.89),
        v(7.42, 3.45, 19.43), v(-12.96, 3.45, 19.43), red);
    for (const x of [-12.96, 7.42]) {
        const top = v(x, 3.45, 19.43);
        solid.quad(v(x, 2.38, 19.43), v(x, 2.38, 20.89), top, top, red);
    }
    for (const [x, width, label] of [[-9.68, 4.31, signs.yard], [-3, 6.8, signs.name], [3.97, 5.01, signs.stock]] as const) {
        const a = x - width / 2, c = x + width / 2;
        batch.surface(label).quad(v(a, 2.46, 20.83), v(c, 2.46, 20.83), v(c, 3.35, 19.64), v(a, 3.35, 19.64), trim);
    }
    shopFront(b, 8.4, 20.43, 1.8, 0.05, 2.57, 2, steel, true);
    shopFront(b, 11.17, 20.43, 2.92, 0.63, 2.58, 2, trim);
    box(10.24, 2.69, 20.65, 6.32, 2.68, 0.72, red);
    box(10.24, 5.32, 20.68, 6.46, 0.17, 0.94, shade);
    batch.surface(signs.name).quad(v(7.43, 3.24, 21.05), v(13.05, 3.24, 21.05),
        v(13.05, 4.93, 21.05), v(7.43, 4.93, 21.05), trim);

    const side = b.frame(13.17, 13.58, Math.PI / 2);
    side.box(0, 2.88, 0.092, 13.76, 1.18, 0.21, red);
    batch.surface(signs.name).quad(side.v(-5.87, 2.93, 0.23), side.v(1.58, 2.93, 0.23),
        side.v(1.58, 3.98, 0.23), side.v(-5.87, 3.98, 0.23), trim);
    b.sash(13.19, 0.97, 17.59, 1.49, 1.01, Math.PI / 2);
    for (const z of [6.96, 20.06]) box(13.23, 0, z, 0.16, 3.57, 0.12, steel);
    for (const z of [8.56, 9.65, 10.73]) {
        solid.beam(v(13.68, -0.19, z), v(13.68, 0.82, z), 0.082, 0.076, charcoal, 8);
    }
}
