import { Color, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { gardens } from './frontGardens.ts';
import type { Faces } from './geometry.ts';
import { grain } from './outfall.ts';
import { randomAt } from './random.ts';
import { bearing, distance, offset, type Point } from './roads.ts';
import { tiles } from './tiles.ts';
import type { Textures } from './textures.ts';

type Site = typeof gardens[number];

// Small, staggered pavers follow the crown of the drive. A single plane
// across its full width would cut into the crest or float at the sides.
function paving(site: Site, base: Elevation, stones: Faces) {
    const { band, width, heading } = site;
    if (!band) return;
    const random = randomAt(site);
    const side = width / 2;
    const slab = (s: number, d: number, length: number, span: number, border: boolean) => {
        const shade = (border ? 0.56 : 0.84) * (0.86 + 0.36 * random());
        const tint = new Color(1.04, 1.08, 1.17).multiplyScalar(shade);
        const corner = (x: number, z: number) => {
            const p = offset(site, heading, d + x, s + z);
            return new Vector3(p.x, base(p) + 0.014, p.z);
        };
        stones.quad(corner(0.006, 0.006), corner(span - 0.006, 0.006),
            corner(span - 0.006, length - 0.006), corner(0.006, length - 0.006), tint);
    };
    const start = band.start + band.depth;
    const count = Math.ceil((site.length - start) / 0.32);
    const size = (site.length - start) / count;
    for (let j = 0; j < count; j++) {
        for (const d of [-side, side - 0.18]) slab(start + size * j, d, size, 0.18, true);
    }
    const rows = Math.round(band.depth / 0.178);
    const step = band.depth / rows;
    const span = width / 16;
    for (let i = 0; i < rows; i++) {
        for (let j = 0; j < 16 + i % 2; j++) {
            const d = (j - 0.5 * (i % 2)) * span;
            slab(band.start + i * step, Math.max(d, 0) - side, step,
                Math.min(width, d + span) - Math.max(0, d), !i || i === rows - 1);
        }
    }
}

// A chipped bevel catches light at the top of each block. On a slope
// the upper corner of a stone can sit well above its downhill foot.
function block(stones: Faces, centre: Point, heading: number, width: number, length: number,
    top: number, height: number, shade: number) {
    const random = randomAt(centre);
    const bevel = Math.min(0.058, 0.24 * height);
    const corners = [[-1, -0.75], [-0.71, -1], [0.2, -1], [0.83, -1], [1, -0.76], [1, 0.32],
        [1, 0.78], [0.79, 1], [0.06, 1], [-0.76, 1], [-1, 0.81], [-1, -0.13]];
    const tint = new Color(0.62 + 0.18 * random(), 0.83, 1.23).multiplyScalar(shade);
    const ring = corners.map(([u, v]) => {
        const p = offset(centre, heading, u * width * (0.434 + random() * 0.136), v * length * (0.461 + random() * 0.077));
        const foot = new Vector3(p.x, top - height, p.z);
        const shoulder = new Vector3(p.x, top - bevel * (0.48 + random() * 1.43), p.z);
        const q = offset(p, heading, -u * bevel * (0.7 + random()), -v * bevel * (0.57 + random()));
        return { foot, shoulder, edge: new Vector3(q.x, top + (random() - 0.5) * bevel * 0.79, q.z) };
    });
    const mid = new Vector3(centre.x, top + bevel * 0.43, centre.z);
    for (let i = 0; i < ring.length; i++) {
        const a = ring[i], b = ring[(i + 1) % ring.length];
        stones.quad(a.foot, b.foot, b.shoulder, a.shoulder, tint, 1, 1, 0.47);
        stones.quad(a.shoulder, b.shoulder, b.edge, a.edge, tint, 1, 1, 0.94);
        stones.quad(a.edge, b.edge, mid, mid, tint);
    }
}

function retainingWall(wall: Site['walls'][number], base: Elevation, stones: Faces) {
    const { a, depth, width } = wall;
    const heading = -wall.yaw;
    const random = randomAt(a);
    // The survey traces each run with the high side on the right.
    // Step the cap with that bank and bury the last course in the ditch.
    const cap = (s: number) => base(offset(a, heading, width * 0.51, s)) + 0.053;
    for (let start = 0; start < depth - 0.001;) {
        let length = 0.52 + random() * 0.91;
        if (start + length + 0.42 > depth) length = depth - start;
        const mid = start + length * 0.5;
        const top = Math.max(cap(start), cap(mid), cap(start + length));
        const foot = Math.min(...[start, mid, start + length].map(s => base(offset(a, heading, -width * 0.55, s))));
        const centre = offset(a, heading, 0, mid);
        const rows = Math.max(1, Math.ceil((top - foot + 0.063) / 0.31));
        for (let j = 0; j < rows; j++) {
            const level = top - j * 0.31;
            const shade = (1.0 - 0.14 * j) * (0.65 + random() * 0.6);
            block(stones, centre, heading, width, length - 0.011, level, 0.315, shade);
        }
        start += length;
    }
}

// Low planting is missing from the tree survey. Scatter arching leaves
// near the rim of the bed, leaving space around the measured shrubs.
function perennials(bed: Site['beds'][number], base: Elevation, foliage: Faces) {
    const random = randomAt(bed);
    const flower = new Color(random() < 0.5 ? 0xefbb59 : 0xf7ead6);
    for (let i = 0; i < 23; i++) {
        const angle = i * 2.4, fraction = 0.41 + 0.38 * random();
        const p = offset(bed, bed.heading, bed.radius * fraction * Math.cos(angle), bed.length * fraction * Math.sin(angle));
        const y = base(p);
        const foot = new Vector3(p.x, y - 0.016, p.z);
        const size = 0.18 + 0.25 * random();
        const leaf = new Color(0x65742c).lerp(new Color(0x8a9b58), random());
        for (let j = 0; j < 20; j++) {
            const a = j * 2.4 + angle;
            const reach = size * (0.35 + 0.63 * random());
            const h = size * (1.27 - 0.61 * reach / size);
            const point = (right: number, along: number, height: number) => {
                const q = offset(p, a, right * size, along * reach);
                return new Vector3(q.x, y + height * h, q.z);
            };
            const left = point(-0.086, 0.47, 0.82), right = point(0.086, 0.47, 0.8);
            const tip = point(0, 1, 0.48 + 0.39 * random());
            const fold = point(0, 0.48, 0.94);
            foliage.quad(foot, right, tip, fold, leaf, 1, 1, 0.15);
            foliage.quad(foot, fold, tip, left, leaf, 1, 1, 0.22);
        }
        if (i % 3) continue;
        for (let j = 0; j < 9; j++) {
            const head = foot.clone().add(new Vector3((random() - 0.5) * 0.39,
                size * (1.17 + 0.45 * random()), (random() - 0.5) * 0.39));
            foliage.beam(foot, head, 0.005, 0.002, leaf, 3);
            const axis = new Vector3(random() - 0.5, 0.68, random() - 0.5).multiplyScalar(0.024);
            foliage.beam(head, head.clone().add(axis), 0.013, 0.034, flower, 6);
            foliage.beam(head.clone().addScaledVector(axis, 1.36), head.clone().add(axis), 0.009, 0.034, flower, 6);
        }
    }
}

export function gardenStone(textures: Pick<Textures, 'concrete' | 'rock' | 'rockNormal'>, base: Elevation) {
    return tiles(gardens, 120, (site, batch) => {
        const stones = batch.surface(textures.rock);
        paving(site, base, batch.surface(textures.concrete));
        for (const wall of site.walls) retainingWall(wall, base, stones);
        for (const bed of site.beds) {
            perennials(bed, base, batch.surface());
            const count = Math.round(2 * Math.PI * Math.sqrt(bed.radius * bed.length) / 0.38);
            const at = (t: number) => offset(bed, bed.heading, bed.radius * Math.cos(t), bed.length * Math.sin(t));
            for (let i = 0; i < count; i++) {
                const t = i * Math.PI * 2 / count, p = at(t), next = at(t + 2 * Math.PI / count);
                const turn = bearing(at(t - 0.05), at(t + 0.05));
                const span = distance(next, p);
                block(stones, p, turn, 0.179, span, base(p) + 0.09, 0.21, 0.87 + randomAt(p)() * 0.34);
            }
        }
    }, material => grain(material, textures));
}
