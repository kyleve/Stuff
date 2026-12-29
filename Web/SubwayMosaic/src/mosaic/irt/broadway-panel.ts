import { curve, rectangle, type Material, type PlaceTile, type Point, type Polygon } from '../../rendering/geometry.ts';

// Scale from the five-by-eight-foot panel. Its 84 columns of glass
// fit between the steel flanges in a bay of twenty upright tiles.
// https://s-media.nyc.gov/agencies/lpc/lp/1096.pdf#page=9
// https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_Broadway_001.JPG
export const panelWidth = 84;
export const panelHeight = 136;

// Read the stepped outline from the nearest edge. Cutting the grid
// once leaves a separate piece at every turn of the white fret without
// stacking several complete rectangles behind the center.
function ground(x: number, y: number): Material {
    if (x >= 27 && y < 124) return fret(x - 27, y);
    if (x < 3 || y >= 133) return 'trim';
    // At the foot, the blue band steps in to make room for the
    // loose end of the rope. The gold ground continues between them.
    if (y >= 119) {
        if (x >= 27 && y === 124) return 'ivory';
        if (x >= 27 && y > 124) return 'rim';
        const turn = Math.min(24 - x, y - 122, 132 - y);
        if (turn > 0) return 'outer';
        if (turn === 0) return 'ivory';
        if (turn >= -3) return 'trim';
        return 'ivory';
    }
    const step = Math.min(x - 13, y - 12);
    if (step < 0) return 'outer';
    if (step === 0 || step === 4 || y === 118) return 'ivory';
    return step < 4 ? 'trim' : 'rim';
}

// Five blue squares in one continuous cream outline. The neck
// between two squares has a one-piece step either side of the stem.
function fret(x: number, y: number): Material {
    const edge = Math.min(x, y, 123 - y);
    if (edge < 3) return 'field';
    if (edge === 3) return 'ivory';
    if (edge < 6) return 'outer';
    const row = (y - 6) % 24;
    if (row > 16) {
        if (x === 14) return 'accent';
        if ((x === 11 && row >= 18 && row <= 22) || (x === 12 && (row < 19 || row > 21))) return 'ivory';
        return 'outer';
    }
    if (x === 6 || y === 6 || y === 118) return 'ivory';
    if (row === 0 || row === 16) {
        if (x < 13) return 'ivory';
        return x === 14 ? 'accent' : 'outer';
    }
    if ((row === 2 || row === 14) && x >= 10) return 'accent';
    if (x === 14 && (row < 2 && y > 7 || row > 14 && y < 117)) return 'accent';
    if (x === 8 && row >= 3 && row < 14) return 'accent';
    if (x >= 10 && row >= 4 && row <= 12) return 'trim';
    return 'outer';
}

function flower(tile: PlaceTile, x: number, y: number, r: number, half = false) {
    const at = (turn: number, radius: number): Point => [
        x + r * radius * Math.cos(Math.PI * turn / 8), y + r * radius * Math.sin(Math.PI * turn / 8),
    ];
    for (let i = half ? 4 : 0; i < (half ? 12 : 16); i++) {
        tile([at(i, .72), at(i, .92), at(i + .5, 1), at(i + 1, .92), at(i + 1, .72)], 'rim');
        tile([at(i, .39), at(i, .72), at(i + 1, .72), at(i + 1, .39)], 'ivory');
        if (i % 2 === 0) tile([[x, y], at(i, .39), at(i + 1, .39), at(i + 2, .39)], 'umber', .13);
    }
}

// A second flower has four dark green leaves inside a gold square.
function leaves(tile: PlaceTile, x: number, y: number) {
    for (let turn = 0; turn < 4; turn++) {
        const at = (u: number, v: number): Point => {
            switch (turn) {
                case 0: return [x + u, y + v];
                case 1: return [x - v, y + u];
                case 2: return [x - u, y - v];
                default: return [x + v, y - u];
            }
        };
        tile([at(2.4, 2.1), at(4, 2.1), at(4, 4), at(2.4, 4)], 'ochre');
        for (let i = -2; i < 2; i++) {
            const point = (j: number, r: number) => at(r * Math.cos(j * Math.PI / 8), r * Math.sin(j * Math.PI / 8));
            tile([point(i, 2.3), point(i, 4), point(i + 1, 4), point(i + 1, 2.3)], 'accent');
            tile([point(i, 1), point(i, 2.3), point(i + 1, 2.3), point(i + 1, 1)], 'outer');
        }
        tile([at(1.3, 0), at(2.1, -.76), at(3.24, 0), at(2.1, .76)], 'outer');
        tile([at(2.7, 1.52), at(3.31, 1.27), at(3.68, 2.08), at(2.76, 2.63), at(2.11, 2.15)], 'accent');
        tile([at(3.21, -1.08), at(4.11, -.53), at(4.26, .54), at(3.24, 1.07), at(2.25, .82)], 'rim');
        tile([at(0, 0), at(1, -1), at(1, 1)], 'field');
    }
}

