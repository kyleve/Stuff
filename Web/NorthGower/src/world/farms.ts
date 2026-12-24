import { Color, RepeatWrapping } from 'three';
import type { Elevation } from './elevation.ts';
import { charcoal, trim, type HouseTextures } from './exterior.ts';
import type { FarmPart } from './farmSites.ts';
import { buildingFrame } from './geometry.ts';
import { randomAt } from './random.ts';
import { canvas, canvasMap } from './textures.ts';
import type { Batch } from './tiles.ts';

const zinc = new Color(0xc4c6c7), iron = new Color(0x655a52);
const red = new Color(0x88534c), lime = new Color(2.01, 2.32, 3.14);

export function farmMaterials(materials: HouseTextures) {
    // Vertical seams collect streaks of rust on the sheet metal.
    const ctx = canvas(512, 512);
    const random = randomAt({ x: 4, z: 9 });
    ctx.fillStyle = '#f3f3f3';
    ctx.fillRect(0, 0, 512, 512);
    for (let x = 0; x < 512; x += 64) {
        ctx.fillStyle = 'rgba(78,63,57,' + random() * 0.21 + ')';
        ctx.fillRect(x, 0, 64, 512);
        for (let i = 0; i < 140; i++) {
            ctx.fillStyle = 'rgba(97,53,32,' + random() * 0.32 + ')';
            ctx.fillRect(x + 6 + random() ** 2 * 57, random() * 512, 1, random() * 241);
        }
        ctx.fillStyle = '#99938d';
        ctx.fillRect(x, 0, 4, 512);
        ctx.fillStyle = '#fff';
        ctx.fillRect(x + 4, 0, 3, 512);
    }
    const sheets = canvasMap(ctx);
    sheets.wrapS = sheets.wrapT = RepeatWrapping;
    return { sheets, concrete: materials.concrete };
}

type Materials = ReturnType<typeof farmMaterials>;
type Silo = Extract<FarmPart, { radius: number }>;

function silo(site: Silo, base: number, batch: Batch, materials: Materials) {
    const solid = batch.surface();
    const { v, box } = buildingFrame(site, base, solid);
    const bin = site.kind === 'bin', r = site.radius;
    const eave = site.eave, rise = site.height - eave;
    const wall = batch.surface(bin ? materials.sheets : materials.concrete);
    const concrete = new Color(1.48, 1.39, 1.27);
    const point = (a: number, radius: number, y: number) => v(Math.cos(a) * radius, y, Math.sin(a) * radius);
    const roof = (a: number, t: number, rib = 0) => point(a,
        (r + 0.051 + rib) * (bin ? 1 - t : Math.cos(t * Math.PI / 2)),
        eave + rise * (bin ? t : Math.sin(t * Math.PI / 2)));
    const sides = 32, steps = bin ? 1 : 8;
    for (let i = 0; i < sides; i++) {
        const a = i * Math.PI * 2 / sides, b = (i + 1) * Math.PI * 2 / sides;
        wall.quad(point(a, r, -1.2), point(b, r, -1.2), point(b, r, eave), point(a, r, eave),
            bin ? zinc : concrete, 0.25, (eave + 1.2) / 3.2, 0.69);
        for (let j = 0; j < steps; j++) {
            const low = j / steps, high = (j + 1) / steps;
            solid.quad(roof(a, low), roof(b, low), roof(b, high), roof(a, high), zinc);
            if (i % 2 === 0) {
                solid.quad(roof(a, low), roof(a, low, 0.048), roof(a, high, 0.048), roof(a, high), iron);
            }
        }
    }
    for (let y = eave; y > 0; y -= bin ? 0.51 : 1.13) {
        solid.beam(v(0, y - 0.042, 0), v(0, y, 0), r + 0.028, r + 0.028, iron, sides);
    }
    if (!bin) {
        box(0, 0, r, 0.96, eave, 0.63, iron);
        box(0, 0.18, r + 0.17, 0.89, eave - 0.04, 0.52, zinc);
        box(0, eave - 0.18, r, 1.04, 0.42, 0.97, trim);
    }
}

