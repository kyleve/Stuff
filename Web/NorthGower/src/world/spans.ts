import { Color, Mesh, Vector3, type Material } from 'three';
import { bridges, deckHeight, type Bridge } from './bridges.ts';
import { Faces } from './geometry.ts';
import { offset } from './roads.ts';
import { Batch } from './tiles.ts';
import type { Textures } from './textures.ts';

function local(bridge: Bridge) {
    return (across: number, along: number, rise = 0) => {
        const p = offset(bridge, bridge.heading, across, along);
        return new Vector3(p.x, deckHeight(bridge, across, along) + rise, p.z);
    };
}

// Both sides of the crown share the centre row. Reuse the terrain
// material so lane paint, wheel shadows and patches carry onto the deck.
export function spans(material: Material, textures: Textures) {
    const tops = new Faces();
    const batch = new Batch();
    const solid = batch.surface();
    const walls = batch.surface(textures.concrete);
    const zinc = new Color(0xb9bec1), edge = new Color(0x73777a);
    const concrete = new Color(1.88, 1.94, 2.06), shadow = new Color(0x473e37);
    const endMark = new Color(0xffb328);
    for (const b of bridges) {
        const v = local(b), half = b.length / 2;
        for (const side of [-1, 1]) {
            const outer = side < 0 ? -b.left : b.right;
            const lane = side * (b.width / 2 + 0.48);
            const at = (z: number) => v(outer, z);
            const count = Math.ceil(b.length / 2.4);
            for (let i = 0; i < count; i++) {
                const start = b.length * i / count - half;
                const end = b.length * (i + 1) / count - half;
                const a = Math.min(0, outer), c = Math.max(0, outer);
                tops.quad(v(a, start), v(c, start), v(c, end), v(a, end), zinc);
                walls.quad(v(outer, start, -0.73), v(outer, end, -0.73), at(end), at(start),
                    concrete, 1.02, 0.33, 0.31);
                solid.quad(v(a, start, -0.73), v(c, start, -0.73), v(c, end, -0.73), v(a, end, -0.73), shadow);
                const curb = (x: number) => {
                    const lo = x - 0.19, hi = x + 0.19;
                    const top = 0.48;
                    for (const u of [lo, hi]) {
                        walls.quad(v(u, start, -0.07), v(u, end, -0.07), v(u, end, top), v(u, start, top),
                            concrete, 1.1, 0.26, 0.61);
                    }
                    solid.quad(v(lo, start, top), v(hi, start, top), v(hi, end, top), v(lo, end, top), zinc);
                    const post = (z: number) => {
                        solid.beam(v(x, z, top), v(x, z, 0.98), 0.069, 0.061, edge, 4);
                        solid.beam(v(x, z, top), v(x, z, top + 0.038), 0.14, 0.14, zinc, 4);
                    };
                    post(start);
                    if (i === count - 1) post(end);
                    for (const y of [0.64, 0.97]) {
                        solid.beam(v(x, start, y), v(x, end, y), 0.069, 0.069, zinc, 5);
                    }
                    for (const z of [start, end]) {
                        if (Math.abs(z) < half - 0.01) continue;
                        solid.quad(v(lo, z), v(hi, z), v(hi, z, top), v(lo, z, top), edge);
                        solid.beam(v(x, z, 0.78), v(x, z, 0.89), 0.071, 0.071, endMark, 6);
                    }
                };
                curb(lane);
                if (Math.abs(outer - lane) > 1.1) curb(outer - 0.19 * side);
            }
            const z = (half - 1.7) * side;
            for (const along of [z, z + 1.03 * side]) {
                walls.quad(v(-b.left, along, -4.65), v(b.right, along, -4.65), v(b.right, along, -0.06),
                    v(-b.left, along, -0.06), concrete, (b.left + b.right) / 3.5, 1.31, 0.27);
            }
            for (const x of [-b.left, b.right]) {
                walls.quad(v(x, z, -4.65), v(x, z + side * 3.3, -4.65), v(x, z + side * 3.3, -0.12),
                    v(x, z, -0.12), concrete, 1.2, 1.6, 0.52);
            }
        }
    }
    const group = batch.group();
    const deck = new Mesh(tops.geometry(), material);
    deck.receiveShadow = deck.castShadow = true;
    group.add(deck);
    return group;
}
