import { Color, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { randomAt } from './random.ts';
import { buildings, clearOfBuildingsAndDrives } from './buildings.ts';
import { crossingAt } from './bridges.ts';
import { shore } from './waterways.ts';
import { ditches, trees } from './neighbourhood.ts';
import { bearing, distance, nearPavement, offset, type Pose } from './roads.ts';
import { canvas, canvasMap, type Textures } from './textures.ts';
import { crossing } from './traffic.ts';
import { tiles } from './tiles.ts';
import { onWalkway } from './walkways.ts';

function leafTexture() {
    const ctx = canvas(96, 96);
    const shape = new Path2D('M47 94L45 75 23 79 26 70 2 51 9 49 6 33 22 38 26 32 34 46 28 12 39 17 48 2 57 17 68 12 62 46 70 32 74 38 90 33 87 49 94 51 70 70 73 79 51 75 49 94Z');
    ctx.fillStyle = '#63523a';
    ctx.translate(4, 1);
    ctx.fill(shape);
    ctx.translate(-4, -1);
    const veins = ctx.createLinearGradient(18, 28, 71, 80);
    veins.addColorStop(0, '#fff8dc');
    veins.addColorStop(1, '#bfa28a');
    ctx.fillStyle = veins;
    ctx.fill(shape);
    ctx.lineWidth = 1.8;
    ctx.strokeStyle = '#977c68';
    ctx.stroke(new Path2D('M48 78 L48 14 M48 71 L17 43 M48 71 L79 43'));
    return canvasMap(ctx);
}

const colors = [0xc26931, 0xd69e46, 0xf6b332, 0x985d3b, 0xd4491c, 0xe3b565, 0x96602a].map(c => new Color(c));

// Put the open end of a corrugated pipe on each low bank, just past the
// driveway fill. Shallow swales need no exposed metal at ground level.
function culverts(elevation: Elevation) {
    const metal = new Color(0x8a8981), rim = new Color(0xbcb5a3), inside = new Color(0x1d1913);
    return tiles(buildings.filter(h => h.style && h.drive), 122, (h, batch) => {
        const { kerb, front, width } = h.drive!;
        const heading = bearing(kerb, front);
        const solid = batch.surface();
        for (const side of [1, -1]) {
            const edge = side * (width / 2 + 1.2);
            let depth = 0, level = 0, along = 0;
            for (let d = 1.5; d < 6; d += 0.25) {
                const low = elevation(offset(kerb, heading, edge, d));
                const drop = elevation(offset(kerb, heading, 0, d)) - low;
                if (drop > depth) {
                    depth = drop;
                    level = low;
                    along = d;
                }
            }
            if (depth < 0.24) continue;
            const radius = Math.min(0.236, depth * 0.46);
            const v = (inset: number, angle = 0, r = 0) => {
                const p = offset(kerb, heading, edge - inset * side, along + Math.sin(angle) * r);
                return new Vector3(p.x, level + radius * 0.72 + Math.cos(angle) * r, p.z);
            };
            solid.beam(v(0), v(1.4), radius, radius, metal, 16);
            for (let x = 0; x < 0.94; x += 0.086) {
                solid.beam(v(x), v(x + 0.03), radius + 0.012, radius + 0.012, rim, 16);
            }
            for (let i = 0; i < 16; i++) {
                const a = i * Math.PI / 8, b = (i + 1) * Math.PI / 8;
                const r = radius - 0.015;
                solid.quad(v(0, a, radius), v(0, b, radius), v(0, b, r), v(0, a, r), rim);
                solid.quad(v(0, a, r), v(0, b, r), v(0.19), v(0.19), inside);
            }
        }
    });
}

export function verges(textures: Textures, elevation: Elevation) {
    const maple = leafTexture();
    const patches: (Pose & { bank?: number })[] = [];
    for (const line of ditches) {
        for (let i = 1; i < line.length; i++) {
            const a = line[i - 1], b = line[i];
            const heading = bearing(a, b), length = distance(a, b);
            const random = randomAt(a);
            for (let d = random() * 0.65; d < length; d += 0.4 + random() * 0.7) {
                patches.push({ ...offset(a, heading, random() - 0.5, d), heading });
            }
        }
    }
    // Walk the bank, varying the density along the waterline. Water is
    // left of each survey edge. Keep the roots out of deep water.
    for (const { a, b, heading, length } of shore) {
        const random = randomAt(a);
        for (let d = random() * 0.55; d < length; d += 0.24 + random() ** 3 * 1.26) {
            const p = offset(a, heading, -0.79 + random() ** 1.55 * 1.73, d);
            patches.push({ ...p, heading, bank: a.y + (b.y - a.y) * d / length });
        }
    }
    const shoulders = tiles(patches, 149, (p, batch) => {
        const wet = p.bank !== undefined;
        if (p.bank !== undefined) {
            const rise = elevation(p) - p.bank;
            if (crossingAt(p) || rise < -0.23 || rise > 0.66) return;
        }
        if (distance(p, crossing) < 32 || nearPavement(p, 0.43) || onWalkway(p) || !clearOfBuildingsAndDrives(p)) return;
        const random = randomAt(p);
        const bed = batch.surface(textures.reeds, true);
        const tint = new Color(wet ? 0x899c61 : 0xcbd8ab).multiplyScalar(0.81 + random() * 0.6);
        const scale = wet ? 0.84 + random() * 0.91 : 1;
        for (let i = 0; i < 4; i++) {
            const root = offset(p, p.heading, random() * 0.68 - 0.34, random() * 0.73 - 0.36);
            const half = 0.3 + random() * 0.39;
            const angle = p.heading + random() * 1.6 - 0.8;
            const a = offset(root, angle, 0, -half), b = offset(root, angle, 0, half);
            const height = half * (0.28 + random() * 0.69) * scale;
            const ay = elevation(a), by = elevation(b);
            const slope = (random() - 0.5) * height * (wet ? 0.86 : 1.86);
            const lean = offset({ x: 0, z: 0 }, angle, (random() - 0.5) * height);
            bed.quad(new Vector3(a.x, ay - height * 0.36, a.z), new Vector3(b.x, by - height * 0.36, b.z),
                new Vector3(b.x + lean.x, by + height + slope, b.z + lean.z),
                new Vector3(a.x + lean.x, ay + height - slope, a.z + lean.z), tint, 1, 1, wet ? 0.47 : 0.96);
        }
        if (wet && random() < 0.19) {
            const solid = batch.surface();
            const stalk = new Color(0x8b823b), head = new Color(0x4b2b1b);
            for (let i = 0; i < 7; i++) {
                const root = offset(p, random() * 6.28, random() * 0.49);
                const y = elevation(root) - 0.084;
                const a = new Vector3(root.x, y, root.z);
                const b = a.clone().add(new Vector3(random() * 0.25 - 0.13, 0.71 + random() * 0.47, random() * 0.28 - 0.14));
                solid.beam(a, b, 0.007, 0.004, stalk, 3);
                solid.beam(b, b.clone().lerp(a, -0.17), 0.019, 0.016, head, 5);
            }
        }
    });
    const leaves = tiles(trees.filter(t => !t.evergreen), 106, (t, batch) => {
        const random = randomAt(t);
        const bed = batch.surface(maple, true);
        for (let i = 0; i < 9; i++) {
            const drift = offset(t, random() * 6.28, random() * t.radius * 1.38);
            const count = 4 + random() * 19;
            for (let j = 0; j < count; j++) {
                const centre = offset(drift, random() * 6.28, random() * 3.4);
                const angle = random() * 6.28;
                const r = 0.034 + random() * 0.055;
                const corner = (x: number, z: number) => {
                    const v = offset(centre, angle, x, z);
                    return new Vector3(v.x, elevation(v) + 0.006 + random() * 0.008, v.z);
                };
                bed.quad(corner(-r, -r), corner(r, -r), corner(r, r), corner(-r, r),
                    colors[Math.floor(random() * colors.length)]);
            }
        }
    });
    return [shoulders, leaves, culverts(elevation)];
}
