import { courses } from './broadway.ts';
import { historicTablet } from './heritage.ts';
import { random, rectangle, type Material, type PlaceTile, type Point, type Polygon } from '../rendering/geometry.ts';
import { colorsFor, type Design, type Palette } from './design.ts';
import { noise } from '../rendering/noise.ts';
import { indPitch } from './ind.ts';
import { irtFrame, irtInset } from './irt-frame.ts';
import { placeLine, typeset } from './lines.ts';
import { diamond, placeExtras } from './directions.ts';
import type { Size } from '../rendering/size.ts';

export { balanceLines } from './lines.ts';

export interface Tile {
    shape: Polygon;
    material: Material;
    x: number;
    y: number;
    rgb: [number, number, number];
    tiltX: number;
    tiltY: number;
    gloss: number;
    elevation: number;
}
export interface Mosaic {
    design: Design;
    tiles: Tile[];
    width: number;
    height: number;
    inset: number;
    bounds: View;
    backing: View[];
    frame: ExportFrame;
}

export type View = { x: number; y: number; width: number; height: number };

// All measurements are relative to the upper-left corner of the colored field.
export type Preview = 'compact' | 'wide';

export interface ExportFrame {
    margin?: number;
    wallpaper?: Size;
    exact?: Size;
}

function wallPitch(mosaic: Mosaic) {
    return mosaic.design.style === 'ind' ? 5.8 : 4.5;
}

export function framing(mosaic: Mosaic, wall: boolean, preview?: Preview): View {
    const box = mosaic.bounds;
    const cx = box.x + box.width / 2;
    const cy = box.y + box.height / 2;
    if (preview) {
        const compact = preview === 'compact';
        const aspect = compact ? 1.8 : 2.9;
        // A direction or illustration can reach into the bottom corner.
        // Fit it above or beside the zoom button, whichever leaves more room.
        const { line2, motif, directions } = mosaic.design;
        const beside = box.width / (compact ? 0.72 : 0.84);
        const above = box.height * 2 * aspect;
        const clear = line2 || motif || directions?.length ? Math.min(above, beside) : 0;
        const width = Math.max(compact ? 112 : 145, box.width + 12, (box.height + 10) * aspect, clear);
        const height = width / aspect;
        return { x: cx - width / 2, y: cy - height / 2, width, height };
    }
    return exportFrame(box, wall, mosaic.frame, wallPitch(mosaic));
}

