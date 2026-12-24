import { Color, Vector3 } from 'three';
import type { Elevation } from './elevation.ts';
import { randomAt } from './random.ts';
import { buildings, clearOfBuildingsAndDrives } from './buildings.ts';
import { ditches, trees } from './neighbourhood.ts';
import { bearing, distance, nearPavement, offset, segments, type Pose } from './roads.ts';
import { canvas, canvasMap } from './textures.ts';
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

function grassTexture() {
    const ctx = canvas(256, 96);
    const random = randomAt({ x: 51, z: 0 });
    for (let i = 0; i < 240; i++) {
        const x = 21 + random() * 214;
        const y = 91 - (1 - Math.abs(128 - x) / 131) * random() * 90;
        const bend = 32 * (random() - 0.5);
        ctx.fillStyle = random() < 0.5 ? '#a39e69' : '#8f9941';
        ctx.beginPath();
        ctx.moveTo(x - 3, 96);
        ctx.quadraticCurveTo(x - 2, y + 12, x + bend, y);
        ctx.quadraticCurveTo(x + 2, y + 12, x + 3, 96);
        ctx.fill();
    }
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

export function verges(elevation: Elevation) {
    const maple = leafTexture();
    const grass = grassTexture();
    const patches = segments.flatMap(({ a, length, heading, road }) => {
        const random = randomAt(a);
        const sites: (Pose & { bank?: boolean })[] = [];
        for (const side of [-1, 1]) {
            for (let d = random() * 2; d < length; d += 2 + random() * 4) {
                sites.push({ ...offset(a, heading, (road.width / 2 + 0.69) * side, d), heading });
            }
        }
        return sites;
    });
    for (const line of ditches) {
        for (let i = 1; i < line.length; i++) {
            const a = line[i - 1], b = line[i];
            const heading = bearing(a, b), length = distance(a, b);
            const random = randomAt(a);
            for (let d = random() * 1.7; d < length; d += 1.25 + random() * 2.2) {
                patches.push({ ...offset(a, heading, random() - 0.5, d), heading, bank: true });
            }
        }
    }
    const shoulders = tiles(patches, 102, (p, batch) => {
        if (distance(p, crossing) < 32 || nearPavement(p, 0.43) || onWalkway(p) || !clearOfBuildingsAndDrives(p)) return;
        const random = randomAt(p);
        const bed = batch.surface(grass, true);
        const tint = new Color(0x98b898).multiplyScalar(0.62 + random() * 0.59);
        for (let i = 0; i < 7; i++) {
            const root = offset(p, p.heading, random() * 0.36 - 0.18, random() * 1.1 - 0.55);
            const half = (p.bank ? 0.22 : 0.085) + random() * 0.18;
            const angle = p.heading + random() * 1.6 - 0.8;
            const a = offset(root, angle, 0, -half), b = offset(root, angle, 0, half);
            const height = half * ((p.bank ? 0.49 : 0.21) + random() * 0.23);
            const ay = elevation(a), by = elevation(b);
            const lean = offset({ x: 0, z: 0 }, angle, (random() - 0.5) * height);
            bed.quad(new Vector3(a.x, ay - 0.018, a.z), new Vector3(b.x, by - 0.018, b.z),
                new Vector3(b.x + lean.x, by + height, b.z + lean.z),
                new Vector3(a.x + lean.x, ay + height, a.z + lean.z), tint, 1, 1, 0.65);
        }
    });
    const leaves = tiles(trees.filter(t => !t.evergreen), 106, (t, batch) => {
        const random = randomAt(t);
        const bed = batch.surface(maple, true);
        for (let i = 0; i < 9; i++) {
            const drift = offset(t, random() * 6.28, random() * t.height * 0.66);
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
