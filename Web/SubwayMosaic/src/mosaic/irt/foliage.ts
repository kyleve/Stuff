import { rectangle, type Material, type PlaceTile, type Point } from '../../rendering/geometry.ts';

function bead(x: number, y: number, radius: number) {
    return Array.from({ length: 10 }, (_, i): Point => [
        x + radius * Math.cos(i * Math.PI / 5), y + radius * Math.sin(i * Math.PI / 5),
    ]);
}

export interface Foliage {
    vine: Material;
    leaf?: Material;
    tip: Material;
    sash?: Material;
    bellPitch: number;
}

// The bells hang from an oval and a pair of beads. Fit whole
// flowers after a second line or a smaller caption changes the height.
export function bells(h: number, tile: PlaceTile, { leaf, vine, tip: tipColor, sash, bellPitch }: Foliage) {
    const count = Math.max(1, Math.round((h - 4) / bellPitch));
    const step = (h - 4) / count;
    for (const sign of [-1, 1]) {
        const tip: PlaceTile = (shape, color) => tile(shape.map(([x, y]) => [x * sign, y]), color);
        tip([[0, .27], [.52, .36], [.81, .7], [.87, 1.12], [.87, 1.71], [0, 1.71]], leaf ?? vine);
        tip([[0, 1.71], [.87, 1.71], [.87, 2.41], [.66, 2.92], [0, 3.16]], leaf ?? vine);
    }
    for (let i = 0; i <= count; i++) {
        const y = 4 + i * step;
        for (const d of [.23, .68]) tile(bead(0, y - d, .23), leaf ?? vine);
        if (i === count) break;
        for (const sign of [-1, 1]) {
            const half: PlaceTile = (shape, color) => tile(shape.map(([x, v]) => [x * sign, y + v * step / 5.6]), color);
            half([[0, 0], [.57, .27], [.85, .63], [.9, 1.19], [0, 1.19]], leaf ?? vine);
            half(rectangle(0, 1.19, .9, 1.23), leaf ?? vine);
            half([[0, 2.42], [.9, 2.42], [1.02, 3.28], [.71, 3.54], [0, 3.54]], tipColor);
            if (sash) half([[0, 2.42], [.9, 2.42], [.94, 3.07], [0, 3.07]], sash);
            half([[.71, 3.54], [1.02, 3.28], [1.61, 3.93], [.93, 4.13], [.49, 4.04]], tipColor);
            half([[0, 3.54], [.71, 3.54], [.47, 4.16], [0, 4.68]], tipColor);
        }
    }
}

// Rest a curled leaf inside the crest of the stem. The small
// fan opens the other way at each trough.
function leaf(tile: PlaceTile, color: Material, tipColor: Material) {
    tile([[-2.31, 3.46], [-2.04, 2.78], [-1.29, 2.06], [-.58, 1.77], [-.22, 2.71], [-1.02, 2.9]], tipColor);
    tile([[-.58, 1.77], [.39, 1.36], [1.59, 1.72], [.88, 2.21], [-.22, 2.71]], color);
    tile([[1.59, 1.72], [2.34, 2.16], [1.94, 2.21], [1.51, 2.69], [1.62, 3.03],
        [1.95, 3.21], [1.16, 3.35], [.64, 3.01], [.88, 2.21]], color);
}

function fan(tile: PlaceTile, color: Material, tipColor: Material) {
    tile([[-2, 1.62], [-1.6, 1.04], [-1.09, .94], [-.77, .36], [.2, .95], [.74, 2.64], [-.16, 2.45]], color);
    tile([[.2, .95], [.38, .54], [1.22, .98], [1.36, 1.53], [1.75, 1.74], [1.88, 2.2],
        [1.28, 2.06], [1.15, 2.45], [.74, 2.64]], color);
    tile([[-2, 1.62], [-.16, 2.45], [-1.2, 2.45], [-1.65, 2.18], [-1.79, 1.94]], tipColor);
}

// The two stems turn back at the central joint of the wide tablet.
export function vine(width: number, tile: PlaceTile, pattern: Foliage) {
    if (width >= 98) {
        stem(width / 2, tile, pattern);
        stem(width / 2, (shape, color) => tile(shape.map(([x, y]) => [width - x, y]), color), pattern);
    } else stem(width, tile, pattern);
}