function twist(tile: PlaceTile, along: (u: number, v: number) => Point, length: number) {
    const n = Math.round(length / 1.32);
    for (let i = 0; i < n; i++) {
        const a = i * length / n, b = (i + 1) * length / n;
        const color = i % 2 ? 'ochre' : 'accent';
        for (const v of [-1, 0]) {
            tile([along(a + v, v), along(b + v, v), along(b + v + 1, v + 1), along(a + v + 1, v + 1)], color);
        }
    }
}

// Keep the two edges of the scroll together as they taper into a point.
function curl(tile: PlaceTile, a: Polygon, b: Polygon) {
    for (let i = 2; i < a.length; i += 2) tile([a[i - 2], a[i], b[i], b[i - 2]], 'accent');
}

export function broadwayPanel(tile: PlaceTile) {
    for (let x = 0; x < panelWidth; x++) {
        const col = Math.min(x, panelWidth - 1 - x);
        for (let y = 0; y < panelHeight; y++) tile(rectangle(x, y, 1, 1), ground(col, y));
    }
    for (const side of [-1, 1]) {
        const half: PlaceTile = (shape, material, level) => tile(
            shape.map(([x, y]) => [side === -1 ? x : panelWidth - x, y]), material, level);
        twist(half, (u, v) => [8 + v, 7 + u], 121);
        twist(half, (u, v) => [8 + u, 7 + v], 18);
        flower(half, 27, 7, 3.54, true);
        for (let i = 0; i <= 7; i++) flower(half, 8, 7 + i * 121 / 7, 3.54);
        for (const y of [22, 113]) leaves(half, 22.2, y);
        curl(half, curve(10, 127, 13, 126, 13, 131, 16, 129), curve(10, 129, 13, 128, 13, 132, 16, 129.6));
        curl(half, curve(16, 129, 18, 127, 20, 125, 22, 128), curve(16, 129.6, 18, 128, 20, 126, 22, 128));
        for (let y = 26; y < 118; y += 24) {
            for (const dy of [-1, 1]) {
                const leaf: PlaceTile = (shape, color) => half(shape.map(([u, v]) => [33 + u, y + dy * v]), color);
                curl(leaf, curve(.5, 1.85, .3, 4.26, 4.24, 3.22, 5, 0), curve(1.42, 1.73, 1.92, 3, 3.82, 1.71, 4, 0));
                leaf([[0, 2.03], [.5, 1.22], [1.56, 1.12], [1.88, 1.97], [1, 2.79]], 'accent');
                leaf([[2.6, 0], [3.68, .85], [4.8, 0]], 'accent');
            }
        }
    }
}

// Turn the two floral ropes around the name in the lettering adaptation.
export function broadwayFrame(width: number, height: number, tile: PlaceTile) {
    const bands: Material[] = ['field', 'trim', 'trim', 'ivory', 'outer', 'outer', 'outer', 'outer',
        'outer', 'outer', 'outer', 'outer', 'ivory', 'trim', 'trim', 'ivory', 'rim', 'rim', 'accent'];
    for (let x = 0; x < width; x++) {
        for (let y = 0; y < height; y++) {
            const edge = Math.min(x, width - 1 - x, y, height - 1 - y);
            tile(rectangle(x, y, 1, 1), bands[edge] ?? 'field');
        }
    }
    function chain(length: number, along: (u: number, v: number) => Point, corners: boolean) {
        const n = Math.max(1, Math.round(length / 17));
        twist(tile, along, length);
        const margin = corners ? 0 : 1;
        for (let i = margin; i <= n - margin; i++) flower(tile, ...along(i * length / n, 0), 3.37);
    }
    for (const x of [8, width - 8]) chain(height - 16, (u, v) => [x + v, 8 + u], false);
    for (const y of [8, height - 8]) chain(width - 16, (u, v) => [8 + u, y + v], true);
    for (const x of [16, width - 16]) {
        for (const y of [16, height - 16]) leaves(tile, x, y);
    }
}
