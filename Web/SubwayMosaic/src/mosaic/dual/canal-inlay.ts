import { curve, rectangle, type Material, type PlaceTile, type Point, type Polygon } from '../../rendering/geometry.ts';

// The braid and the flourishes around 華埠 turn in short pieces of
// glass. Cut across the curve so each joint follows the turn.
// https://commons.wikimedia.org/wiki/File:NYC,_Canal_St.jpg
// https://commons.wikimedia.org/wiki/File:Canal_Street_Mosaic_Tile.jpg
function ribbon(path: Polygon, width: number, material: Material, place: PlaceTile) {
    const length = [0];
    for (let i = 1; i < path.length; i++) {
        const [x, y] = path[i - 1];
        length.push(length[i - 1] + Math.hypot(path[i][0] - x, path[i][1] - y));
    }
    const span = length[length.length - 1];
    const count = Math.max(1, Math.round(span / 1.12));
    let edge = 1;
    const at = (next: number): Point => {
        const s = span * next / count;
        while (edge + 1 < path.length && length[edge] < s) edge++;
        const [x, y] = path[edge - 1];
        const u = (s - length[edge - 1]) / (length[edge] - length[edge - 1]);
        return [x + u * (path[edge][0] - x), y + u * (path[edge][1] - y)];
    };
    const steps = Array.from({ length: count + 1 }, (_, i) => at(i));
    let previous: Point[] = [];
    for (const [i, [x, y]] of steps.entries()) {
        const [a, b] = steps[Math.max(0, i - 1)];
        const [c, d] = steps[Math.min(count, i + 1)];
        const half = width / (2 * Math.hypot(d - b, c - a));
        const ends = [-1, 1].map((s): Point => [x + s * half * (d - b), y - s * half * (c - a)]);
        if (i) place([previous[0], ends[0], ends[1], previous[1]], material);
        previous = ends;
    }
}

function jewel(x: number, y: number, place: PlaceTile) {
    for (const s of [-1, 1]) {
        place([[x + .88 * s, y + .32 * s], [x + .57 * s, y - .8 * s],
            [x - .31 * s, y - .99 * s], [x - .88 * s, y - .32 * s]], 'outer');
    }
}

// One field of glass sits on each side of the name. Only the
// flourishes are reflected. The two characters have distinct strokes.
export function inscription(left: boolean, place: PlaceTile) {
    const flourish: PlaceTile = (shape, material) =>
        place(left ? shape : shape.map(([x, y]) => [18 - x, y]), material);
    const crown = curve(.94, 5.8, 1.53, 2.36, 5.96, .67, 8.27, 3.23);
    const curl = curve(7.49, 4.9, 10.28, -1.7, 15.25, 8.17, 17, 4.32);
    const base = [
        ...curve(1.34, 21.81, 3.75, 16.52, 7.2, 22.84, 10.77, 22.02),
        ...curve(10.77, 22.02, 13.19, 21.52, 13.35, 19.96, 13.41, 18.06).slice(1),
    ];
    const tip = curve(12.96, 20.72, 16.64, 24.78, 18.22, 19.62, 16.15, 19.63);
    for (const [width, material] of [[2.57, 'trim'], [1, 'letter']] as const) {
        for (const path of [crown, curl, base, tip]) ribbon(path, width, material, flourish);
    }
    jewel(11.98, 2.18, flourish);
    jewel(5.62, 21.63, flourish);
    const line = (x: number, y: number, right: number, end: number) =>
        ribbon([[x, y], [right, end]], 1.13, 'letter', place);
    if (left) {
        line(6.15, 5, 6.15, 9.1);
        line(11.79, 5, 11.79, 9.1);
        line(3, 6.56, 15.9, 6.56);
        line(4, 8.8, 14.78, 8.8);
        line(5.38, 9.05, 5.38, 13.51);
        line(12.52, 9.05, 12.52, 13.51);
        line(2, 11.15, 16.4, 11.15);
        line(3.72, 13.44, 15, 13.44);
        line(2.08, 15.76, 16.3, 15.76);
        line(9.1, 8.9, 9.1, 19.14);
    } else {
        line(4.89, 5.43, 4.89, 11.75);
        line(2.63, 8, 7.45, 8);
        line(2.67, 13, 7.61, 11.12);
        line(9.02, 8, 9.02, 19.89);
        line(10.31, 7.9, 11.68, 5.59);
        for (const y of [7.65, 11.53]) {
            line(9.02, y, 15.13, y);
            line(14.63, y, 14.63, y + 1.98);
            line(9.02, y + 1.98, 15.13, y + 1.98);
        }
        line(2.81, 15.8, 15.88, 15.8);
    }
}

export function sideBand(rows: number, braid: boolean, tile: PlaceTile) {
    if (braid) {
        const count = Math.round((rows - 3) / 4.92);
        // A closed loop at either end, with a crossing between eyes.
        const h = (rows - 4) / count;
        for (let i = 0; i < count; i++) {
            const top = 2 + i * h, bottom = top + h;
            for (const s of [-1, 1]) {
                const x = 2.5 + s * 1.65;
                ribbon(curve(2.5, top, x, top + (i ? 1.44 : 0), x, bottom - (i + 1 < count ? 1.44 : 0), 2.5, bottom),
                    .93, 'trim', tile);
            }
        }
    } else {
        for (let row = 1; row < rows - 1; row++) {
            const step = row % 4;
            for (let col = 0; col < 4; col++) {
                if (col === 0 || col === 3 || (col === 1 ? step === 2 : step === 0)) {
                    tile(rectangle(.5 + col, row, 1, 1), 'trim');
                }
            }
        }
    }
}