export function exportFrame(box: View, wall: boolean, frame: ExportFrame, pitch: number): View {
    const cx = box.x + box.width / 2;
    const cy = box.y + box.height / 2;
    const { margin = 1, exact, wallpaper } = frame;
    const padding = wall ? margin * pitch : 0;
    const screen = exact ?? (wall ? wallpaper : undefined);
    if (!screen) {
        if (!wall) return box;
        return {
            x: box.x - padding, y: box.y - padding,
            width: box.width + 2 * padding, height: box.height + 2 * padding,
        };
    }
    // A fixed frame must grow on both axes together. Measure all the cuts
    // before adding the margin so even an overhanging arrow stays in frame.
    const ratio = screen.width / screen.height;
    const clock = wall && wallpaper && ratio < 1;
    const paddedHeight = box.height + 2 * padding;
    // In portrait the top third is for the clock. Keep the sign centered
    // at 57% of the screen with room above and below it, even for tall art.
    const center = clock ? 0.57 : 0.5;
    const usable = clock ? 2 * (center - 1 / 3) : 1;
    const height = Math.max((box.width + 2 * padding) / ratio, paddedHeight / usable);
    const width = height * ratio;
    return { x: cx - width / 2, y: cy - height * center, width, height };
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

function wallTiles(mosaic: Mosaic, tile: PlaceTile) {
    const { inset, width, height } = mosaic;
    const frames = [framing(mosaic, true), framing(mosaic, true, 'wide'), framing(mosaic, true, 'compact')];
    const top = Math.min(...frames.map(view => view.y)) - 1;
    const bottom = Math.max(...frames.map(view => view.y + view.height)) + 1;
    const left = Math.min(...frames.map(view => view.x)) - 1;
    const right = Math.max(...frames.map(view => view.x + view.width)) + 1;
    const square = mosaic.design.style === 'ind';
    const h = wallPitch(mosaic);
    const w = square ? h : 2 * h;
    for (let row = Math.floor((top + inset) / h); row * h - inset < bottom; row++) {
        const start = -inset - (square ? 0 : ((row & 1) * w) / 2);
        const y = row * h - inset;
        for (let col = Math.floor((left - start) / w); col * w + start < right; col++) {
            const x = col * w + start;
            if (mosaic.design.tablet === 'panel' && y >= 0 && y + h <= height) continue;
            if (x >= -inset && x + w <= width + inset && y >= -inset && y + h <= height + inset) continue;
            tile(rectangle(x, y, w, h), 'wall');
        }
    }
    if (mosaic.design.tablet === 'panel') {
        courses(4 * Math.floor(left / 4), 0, height, tile);
        courses(width, 4 * Math.ceil(right / 4), height, tile);
    }
}

// Measure the cut pieces rather than assuming the main tablet is widest.
// A short name can have long directions and a motif extending past both ends.
function bounds(tiles: Tile[]): View {
    let left = Infinity, top = Infinity, right = -Infinity, bottom = -Infinity;
    for (const { shape } of tiles) {
        for (const [x, y] of shape) {
            left = Math.min(left, x);
            top = Math.min(top, y);
            right = Math.max(right, x);
            bottom = Math.max(bottom, y);
        }
    }
    return { x: left, y: top, width: right - left, height: bottom - top };
}

// Grout fills the joints inside each sign. Keep its outer edge under the
// perimeter tiles so their irregular cuts still define the silhouette.
function groutBed({ x, y, width, height }: View): View {
    const inset = 0.15;
    return { x: x + inset, y: y + inset, width: width - 2 * inset, height: height - 2 * inset };
}

function placer(tiles: Tile[], colors: Palette, ind: boolean, backdrop = false): PlaceTile {
    const finish = random(156);
    const irregularity = ind ? 0.42 : 1;
    return (points, material, elevation = 0) => {
        // Distorting shared corners in world space keeps adjacent pieces together.
        const shape = points.map(([x, y]): Point => [
            x + irregularity * (0.16 * noise(0.36 * x, 0.27 * y) + 0.078 * noise(2 * x, 1.4 * y)),
            y + irregularity * (0.11 * noise(0.24 * x + 87, 0.41 * y) + 0.067 * noise(1.75 * x + 55, 1.3 * y)),
        ]);
        const x = shape.reduce((sum, p) => sum + p[0], 0) / shape.length;
        const y = shape.reduce((sum, p) => sum + p[1], 0) / shape.length;
        // Wallpaper adds rows above the sign. Seed the wall by location so
        // existing wall tiles keep their glaze when the crop changes.
        const dice = backdrop ? random(Math.round(x * 8191 + y * 63533)) : finish;
        const tint = material === 'letter' || material === 'wall' || material === 'porcelain' ? 0.52 : 1;
        const shade = (dice() + dice() - 1) * 19 * tint;
        const hue = (dice() - 0.5) * 13 * tint;
        const hex = parseInt(colors[material].slice(1), 16);
        const rgb: Tile['rgb'] = [(hex >> 16) + shade + hue, ((hex >> 8) & 255) + shade, (hex & 255) + shade - hue];
        tiles.push({ shape, material: backdrop ? 'wall' : material, x, y, rgb, elevation, tiltX: dice() - 0.5, tiltY: dice() - 0.5, gloss: dice() });
    };
}

// One unit is one ordinary Prince Street tessera. The IND grid is 15 rows
// per capital, so a common 16-unit cap height takes slightly larger pieces.
function nameTablet(design: Design, place: PlaceTile) {
    const { style } = design;
    const ind = style === 'ind';
    const early = style === 'irt';
    const pitch = ind ? indPitch : 1;
    const inset = ind ? 4 * pitch : early ? irtInset : 8;
    const first = typeset(design.text, style);
    const second = design.line2 ? typeset(design.line2, style) : undefined;
    const subtitle = second && design.layout === 'subtitle';
    const scale = subtitle ? 10 * pitch / 16 : 1;
    const run = Math.max(first.width, (second?.width ?? 0) * scale);
    const margin = ind ? 6 * pitch : early ? 4 : 3.3;
    const width = Math.ceil(Math.max(run + 2 * margin, 18) / pitch - 1e-8) * pitch;
    const padding = second ? (subtitle && !ind ? 5 : 3) * pitch : early ? 3 : 2 * pitch;
    const height = 16 + 2 * padding + (second ? 4 * pitch + 16 * scale : 0);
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

    // If the IND lines differ by an odd number of squares, center to the
    // nearest course to avoid a half-tile offset at every stem.
    const center = (length: number) => ind
        ? Math.round((width - length) / (2 * pitch)) * pitch + length / 2
        : width / 2;
    placeLine(first, center(first.width), padding + 8, 1, place);
    if (second) {
        const cy = height - padding - 8 * scale;
        const space = (width - second.width * scale) / 2;
        if (subtitle && !ind && space >= 18) {
            for (const cx of [space / 2, width - space / 2]) {
                for (let u = -7; u < 7; u++) {
                    for (let v = -1; v < 1; v++) place(rectangle(cx + u, cy + v, 1, 1), 'trim');
                }
                diamond(cx, cy, place);
            }
        }
        placeLine(second, center(second.width * scale), cy, scale, place);
    }
    return { width, height, inset };
}

export function compose(design: Design, frame: ExportFrame = {}): Mosaic {
    const ind = design.style === 'ind';
    const colors = colorsFor(design);
    const tiles: Tile[] = [];
    const place = placer(tiles, colors, ind);

    const { width, height, inset } = design.tablet
        ? historicTablet(design.tablet, design, place) : nameTablet(design, place);
    const strip = placeExtras(design, width / 2, height + inset, width + 2 * inset, place);
    // Indices count only the foreground. Wider wallpaper crops prepend
    // more wall tiles, but the same stroke must still land on the same cut.
    for (const { tile, color } of design.paint ?? []) {
        const piece = tiles[tile];
        if (!piece) continue;
        const hex = parseInt(color.slice(1), 16);
        piece.rgb = [hex >> 16, (hex >> 8) & 255, hex & 255];
    }
    const backing = [groutBed({ x: -inset, y: -inset, width: width + 2 * inset, height: height + 2 * inset })];
    if (strip) backing.push(groutBed(strip));
    const mosaic = { design, tiles, width, height, inset, bounds: bounds(tiles), backing, frame };
    const wall: Tile[] = [];
    wallTiles(mosaic, placer(wall, colors, ind, true));
    mosaic.tiles = wall.concat(tiles);
    return mosaic;
}
