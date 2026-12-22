import { rectangle, type Material, type PlaceTile, type Point } from '../rendering/geometry.ts';

export const irtInset = 9;

// The 33rd Street tablet has a different ornament along each edge. Fit a
// whole number of each motif so longer names never cut through a flower.
export function irtFrame(width: number, height: number, tile: PlaceTile): void {
    function grid(x: number, y: number, w: number, h: number, material: Material) {
        for (let j = 0; j < h; j++) {
            for (let i = 0; i < w; i++) tile(rectangle(x + i, y + j, 1, 1), material);
        }
    }

    grid(-9, -9, width + 18, 1, 'outer');
    grid(0, -8, width, 2, 'outer');
    grid(0, -6, width, 1, 'rim');
    repeat(width, 12, (x, y) => [x, y - 5], vine, tile);
    grid(0, -1, width, 1, 'rim');

    for (const side of [-1, 1]) {
        const edge = side < 0 ? 0 : width;
        grid(side < 0 ? -9 : width + 8, -8, 1, 8, 'outer');
        rosette(edge + 4 * side, -4, tile);
        grid(side < 0 ? -9 : width + 6, 0, 3, height + 8, 'outer');
        grid(side < 0 ? -6 : width + 5, 0, 1, height + 8, 'rim');
        repeat(height + 3, 6, (y, x) => [edge + side * (x + 1), y], bell, tile);
        grid(side < 0 ? -1 : width, 0, 1, height + 3, 'rim');
    }

    grid(0, height, width, 1, 'rim');
    for (let i = 0; i < width; i++) {
        tile(rectangle(i, height + 1, 1, 1), i % 2 ? 'trim' : 'letter');
        tile(rectangle(i, height + 2, 1, 1), i % 2 ? 'letter' : 'trim');
    }
    grid(-5, height + 3, width + 10, 1, 'rim');
    repeat(width + 7, 11, (x, y) => [x - 5, y + height + 4], lozenge, tile);
    boss(width + 2, height + 4, tile);
    grid(-5, height + 7, width + 10, 1, 'rim');
    grid(-9, height + 8, width + 18, 1, 'outer');
}

function repeat(
    length: number, pitch: number, transform: (x: number, y: number) => Point,
    motif: (tile: PlaceTile) => void, tile: PlaceTile,
) {
    const count = Math.round(length / pitch);
    const scale = length / (pitch * count);
    for (let i = 0; i < count; i++) {
        motif((shape, material) => tile(shape.map(([x, y]) => transform((pitch * i + x) * scale, y)), material));
    }
}

// Cut a band at each column. Coincident edges close a row of tiles with a
// triangle at a leaf tip, without inserting a zero-area piece beyond it.
function band(tile: PlaceTile, materials: Material[], edges: number[][]) {
    for (let x = 0; x + 1 < edges.length; x++) {
        const a = edges[x], b = edges[x + 1];
        materials.forEach((material, row) => {
            const shape: Point[] = [[x, a[row]], [x + 1, b[row]]];
            if (b[row] !== b[row + 1]) shape.push([x + 1, b[row + 1]]);
            if (a[row] !== a[row + 1]) shape.push([x, a[row + 1]]);
            if (shape.length > 2) tile(shape, material);
        });
    }
}

function vine(tile: PlaceTile) {
    const leaf = [
        [0, 1.65, 1.65, 1.65, 1.65, 2.35, 4],
        [0, 1.1, 1.6, 2.15, 2.15, 2.85, 4],
        [0, 0.7, 1.5, 2.1, 2.65, 3.35, 4],
        [0, 0.5, 1.3, 2.0, 2.8, 3.5, 4],
        [0, 0.7, 1.1, 1.5, 2.65, 3.35, 4],
        [0, 1.1, 1.1, 1.1, 2.15, 2.85, 4],
        [0, 0.9, 0.9, 0.9, 1.65, 2.35, 4],
    ];
    const colors: Material[] = ['trim', 'letter', 'outer', 'trim', 'accent', 'trim'];
    band(tile, colors, leaf);
    band((shape, color) => tile(shape.map(([x, y]) => [x + 6, 4 - y]), color), colors, leaf);
}

function bell(tile: PlaceTile) {
    band(tile, ['trim', 'outer', 'letter', 'outer', 'trim'], [
        [0, 1.7, 1.7, 2.3, 2.3, 4],
        [0, 1.7, 1.7, 2.3, 2.3, 4],
        [0, 1.0, 1.6, 2.4, 3.0, 4],
        [0, 0.9, 1.6, 2.4, 3.1, 4],
        [0, 0.8, 1.5, 2.5, 3.2, 4],
        [0, 0.3, 1.3, 2.7, 3.7, 4],
        [0, 1.7, 1.7, 2.3, 2.3, 4],
    ]);
}

function boss(x: number, y: number, tile: PlaceTile) {
    for (let i = 0; i < 3; i++) {
        for (let j = 0; j < 3; j++) tile(rectangle(x + i, y + j, 1, 1), i === 1 && j === 1 ? 'accent' : 'trim');
    }
}

function lozenge(tile: PlaceTile) {
    boss(0, 0, tile);
    const cuts = Array.from({ length: 9 }, (_, x) => {
        const d = Math.abs(4 - x) * 0.375;
        return [0, d, 1.5, 3 - d, 3];
    });
    band((shape, color) => tile(shape.map(([x, y]) => [x + 3, y]), color), ['letter', 'accent', 'accent', 'letter'], cuts);
}

function rosette(cx: number, cy: number, tile: PlaceTile) {
    // Reflect one eighth of the flower across its axes and diagonals.
    for (const dx of [-1, 1]) {
        for (const dy of [-1, 1]) {
            const petal: PlaceTile = (shape, color) => {
                tile(shape.map(([x, y]) => [cx + dx * x, cy + dy * y]), color);
                tile(shape.map(([x, y]) => [cx + dx * y, cy + dy * x]), color);
            };
            petal([[0, 0], [1, 0], [0.7, 0.7]], 'letter');
            petal([[1, 0], [2, 0], [2, 1], [0.7, 0.7]], 'accent');
            petal([[0.7, 0.7], [2, 1], [1.5, 1.5]], 'outer');
            petal([[2, 0], [3, 0], [3, 1], [2, 1]], 'outer');
            petal([[3, 0], [4, 0], [4, 1], [3, 1]], 'trim');
            petal([[2, 1], [3, 1], [3, 1.6]], 'trim');
            petal([[2, 1], [3, 1.6], [2.3, 2.3], [1.5, 1.5]], 'accent');
            petal([[3, 1], [4, 1], [4, 2], [3, 1.6]], 'trim');
            petal([[3, 1.6], [4, 2], [4, 3]], 'trim');
            petal([[3, 1.6], [4, 3], [3, 3], [2.3, 2.3]], 'outer');
            petal([[3, 3], [4, 3], [4, 4]], 'trim');
        }
    }
}
