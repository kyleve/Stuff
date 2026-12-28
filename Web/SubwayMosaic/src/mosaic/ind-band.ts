import { curve, rectangle, type PlaceTile, type Polygon } from '../rendering/geometry.ts';
import type { Design } from './design.ts';
import { indGlyph } from './ind.ts';

// The figures are six tiles tall. The four-course band exposes different
// parts of the same 42 as it passes the recesses along the track.
// https://www.nycsubway.org/perl/show?50296
// https://commons.wikimedia.org/wiki/File:42nd_Street_NYC_subway_tilework.jpg
export const stripeCourses = [
    [0, .5, 'outer'], [.5, 1, 'field'], [1.5, 1, 'field'], [2.5, 1, 'field'], [3.5, .5, 'outer'],
] as const;

// Q and the comma extend below the six-course capitals. Leave one
// full course before the next line, including where the band continues
// along the wall on either side of the lettering.
export const bandStep = 7;

function figure(key: string): { width: number; face: Polygon[] } {
    switch (key) {
        case '4': return { width: 5, face: [
            [[0, 4], [3, 0], [4, 0], [4, 4], [3, 4], [3, 1.65], [1.2, 4]],
            rectangle(0, 4, 5, 1), rectangle(3, 5, 1, 1),
        ] };
        case '2': return { width: 4, face: [[
            ...curve(0, 2, 0, .9, .89, 0, 2, 0), ...curve(2, 0, 3.1, 0, 4, .89, 4, 2),
            ...curve(4, 2, 4, 3.71, 1.78, 3.82, 1.2, 5), [4, 5], [4, 6], [0, 6],
            ...curve(0, 6, 0, 3.46, 3, 3.34, 3, 2),
            ...curve(3, 2, 3, 1.45, 2.55, 1, 2, 1), ...curve(2, 1, 1.45, 1, 1, 1.45, 1, 2),
        ]] };
        // The 59 at Columbus Circle has nearly round bowls. The 5 and 9
        // touch on a vertical joint, directly above the recessed opening.
        // https://commons.wikimedia.org/wiki/File:59th_Street_NYC_subway_tilework.jpg
        case '5': return { width: 4, face: [[
            [.8, 0], [3.55, 0], [3.55, 1], [1.66, 1], [1.45, 2.22],
            ...curve(1.45, 2.22, 2.53, 1.57, 4, 2.34, 4, 4),
            ...curve(4, 4, 4, 5.22, 3.22, 6, 2, 6),
            ...curve(2, 6, .87, 6, .13, 5.37, 0, 4.25),
            ...curve(1.2, 4.25, 1.27, 5.35, 2.82, 5.24, 2.82, 4),
            ...curve(2.82, 4, 2.82, 2.98, 1.85, 2.6, 1.1, 3.35), [.1, 3.35],
        ]] };
        case '9': case '6': {
            const nine: Polygon[] = [[
                ...curve(0, 2, 0, .9, .74, 0, 1.94, 0), ...curve(1.94, 0, 3.07, 0, 3.79, .7, 3.93, 2),
                ...curve(2.62, 2, 2.62, .65, 1.18, .65, 1.18, 2),
            ], [
                ...curve(3.93, 2, 4.16, 4.51, 3.57, 6, 1.9, 6),
                ...curve(1.9, 6, .85, 6, .22, 5.42, .1, 4.4),
                ...curve(1.25, 4.4, 1.32, 5.23, 2.74, 5.44, 2.77, 3.48),
                ...curve(2.77, 3.48, 1.96, 4.48, 0, 3.89, 0, 2),
                ...curve(1.18, 2, 1.18, 3.33, 2.62, 3.33, 2.62, 2),
            ]];
            return { width: 4, face: key === '9' ? nine : nine.map(shape => shape.map(([x, y]) => [4 - x, 6 - y])) };
        }
        default: {
            const { face, width } = indGlyph(key, 0, 'print');
            const span = Math.max(1, Math.round(width * 6 / 16));
            return { width: span, face: face.map(shape => shape.map(([x, y]) => [span * x / width, 6 * y / 16])) };
        }
    }
}

export function bandLine(text: string) {
    let width = 0;
    const letters = Array.from(text, (key, index) => {
        if (index && !/^\d\d$/.test(text[index - 1] + key)) width++;
        const x = width;
        const glyph = figure(key);
        width += glyph.width;
        return { key, x, glyph };
    });
    return { letters, width };
}

// Keep the section of the contour on one side of a grout line.
function clip(shape: Polygon, axis: 0 | 1, value: number, side: number) {
    const out: Polygon = [];
    let prev = shape[shape.length - 1];
    for (const point of shape) {
        const d = (point[axis] - value) * side;
        const start = (prev[axis] - value) * side;
        if (start * d < 0) {
            const t = start / (start - d);
            const i = 1 - axis;
            const v = prev[i] + t * (point[i] - prev[i]);
            out.push(axis === 0 ? [value, v] : [v, value]);
        }
        if (d >= 0) out.push(point);
        prev = point;
    }
    return out;
}

// The cream tiles follow whole-square joints. The black edging is only
// half a tile deep, so its joints stop where they meet a numeral.
function cut(shape: Polygon, pitch: number, place: PlaceTile) {
    const first = (axis: number) => Math.floor(Math.min(...shape.map(p => p[axis])));
    const last = (axis: number) => Math.ceil(Math.max(...shape.map(p => p[axis])));
    const left = first(0), right = last(0), bottom = last(1);
    for (let y = first(1); y < bottom; y++) {
        const row = clip(clip(shape, 1, y, 1), 1, y + 1, -1);
        for (let x = left; x < right; x++) {
            const tile = clip(clip(row, 0, x, 1), 0, x + 1, -1);
            if (tile.length < 3) continue;
            const area = tile.reduce((sum, [a, b], i) => {
                const [u, v] = tile[(i + 1) % tile.length];
                return sum + a * v - u * b;
            }, 0);
            if (Math.abs(area) > .001) place(tile.map(([a, b]) => [a * pitch, b * pitch]), 'letter');
        }
    }
}

export function inlaidBand(design: Design, top: 0 | 1 | 2, pitch: number, place: PlaceTile) {
    const lines = [bandLine(design.text)];
    if (design.line2) lines.push(bandLine(design.line2));
    const subtitle = design.layout === 'subtitle';
    const columns = 2 + Math.max(lines[0].width, Math.ceil((lines[1]?.width ?? 0) * (subtitle ? 2 / 3 : 1)));
    lines.forEach(({ width, letters }, index) => {
        const y = bandStep * index;
        for (let col = 0; col < columns; col++) {
            const box = (row: number, h: number) => rectangle(col * pitch, (y + row) * pitch, pitch, h * pitch);
            for (const [row, h, material] of stripeCourses) place(box(top + row, h), material);
        }
        const scale = index && subtitle ? 2 / 3 : 1;
        const start = (columns - width * scale) / 2;
        const dy = y + (scale < 1 ? top : 0);
        for (const { x, glyph } of letters) {
            for (const poly of glyph.face) cut(poly.map(([u, v]) => [start + (x + u) * scale, dy + v * scale]), pitch, place);
        }
    });
    // Transparent exports keep the cream overhangs of each digit.
    // The wall visible through their counters belongs to the backdrop.
    const width = columns * pitch;
    const beds = lines.map((_, i) => ({ x: 0, y: (bandStep * i + top) * pitch, width, height: 4 * pitch }));
    return { width, height: (6 + bandStep * (lines.length - 1)) * pitch, inset: 0, beds };
}
