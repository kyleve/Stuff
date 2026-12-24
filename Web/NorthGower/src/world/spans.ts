import { Color, Mesh, Vector3, type Material } from 'three';
import { bridges, deckHeight, railOffset, railRange, type Bridge } from './bridges.ts';
import { Faces } from './geometry.ts';
import type { Elevation } from './elevation.ts';
import { reflectionLayer, shadowLayer, viewLayer } from './layers.ts';
import { randomAt } from './random.ts';
import { guardrails } from './highways.ts';
import { clamp, offset, type Pose } from './roads.ts';
import { Batch, tiles } from './tiles.ts';
import type { Textures } from './textures.ts';

const zinc = new Color(0xaeb5b9), edge = new Color(0x687079), bright = new Color(0xd3d4cf);
const green = new Color(0x285648), cap = new Color(0x56927d), seam = new Color(0x393736);
const concrete = new Color(1.76, 1.67, 1.61), shadow = new Color(0x473e37);

function frame(b: Bridge, batch: Batch, textures: Textures) {
    const half = b.length / 2;
    const solid = batch.surface(), walls = batch.surface(textures.concrete);
    const v = (x: number, z: number, rise = 0) => {
        const p = offset(b, b.heading, x, z);
        return new Vector3(p.x, deckHeight(b, x, clamp(z, -half, half)) + rise, p.z);
    };
    // Square sections keep the thin sunlit top edge of the steelwork
    // separate from the darker web, even at driving distance.
    const bar = (x: number, from: number, to: number, width: number, base: number, top: number, colour: Color) => {
        const lo = x - width / 2, hi = x + width / 2;
        const face = (u: number, a: number, w: number, c: number) =>
            solid.quad(v(u, a, base), v(w, c, base), v(w, c, top), v(u, a, top), colour, 1, 1, 0.71);
        face(lo, from, hi, from);
        face(hi, from, hi, to);
        face(hi, to, lo, to);
        face(lo, to, lo, from);
        solid.quad(v(lo, from, top), v(hi, from, top), v(hi, to, top), v(lo, to, top), colour);
    };
    return { b, v, bar, solid, walls, half };
}

type Frame = ReturnType<typeof frame>;

function railing({ b, v, solid, bar, walls }: Frame, side: number) {
    const pickets = b.rail === 'picket';
    const top = pickets ? 0.19 : b.rail === 'parapet' ? 0.73 : b.rail === 'twin' ? 0.55 : 0.16;
    const levels = pickets ? [0.31, 1.08] : b.rail === 'parapet' ? [0.94] :
        b.rail === 'open' ? [0.33, 0.57, 0.81, 1.05] : b.rail === 'twin' ? [0.77, 1.08] : [0.47, 0.76, 1.05];
    const x = railOffset(b, side, 0);
    const range = railRange(b, side);
    const length = range.end - range.start;
    const n = Math.ceil(length / (pickets ? 1.78 : 2.35));
    const rail = pickets ? green : zinc;
    for (let i = 0; i <= n; i++) {
        const start = range.start + i * length / n;
        const end = range.start + (i + 1) * length / n;
        const terminal = i === 0 || i === n;
        const width = terminal && pickets ? 0.18 : 0.072;
        bar(x, start - width, start + width, width * 1.8, top - 0.03, 1.08, pickets ? green : edge);
        bar(x, start - 0.13, start + 0.13, 0.24, top, top + 0.038, rail);
        if (terminal) {
            bar(x, start - 0.03, start + 0.03, 0.38, 0, top, edge);
            if (pickets) {
                bar(x, start - 0.25, start + 0.25, 0.44, -0.02, 0.99, new Color(0x958f81));
                bar(x, start - 0.29, start + 0.29, 0.51, 0.99, 1.07, bright);
            }
        }
        if (i === n) break;
        const lo = x - 0.19, hi = x + 0.19;
        const tint = concrete.clone().multiplyScalar(0.84 + 0.14 * Math.sin(i * 4.33));
        for (const u of [lo, hi]) {
            walls.quad(v(u, start, -0.04), v(u, end, -0.04), v(u, end, top), v(u, start, top), tint, 0.68, 0.2, 0.73);
        }
        solid.quad(v(lo, start, top), v(hi, start, top), v(hi, end, top), v(lo, end, top), new Color(0xbcb6a9));
        bar(x, start, start + 0.014, 0.386, 0.01, top + 0.002, edge);
        if (pickets) {
            const count = Math.ceil((end - start) / 0.158);
            for (let j = 1; j < count; j++) {
                const z = start + j * (end - start) / count;
                bar(x, z - 0.019, z + 0.019, 0.038, 0.31, 1.08, green);
            }
            bar(x, start, end, 0.164, 1.105, 1.144, cap);
        }
        for (const y of levels) {
            const h = pickets ? 0.04 : levels.length > 2 ? 0.049 : 0.072;
            const centre = x - side * (pickets ? 0.02 : 0.08);
            bar(centre, start, end, 0.114, y - h, y + h, rail);
            if (!pickets) {
                const lip = centre - side * 0.057;
                solid.beam(v(lip, start + 0.04, y), v(lip - side * 0.017, start + 0.04, y), 0.022, 0.019, edge);
            }
        }
    }
}