function stem(width: number, tile: PlaceTile, pattern: Foliage) {
    const { vine, leaf: color = vine, tip } = pattern;
    const peaks = Math.max(2, Math.round((width - 5) / 12));
    const step = (width - 4.8) / peaks;
    const at = (x: number): PlaceTile => (shape, color) =>
        tile(shape.map(([u, v]) => [x + u * step / 12, v]), color);
    const stem = (i: number, edge: number): Point => [
        2.4 + i * step / 14, 1.76 + 1.22 * Math.cos(Math.PI * i / 7) + edge * .49,
    ];
    for (let i = 0; i < 14 * peaks; i++) {
        tile([stem(i, 0), stem(i + 1, 0), stem(i + 1, 1), stem(i, 1)], vine);
    }
    for (let i = 0; i < peaks; i++) {
        leaf(at(2.4 + step * (i + .5)), color, tip);
        if (i) fan(at(2.4 + step * i), color, tip);
    }
    for (const side of [-1, 1]) {
        const curl: PlaceTile = (shape, color) =>
            tile(shape.map(([x, y]) => [side < 0 ? x : width - x, y]), color);
        curl([[2.4, 3.47], [1.1, 3.33], [.25, 2.57], [.22, 1.47], [1.08, .73],
            [1.54, 1.62], [.67, 2.07], [1.17, 2.91], [2.4, 2.98]], vine);
        curl([[1.08, .73], [2.14, .71], [3.67, .97], [5.09, .56], [4.22, 1.56],
            [3.23, 1.87], [2.35, 1.55], [1.54, 1.62]], color);
        curl([[1.54, 1.62], [2.35, 1.55], [2.47, 2.12], [2.06, 2.62], [1.26, 2.55], [1.64, 2.22]], color);
    }
}

// Each corner of the Columbus Circle panel has four pale bells
// pointing outwards and a smaller green flower between each pair.
// https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg
export function rosette(tile: PlaceTile) {
    for (const sx of [-1, 1]) {
        for (const sy of [-1, 1]) {
            function petals(shape: Point[], color: Material) {
                tile(shape.map(([x, y]) => [x * sx, y * sy]), color);
                tile(shape.map(([x, y]) => [y * sx, x * sy]), color);
            }
            petals([[0, .18], [1.24, .09], [2.17, .17], [2.66, .64], [1.77, 1.04], [1.26, 1.75]], 'trim');
            petals([[2.27, 0], [3.46, 0], [2.91, .65], [2.43, .61]], 'trim');
            petals([[.59, .59], [1.13, .36], [1.77, .65], [1.2, 1.2]], 'rim');
            petals([[1.2, 1.2], [1.77, .65], [2.39, 1.29], [1.84, 1.84]], 'rim');
            petals([[1.84, 1.84], [2.39, 1.29], [3.04, 1.84], [2.47, 2.47]], 'rim');
            petals([[3.04, 1.84], [3.47, 1.73], [3.92, 1.92], [3.41, 2.63], [2.47, 2.47]], 'rim');
            petals([[2.47, 2.47], [3.41, 2.63], [3.42, 3.42]], 'rim');
            tile(bead(3.68 * sx, 3.68 * sy, .28), 'rim');
        }
        tile(bead(3.68 * sx, 0, .28), 'trim');
        tile(bead(0, 3.68 * sx, .28), 'trim');
    }
    tile(bead(0, 0, .37), 'rim');
}

// Four diagonal knots meet in a small ochre disc. Leave a square
// of dark glass between the two tips on each side of the knot.
// https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_007.jpg
export function springRosette(tile: PlaceTile) {
    for (let i = -4; i < 4; i++) {
        for (let j = -4; j < 4; j++) tile(rectangle(i * 1.125, j * 1.125, 1.125, 1.125), 'trim');
    }
    for (const sx of [-1, 1]) {
        for (const sy of [-1, 1]) {
            const cut: PlaceTile = (shape, color) => tile(shape.map(([x, y]) => [x * sx, y * sy]), color);
            for (const swap of [true, false]) {
                const part = (shape: Point[]) => cut(shape.map(([x, y]) => swap ? [y, x] : [x, y]), 'accent');
                part([[0, 0], [1.21, .3], [1.66, .62], [1.27, 1.27]]);
                part([[0, 0], [1.58, 0], [2.16, .38], [1.21, .68]]);
                part([[2.14, .92], [2.97, .23], [2.82, 1.21], [3.67, 1.51], [3.03, 2.3], [2.32, 1.81]]);
                part([[2.76, 2.22], [3.73, 1.54], [4.45, 2.09], [3.9, 2.72], [4.33, 3.79], [3.48, 3.48]]);
                part([[2.27, 2.27], [2.89, 1.89], [3.91, 2.71], [3.52, 3.52]]);
            }
            const point = (u: number, v: number): Point => [1.8 + .6 * (u - v), 1.8 + .6 * (u + v)];
            for (let i = -1; i < 2; i++) {
                for (let j = -1; j < 2; j++) {
                    cut([point(i, j), point(i + 1, j), point(i + 1, j + 1), point(i, j + 1)], 'umber');
                }
            }
            cut(bead(4.23, 4.23, .22), 'accent');
        }
        tile(bead(4.23 * sx, 0, .22), 'accent');
        tile(bead(0, 4.23 * sx, .22), 'accent');
    }
    tile(bead(0, 0, .63), 'accent');
}