// The tall barns have large openings on the long face as well as
// the gable ends. Carry the door leaves down to the sloping yard.
function slidingDoors(site: Exclude<FarmPart, Silo>, base: number, batch: Batch, materials: Materials) {
    const solid = batch.surface(), sheets = batch.surface(materials.sheets);
    const { v, box } = buildingFrame({ ...site, yaw: site.yaw - Math.PI / 2 }, base, solid);
    const end = site.depth / 2, face = site.width / 2;
    const lintel = site.roofline.points[0][1] - 0.37;
    const rust = new Color(0x9d4234), plank = new Color(0x96372b);
    const half = 2.16;
    for (const side of [-1, 1]) {
        const x = end * 0.51 * side;
        box(x, lintel, face + 0.11, half * 3.4, 0.14, 0.23, charcoal);
        box(x, lintel + 0.14, face + 0.11, half * 3.46, 0.076, 0.31, zinc);
        box(x, -2.02, face, half * 2 + 0.16, lintel + 2, 0.17, iron);
        for (const leaf of [-1, 1]) {
            const a = x + leaf * 0.024, b = x + leaf * half;
            const p = (u: number, y: number) => v(u, y, face + 0.13);
            sheets.quad(p(a, -1.95), p(b, -1.95), p(b, lintel), p(a, lintel), leaf > 0 ? rust : plank, 1.8, 1, 0.65);
            for (const edge of [a, b]) box(edge, -1.94, face + 0.14, 0.093, lintel + 1.94, 0.07, red);
            for (const y of [lintel - 0.3, 0.16]) box((a + b) / 2, y, face + 0.17, half, 0.13, 0.08, red);
            box(a + leaf * 0.18, 1.08, face + 0.22, 0.053, 0.34, 0.045, charcoal);
        }
    }
    for (let x = 0; x < end - 1; x += 4.27) {
        if (Math.abs(x - end * 0.51) < half + 1.14) continue;
        for (const u of x ? [-x, x] : [0]) {
            box(u, 1.65, face, 1.34, 1.08, 0.19, zinc);
            box(u, 1.75, face + 0.078, 1.14, 0.9, 0.047, charcoal);
            box(u, 1.75, face + 0.11, 0.06, 0.9, 0.045, iron);
        }
    }
}

