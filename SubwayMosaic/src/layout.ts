import { random, rectangle, type Material, type PlaceTile, type Point, type Polygon } from './geometry.ts';
import { styles, type Design } from './design.ts';
import { noise } from './noise.ts';
import { indGlyph, indPitch } from './ind.ts';
import { irtFrame, irtInset } from './irt-frame.ts';
import { classicGlyph } from './classic.ts';

export interface Tile {
    shape: Polygon;
    material: Material;
    x: number;
    y: number;
    rgb: [number, number, number];
    tiltX: number;
    tiltY: number;
    gloss: number;
}
export interface Mosaic {
    design: Design;
    tiles: Tile[];
    width: number;
    height: number;
    inset: number;
}

export type View = { x: number; y: number; width: number; height: number };

// All measurements are relative to the upper-left corner of the colored field.
export type Preview = 'compact' | 'wide';

export function framing(mosaic: Mosaic, wall: boolean, preview?: Preview): View {
    const { width, height, inset } = mosaic;
    if (preview) {
        // Keep the controls stationary while editing. Short words retain the
        // same scale across eras. On phones leave room for the zoom control.
        const w = Math.max(preview === 'compact' ? 112 : 145, width + 2 * inset + 12);
        const h = w / (preview === 'compact' ? 1.8 : 2.9);
        return { x: (width - w) / 2, y: (height - h) / 2, width: w, height: h };
    }
    const h = height + 2 * inset + (wall ? 10 : 0);
    const w = wall ? Math.max(1.8 * h, width + 2 * inset + 12) : width + 2 * inset;
    return { x: (width - w) / 2, y: (height - h) / 2, width: w, height: h };
}

function surround(
    width: number,
    height: number,
    inset: number,
    thickness: number,
    pitch: number,
    material: Material,
    tile: PlaceTile,
) {
    const edge = inset + thickness;
    const total = width + 2 * edge;
    const across = Math.round(total / pitch);
    const side = height + 2 * inset;
    const down = Math.round(side / pitch);
    for (const y of [-edge, height + inset]) {
        for (let i = 0; i < across; i++) {
            tile(rectangle(-edge + (i * total) / across, y, total / across, thickness), material);
        }
    }
    for (const x of [-edge, width + inset]) {
        for (let i = 0; i < down; i++) {
            tile(rectangle(x, -inset + (i * side) / down, thickness, side / down), material);
        }
    }
}

function dualFrame(width: number, height: number, tile: PlaceTile) {
    surround(width, height, 0, 1, 1, 'accent', tile);
    surround(width, height, 1, 1, 1, 'trim', tile);
    surround(width, height, 2, 1, 1, 'trim', tile);
    surround(width, height, 3, 1, 1, 'rim', tile);
    surround(width, height, 4, 4, 8, 'outer', tile);
}

function wallTiles(width: number, height: number, inset: number, square: boolean, tile: PlaceTile) {
    const h = square ? 5.8 : 4.5;
    const w = square ? h : 2 * h;
    const padding = Math.ceil((Math.max(112, width + 2 * inset + 12) / 1.8 - height) / (2 * h));
    const rows = Math.ceil((height + 2 * inset) / h);
    const extra = Math.ceil(Math.max(12, (145 - width) / 2) / w) + 1;
    for (let row = -padding; row < rows + padding; row++) {
        const start = -inset - (square ? 0 : ((row & 1) * w) / 2);
        for (let x = start - extra * w; x < width + inset + extra * w; x += w) {
            const y = -inset + row * h;
            if (x >= -inset && x + w <= width + inset && y >= -inset && y + h <= height + inset) continue;
            tile(rectangle(x, y, w, h), 'wall');
        }
    }
}

// One unit is one ordinary Prince Street tessera. The IND grid is 15 rows
// per capital, so a common 16-unit cap height takes slightly larger pieces.
export function compose(design: Design): Mosaic {
    const { style, palette, text } = design;
    const ind = style === 'ind';
    const early = style === 'irt';
    const pitch = ind ? indPitch : 1;
    const inset = ind ? 4 * pitch : early ? irtInset : 8;
    const colors = styles[style].palettes[palette];
    const gap = ind ? 2 * pitch : early ? 2.15 : 2.86;
    const keys = ind ? (text.match(/(?<=\d)(?:ST|ND|RD|TH)\b|./g) ?? []) : Array.from(text);
    let run = 0;
    const letters = keys.map((key, i) => {
        const seed = 7319 + 1337 * i + key.charCodeAt(0);
        const glyph = ind ? indGlyph(key, seed) : classicGlyph(key, early, seed);
        if (i > 0) run += ind ? gap : '.,'.includes(key) ? 0.85 : gap;
        const x = run;
        run += glyph.width;
        return { glyph, x };
    });
    const margin = ind ? 6 * pitch : early ? 4 : 3.3;
    const width = Math.ceil(Math.max(run + 2 * margin, 18) / pitch - 1e-8) * pitch;
    const height = early ? 22 : 16 + 4 * pitch;
    const left = (width - run) / 2;
    const top = (height - 16) / 2;
    const tiles: Tile[] = [];
    const dice = random(156);
    const irregularity = ind ? 0.42 : 1;
    const place: PlaceTile = (points, material) => {
        // Distorting shared corners in world space keeps adjacent pieces together.
        const shape = points.map(([x, y]): Point => [
            x + irregularity * (0.16 * noise(0.36 * x, 0.27 * y) + 0.078 * noise(2 * x, 1.4 * y)),
            y + irregularity * (0.11 * noise(0.24 * x + 87, 0.41 * y) + 0.067 * noise(1.75 * x + 55, 1.3 * y)),
        ]);
        const x = shape.reduce((sum, p) => sum + p[0], 0) / shape.length;
        const y = shape.reduce((sum, p) => sum + p[1], 0) / shape.length;
        const tint = material === 'letter' || material === 'wall' ? 0.52 : 1;
        const shade = (dice() + dice() - 1) * 19 * tint;
        const hue = (dice() - 0.5) * 13 * tint;
        const hex = parseInt(colors[material].slice(1), 16);
        const rgb: Tile['rgb'] = [(hex >> 16) + shade + hue, ((hex >> 8) & 255) + shade, (hex & 255) + shade - hue];
        tiles.push({ shape, material, x, y, rgb, tiltX: dice() - 0.5, tiltY: dice() - 0.5, gloss: dice() });
    };

    wallTiles(width, height, inset, ind, place);
    if (ind) surround(width, height, 0, inset, inset, 'outer', place);
    else if (early) irtFrame(width, height, place);
    else dualFrame(width, height, place);

    const cut = random(42);
    for (let row = 0; row < Math.round(height / pitch); row++) {
        let x = 0;
        while (x < width - 1e-7) {
            const step = ind ? pitch : row % 2 === 0 && x === 0 ? 0.62 : 1.02 + (cut() - 0.5) * 0.22;
            const end = width - x - step < 0.46 ? width : x + step;
            place(rectangle(x, row * pitch, end - x, pitch), 'field');
            x = end;
        }
    }
    // A contour can project into the next glyph's space. Lay every contour
    // before any ivory pieces so adjacent letters can never cut one another.
    for (const layer of ['outline', 'face'] as const) {
        for (const { glyph, x } of letters) {
            for (const polygon of glyph[layer]) {
                place(
                    polygon.map(([a, b]) => [a + left + x, b + top]),
                    layer === 'face' ? 'letter' : 'field',
                );
            }
        }
    }
    return { design, tiles, width, height, inset };
}
