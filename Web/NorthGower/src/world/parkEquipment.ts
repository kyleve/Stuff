import { Color, type Texture } from 'three';
import type { Elevation } from './elevation.ts';
import { charcoal, steel, stone, trim } from './exterior.ts';
import type { Footprint } from './footprints.ts';
import { buildingFrame } from './geometry.ts';
import { ballHuts, ballLights, bleachers, boards, courtHuts, courtLights, courts, diamonds, fieldBenches, swings } from './parkGrounds.ts';
import { playground } from './playground.ts';
import type { Batch } from './tiles.ts';

const rust = new Color(0xa54831), yellow = new Color(0xeeac24), rail = new Color(0x747d78);
const plank = new Color(0xbfad92), silver = new Color(0xd1d4cd), cream = new Color(0xddccb3);

function floodlights(lights: typeof ballLights, batch: Batch, elevation: Elevation) {
    const solid = batch.surface();
    for (const light of lights) {
        const { v, box } = buildingFrame(light, elevation(light), solid);
        const { height, count } = light;
        const arm = height - 0.46;
        solid.beam(v(0, -0.3, 0), v(0, 0.36, 0), 0.29, 0.28, stone, 8);
        solid.beam(v(0, 0.34, 0), v(0, arm + 0.12, 0), 0.137, 0.073, rail, 8);
        box(0, arm, 0, count * 0.52, 0.09, 0.12, steel);
        for (let i = 0; i < count; i++) {
            const x = (i - (count - 1) / 2) * 0.53;
            const back = v(x, arm + 0.25, 0), face = v(x, arm + 0.13, 0.35);
            solid.beam(back, face, 0.095, 0.231, rail, 8);
            solid.beam(face, v(x, arm + 0.12, 0.39), 0.23, 0.22, silver, 8);
            solid.beam(face, v(x, arm + 0.1, 0.39), 0.213, 0, trim, 8);
            box(x, arm, 0, 0.17, 0.31, 0.15, charcoal);
        }
    }
}

function shed(hut: Footprint, batch: Batch, elevation: Elevation) {
    const { box } = buildingFrame(hut, elevation(hut), batch.surface());
    const { width, depth, height } = hut;
    box(0, -0.49, 0, width, height + 0.39, depth, cream);
    box(0, height - 0.14, 0, width + 0.46, 0.16, depth + 0.45, rust);
    for (const s of [-1, 1]) {
        box(s * 0.51, 0.09, depth / 2, 1, 2.03, 0.12, rail);
        box(s * 0.1, 0.92, depth / 2 + 0.1, 0.058, 0.24, 0.1, trim);
    }
}

export function westPark(batch: Batch, elevation: Elevation, wire: Texture) {
    playground(courts, batch, elevation, wire);
    floodlights(courtLights, batch, elevation);
    const rim = boards.reduce((sum, board) => sum + elevation(board), 0) / boards.length;
    for (const board of boards) {
        const { box } = buildingFrame(board, rim, batch.surface());
        const { depth, height } = board;
        box(0, -0.38, 0, 0.16, height + 0.36, depth, trim);
        box(0, -0.11, 0, 0.18, 0.29, depth, yellow);
        box(0, height - 0.04, 0, 0.21, 0.07, depth, rust);
        const n = Math.ceil(depth / 2.42);
        for (let i = 0; i < n; i++) box(0, 0.17, (i / n - 0.5) * depth, 0.166, height - 0.21, 0.022, steel);
    }
    for (const hut of courtHuts) shed(hut, batch, elevation);
}

export function eastPark(batch: Batch, elevation: Elevation, wire: Texture) {
    playground(diamonds, batch, elevation, wire);
    floodlights(ballLights, batch, elevation);
    for (const hut of ballHuts) shed(hut, batch, elevation);
    const solid = batch.surface();
    for (const swing of swings) {
        const { v, box } = buildingFrame(swing, elevation(swing), solid);
        const { width, depth, height, bays } = swing;
        solid.beam(v(-width / 2, height, 0), v(width / 2, height, 0), 0.071, 0.071, rust);
        for (let i = 0; i <= bays; i++) {
            const x = (i / bays - 0.5) * width;
            for (const z of [-depth / 2, depth / 2]) {
                solid.beam(v(x, -0.23, z), v(x, height, 0), 0.063, 0.063, rail);
            }
            if (i === bays) break;
            for (const f of [0.28, 0.72]) {
                const u = x + f * width / bays;
                box(u, 0.5, 0, 0.55, 0.052, 0.29, charcoal);
                for (const s of [-1, 1]) {
                    solid.beam(v(u + s * 0.26, 0.52, 0), v(u + s * 0.38, height, 0), 0.018, 0.018, rail, 4);
                }
            }
        }
    }
    for (const seat of fieldBenches) {
        const { box } = buildingFrame(seat, elevation(seat), solid);
        box(0, seat.height - 0.065, 0, seat.width, 0.065, seat.depth, silver);
        for (const x of [-1.77, 0, 1.77]) box(x, -0.22, 0, 0.1, seat.height + 0.16, 0.38, rail);
    }
    for (const stand of bleachers) {
        const { v, box } = buildingFrame(stand, elevation(stand), solid);
        const { width, depth, rows } = stand;
        const run = (rows - 1) * 0.3;
        for (let i = 0; i < rows; i++) {
            const z = run - i * 0.6, y = 0.42 + i * 0.31;
            box(0, y, z, width, 0.075, 0.31, plank);
            box(0, y - 0.07, z, width - 0.02, 0.07, 0.13, rail);
            if (i > 0) box(0, y - 0.39, z + 0.31, width - 0.11, 0.066, 0.245, silver);
        }
        for (const x of [-1.83, 0, 1.83]) {
            solid.beam(v(x, stand.height - 0.16, -run), v(x, 0.31, run), 0.063, 0.063, rail, 4);
            for (const z of [-run, 0, run]) box(x, -0.25, z, 0.085, 0.57 + (run - z) * 0.5167, 0.085, rail);
            box(x, -0.05, 0, 0.19, 0.09, depth, steel);
        }
    }
}