function barn(site: Exclude<FarmPart, Silo>, base: number, batch: Batch, materials: Materials) {
    const solid = batch.surface(), sheets = batch.surface(materials.sheets);
    const { v, box } = buildingFrame(site, base, solid);
    const { kind } = site;
    const profile = site.roofline.points;
    const half = site.width / 2, end = site.depth / 2;
    const metal = kind === 'shed' || kind === 'arch' || kind === 'bank';
    const tint = kind === 'porch' ? trim : metal ? zinc : red;
    const gambrel = kind === 'gambrel';
    if (kind === 'bank') slidingDoors(site, base, batch, materials);
    const wall = metal ? sheets : batch.surface(materials.concrete);
    const wash = kind === 'bank' ? new Color(0x948276) : metal ? zinc : lime;
    // A dark splash course runs down into the sloping yard.
    box(0, -2.14, 0, site.width + 0.019, 2.27, site.depth + 0.019, new Color(0x8d877a));
    // Run each panel from eave to shoulder or ridge. Fill the ends in
    // vertical boards so an offset ridge still meets both side walls.
    const random = randomAt(site);
    const length = end + 0.19, count = Math.ceil(2 * length / 1.14);
    const sill = Math.min(profile[0][1], profile[profile.length - 1][1]);
    for (let i = 1; i < profile.length; i++) {
        const [a, y0] = profile[i - 1], [b, y1] = profile[i];
        const slope = Math.hypot(a - b, y1 - y0);
        for (let j = 0; j < count; j++) {
            const u = length * (2 * j / count - 1), w = u + 2 * length / count;
            const panel = zinc.clone().lerp(red, gambrel ? 0.52 * random() ** 2 : 0.09 * random());
            sheets.quad(v(a, y0, u), v(a, y0, w), v(b, y1, w), v(b, y1, u), panel, 0.5, slope / 4);
        }
        const planks = Math.ceil((b - a) / 0.42);
        const top = (x: number) => y0 + (y1 - y0) * (x - a) / (b - a);
        for (const side of [-1, 1]) {
            const z = side * end;
            for (let j = 0; j < planks; j++) {
                const left = a + (b - a) * j / planks, right = left + (b - a) / planks;
                const changed = gambrel && (left > -0.15 || left < -1.6);
                const color = (changed ? zinc : tint).clone().multiplyScalar(0.79 + random() * 0.24);
                sheets.quad(v(left, sill, z), v(right, sill, z), v(right, top(right), z), v(left, top(left), z),
                    color, 0.25, (top(right) - sill) / 3.6, 0.84);
            }
            solid.beam(v(a, y0, side * length), v(b, y1, side * length), 0.11, 0.11, iron, 4);
        }
    }
    for (const side of [-1, 1]) {
        const z = end * side, x = half * side;
        const eave = profile[side < 0 ? 0 : profile.length - 1][1];
        wall.quad(v(-x, -0.31, z), v(x, -0.31, z), v(x, sill, z), v(-x, sill, z), wash, half / 1.8, 0.95, 0.57);
        wall.quad(v(x, -0.31, z), v(x, -0.31, -z), v(x, eave, -z), v(x, eave, z), wash, end / 1.8, 0.95, 0.57);
        box(side * half, eave - 0.14, 0, 0.14, 0.16, site.depth + 0.39, iron);
        if (gambrel) {
            for (let d = -end + 3.2; d < end - 1; d += 3.34) {
                box(side * half, 1.24, d, 0.18, 0.86, 1.21, zinc);
                box(side * (half + 0.093), 1.31, d, 0.04, 0.73, 1.06, charcoal);
            }
        }
        if (kind === 'arch') {
            // The roller doors extend above the knee wall and into the arch.
            const rail = z + side * 0.16, edge = Math.min(2.62, half * 0.42);
            const lintel = Math.min(4.68, site.height - 0.86);
            box(0, -0.32, z, edge * 2 + 0.42, lintel + 0.54, 0.22, charcoal);
            for (const x of [-edge, edge]) {
                box(x, -0.34, rail, 0.16, lintel + 0.52, 0.24, trim);
            }
            const slats = Math.ceil(lintel / 0.25);
            for (let row = -1; row < slats; row++) {
                const y = lintel * row / slats;
                box(0, y, rail, edge * 2, lintel / slats - 0.013, 0.086, zinc);
            }
            box(0, lintel, rail, edge * 2 + 0.42, 0.18, 0.35, red);
            continue;
        }
        const width = Math.min(site.width * 0.53, gambrel ? 2.68 : 4.26);
        const top = gambrel ? 6.18 : Math.min(4, sill - 0.21);
        const bottom = gambrel ? 2.91 : kind === 'bank' ? -1.73 : -0.28;
        const rail = z + side * 0.15, post = width / 2;
        box(0, bottom, z, width + 0.18, top - bottom + 0.15, 0.19, iron);
        box(0, top, rail, width * 1.47, 0.13, 0.21, charcoal);
        for (const s of [-1, 1]) {
            const outer = post * s, inner = 0.026 * s;
            sheets.quad(v(outer, bottom, rail), v(inner, bottom, rail), v(inner, top, rail), v(outer, top, rail),
                gambrel ? zinc : kind === 'bank' ? red : new Color(0x827970), 0.5, 1);
            const offset = rail + side * 0.047;
            solid.beam(v(outer, bottom, offset), v(inner, top, offset), 0.076, 0.076, iron, 4);
            for (const y of [bottom + 0.32, top - 0.32]) box(outer * 0.89, y, offset, 0.43, 0.082, 0.07, charcoal);
        }
    }
}

export function farm(parts: FarmPart[], batch: Batch, elevation: Elevation, materials: Materials) {
    for (const part of parts) {
        const base = elevation(part);
        if ('radius' in part) silo(part, base, batch, materials);
        else barn(part, base, batch, materials);
    }
}
