import type { Tile } from './layout.ts';
import { grout, scanlines, type PixelGrid } from './raster.ts';

const { max, min, floor, ceil } = Math;
const padding = 3;
const sampleLimit = 1_048_576; // 4 MiB of piece IDs even on a large wallpaper.
const clamp = (value: number) => max(0, min(1, value));

// Once a joint reaches a pixel or two, the regular distance field
// can resolve it. Ease into that treatment from 10 to 15 pixels.
export function glassMix(size: number) {
    return clamp((15 - size) / 5);
}

interface CenterSample {
    variation: number;
    amount: number;
    edge: number;
    bevel: number;
    mix: number;
}

// When a glass piece spans only a few pixels, one sample can hide
// the middle of an A or a whole joint. Project just the glass at a
// finer pitch. Keep the original center sample for the brush and tilt.
export function glassCoverage(tiles: Tile[], view: PixelGrid, wallVisible: boolean) {
    const { columns: width, rows: height, pitch } = view;
    // The Monastery panel at 179 St uses smaller glass in the letters.
    // Resolve the finest cuts and measure each joint in its own material.
    let size = Infinity;
    const pieces: number[] = [];
    let left = width, right = 0, top = height, bottom = 0;
    tiles.forEach((tile, id) => {
        if (!tile.glass || (!wallVisible && tile.material === 'wall')) return;
        pieces.push(id);
        size = min(size, tile.glass.pitch * pitch);
        for (const [x, y] of tile.shape) {
            const u = (x - view.x) * pitch, v = (y - view.y) * pitch;
            left = min(left, floor(u));
            right = max(right, ceil(u));
            top = min(top, floor(v));
            bottom = max(bottom, ceil(v));
        }
    });
    if (!glassMix(size)) return;
    // Diagonal cuts need the third tap below seven fine samples per piece.
    const samples = size < 3.5 ? 3 : 2;
    const finePitch = pitch * samples;
    left = max(0, left);
    right = min(width, right);
    if (left >= right) return;
    // Leave three samples outside every edge so the next row, including
    // the first row of a new strip, can see the same neighboring pieces.
    const stride = (right - left) * samples + 2 * padding;
    const available = min(height, bottom) - max(0, top);
    const rows = min(available, max(1, floor((sampleLimit / stride - 2 * padding) / samples)));
    if (rows < 1) return;
    const layer = new Uint32Array(stride * (rows * samples + 2 * padding));
    let start = -rows;
    function project(row: number) {
        start = row;
        layer.fill(grout);
        const origin = {
            x: view.x + (left - padding / samples) / pitch,
            y: view.y + (row - padding / samples) / pitch,
        };
        const fill = scanlines(tiles, origin, finePitch, stride, rows * samples + 2 * padding,
            (id, begin, end) => layer.fill(id, begin, end));
        for (const id of pieces) fill(id);
    }

    function distance(i: number, id: number, step: number) {
        if (id !== layer[i - step] || id !== layer[i + step]) return 1;
        if (id !== layer[i - 2 * step] || id !== layer[i + 2 * step]) return 2;
        if (id !== layer[i - 3 * step] || id !== layer[i + 3 * step]) return 3;
        return Infinity;
    }

    // The paint pass consumes each result before visiting the next
    // pixel. Reuse one color and coverage record for this projection.
    const rgb: Tile['rgb'] = [0, 0, 0];
    const result = { amount: 0, edge: 0, rgb };
    function sample(
        col: number, row: number, tile: Tile,
        { variation, amount, edge: shoulder, bevel, mix }: CenterSample,
    ) {
        if (row < start || row >= start + rows) project(row);
        let red = 0, green = 0, blue = 0, area = 0, flat = 0;
        let seen = false;
        const first = ((row - start) * samples + padding) * stride + (col - left) * samples + padding;
        for (let y = 0; y < samples; y++) {
            for (let x = 0, i = first + y * stride; x < samples; x++, i++) {
                const id = layer[i];
                if (id === grout) continue;
                const piece = tiles[id];
                // Take half a joint on each side. Only visible neighbors
                // can cut a seam. At a corner the two losses overlap.
                const glass = piece.glass!;
                const span = max(1, glass.pitch * finePitch);
                const edge = max(0, glass.joint / 2 + variation) * span;
                // A linear bevel contributes half the loss of a full-width rim.
                const rim = edge + bevel * span / 2;
                let fraction: number;
                if (rim < 1) {
                    const across = Number(id !== layer[i - 1]) + Number(id !== layer[i + 1]);
                    const down = Number(id !== layer[i - stride]) + Number(id !== layer[i + stride]);
                    fraction = max(0, 1 - across * edge) * max(0, 1 - down * edge);
                    flat += max(0, 1 - across * rim) * max(0, 1 - down * rim);
                } else {
                    const dx = distance(i, id, 1);
                    const dy = distance(i, id, stride);
                    fraction = clamp(dx - edge) * clamp(dy - edge);
                    flat += clamp(dx - rim) * clamp(dy - rim);
                }
                if (piece === tile && fraction > 0) seen = true;
                area += fraction;
                red += fraction * piece.rgb[0];
                green += fraction * piece.rgb[1];
                blue += fraction * piece.rgb[2];
            }
        }
        // A tiny piece under the brush can fall between all four taps.
        // Keep the center's share of a 3 × 3 grid if its color is missing.
        const weight = seen ? mix : mix * 8 / 9;
        const color = weight / (samples * samples);
        const current = (1 - weight) * amount;
        const total = current + area * color;
        result.amount = total;
        result.edge = total ? ((area - flat) * color + current * shoulder) / total : 1;
        rgb[0] = total ? (red * color + current * tile.rgb[0]) / total : tile.rgb[0];
        rgb[1] = total ? (green * color + current * tile.rgb[1]) / total : tile.rgb[1];
        rgb[2] = total ? (blue * color + current * tile.rgb[2]) / total : tile.rgb[2];
        return result;
    }

    // Two taps can refine just the joints. On the smallest pieces
    // the center alone can miss a whole cut inside a letter.
    return { sample, maxDistance: samples === 2 ? 1.5 : Infinity };
}