type RailPost = (out: number, rise: number) => Vector3;

function post(solid: Faces, at: RailPost) {
    solid.beam(at(0.066, -1.36), at(0.066, 0.76), 0.078, 0.078, edge, 4);
    solid.beam(at(-0.03, 0.62), at(-0.071, 0.62), 0.026, 0.026, bright);
}

// A rolled edge leaves a narrow glint above the weathered steel.
function steel(solid: Faces, from: RailPost, to: RailPost) {
    const origin = from(0, 0);
    const metal = zinc.clone().multiplyScalar(0.49 + randomAt(origin)() * 0.26);
    const folds = [0.015, -0.081, -0.023, -0.081, 0.015];
    solid.quad(from(0.015, 0.782), to(0.015, 0.782), to(0.058, 0.785), from(0.058, 0.785), zinc);
    for (let j = 1; j < folds.length; j++) {
        const p = (at: RailPost, f: number) => at(folds[f], 0.45 + f * 0.083);
        solid.quad(p(from, j - 1), p(to, j - 1), p(to, j), p(from, j), j % 2 ? edge : metal, 1, 1, j === 2 ? 0.76 : 0.89);
    }
}

function guard({ b, v, solid }: Frame, side: number, direction: number) {
    const run = direction < 0 ? b.approach : b.exit;
    if (!run) return;
    const { start, end } = railRange(b, side);
    const n = Math.ceil(run / 2.05);
    const at = (i: number): RailPost => {
        const z = (direction < 0 ? start : end) + direction * run * i / n;
        const x = railOffset(b, side, z);
        return (out, rise) => v(x + side * out, z, rise - 0.075 * i / n);
    };
    for (let i = 0; i <= n; i++) {
        post(solid, at(i));
        if (i) steel(solid, at(i - 1), at(i));
    }
}

export function roadsideRails(elevation: Elevation) {
    const yellow = new Color(0xffba20);
    return tiles(guardrails, 267, (bay, batch) => {
        const solid = batch.surface();
        // The verge falls away below the posts. Set the top of the
        // steel from the paved shoulder so a ditch cannot pull it down.
        const support = (p: Pose): RailPost => {
            const shoulder = offset(p, p.heading, -1.83 * bay.side);
            const base = Math.max(elevation(p), elevation(shoulder) - 0.06);
            return (out, rise) => {
                const q = offset(p, p.heading, out * bay.side);
                return new Vector3(q.x, base + rise, q.z);
            };
        };
        const end = (at: RailPost) => {
            solid.quad(at(-0.18, 0.36), at(0.22, 0.36), at(0.22, 0.91), at(-0.18, 0.91), yellow);
            solid.beam(at(-0.16, 0.39), at(0.2, 0.88), 0.062, 0.062, seam, 4);
        };
        const a = support(bay.a), b = support(bay.b);
        post(solid, a);
        steel(solid, a, b);
        if (bay.first) end(a);
        if (bay.last) {
            post(solid, b);
            end(b);
        }
    });
}

// Both sides of the crown share the centre row and the pavement shader.
export function spans(material: Material, textures: Textures) {
    const tops = new Faces();
    const batch = new Batch();
    for (const b of bridges) {
        const bridge = frame(b, batch, textures);
        const { half, solid, walls, v } = bridge;
        const count = Math.ceil(b.length / 2.4);
        for (const side of [-1, 1]) {
            const outer = side < 0 ? -b.left : b.right;
            const a = Math.min(0, outer), c = Math.max(0, outer);
            for (let i = 0; i < count; i++) {
                const start = b.length * i / count - half;
                const end = b.length * (i + 1) / count - half;
                tops.quad(v(a, start), v(c, start), v(c, end), v(a, end), zinc);
                walls.quad(v(outer, start, -0.73), v(outer, end, -0.73), v(outer, end), v(outer, start),
                    concrete, 1.02, 0.33, 0.31);
                solid.quad(v(a, start, -0.73), v(c, start, -0.73), v(c, end, -0.73), v(a, end, -0.73), shadow);
            }
            railing(bridge, side);
            for (const direction of [-1, 1]) {
                guard(bridge, side, direction);
                const z = (half - 0.69) * direction;
                solid.quad(v(a, z, 0.012), v(c, z, 0.012), v(c, z + 0.064, 0.012), v(a, z + 0.064, 0.012), seam);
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
    // Only the asphalt samples the road mirror. The railings and
    // abutments stay on layer zero so the mirror can still see them.
    deck.layers.set(viewLayer);
    deck.layers.enable(reflectionLayer);
    deck.layers.enable(shadowLayer);
    deck.receiveShadow = deck.castShadow = true;
    group.add(deck);
    return group;
}
