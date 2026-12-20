import { rectangle, type PlaceTile, type Polygon } from '../rendering/geometry.ts';

export function tabletFrame(frame: 'astor' | 'union' | 'city', width: number, height: number, place: PlaceTile) {
    if (frame === 'astor') astor(width, height, place);
    else if (frame === 'union') union(width, height, place);
    else city(width, height, place);
}

function course(span: number, pitch: number, cut: (start: number, length: number) => void) {
    const count = Math.max(1, Math.round(span / pitch));
    for (let i = 0; i < count; i++) cut(i * span / count, span / count);
}

function mirror(place: PlaceTile, width: number, height: number, right: boolean, bottom: boolean): PlaceTile {
    return (shape, material, level) =>
        place(shape.map(([x, y]) => [right ? width - x : x, bottom ? height - y : y]), material, level);
}

// https://commons.wikimedia.org/wiki/File:NYCS_IRT_LexAve_AstorPl_WallTiles01.jpg
// The casting seams run through all three courses at Astor Place. Carry
// both the gold fillet and pine moulding around the red corner blocks.
function astor(width: number, height: number, place: PlaceTile) {
    const end = Math.min(15, width * 0.38);
    const bands = [
        [0, 0.8, 'trim', 1], [0.8, 3.5, 'outer', 2], [3.5, 4.2, 'trim', 1], [4.2, 5.8, 'rim', 1],
    ] as const;
    course(width - 2 * end, 15, (x, w) => {
        course(height - 24, 20, (y, h) => place(rectangle(end + x, 12 + y, w, h), 'field'));
        for (const bottom of [false, true]) {
            const row = mirror(place, width, height, false, bottom);
            for (const [a, b, color, level] of bands) row(rectangle(end + x, a, w, b - a), color, level);
            row(rectangle(end + x, 5.8, w, 6.2), 'field');
        }
    });
    for (const right of [false, true]) {
        for (const bottom of [false, true]) {
            const corner = mirror(place, width, height, right, bottom);
            const tile: PlaceTile = (shape, material, level) =>
                corner(shape.map(([x, y]) => [x * end / 15, y]), material, level);
            const edge = (d: number): Polygon => [[15, d], [7 + d, d], [7 + d, 7 + d], [d, 7 + d], [d, height / 2]];
            for (const [a, b, color, level] of bands) tile([...edge(a), ...edge(b).reverse()], color, level);
            tile([...edge(5.8), [15, height / 2]], 'field');
            tile(rectangle(0, 0, 7, 7), 'trim');
            tile(rectangle(0.4, 0.4, 6.2, 6.2), 'accent', 1);
            tile(rectangle(1.2, 1.2, 4.6, 4.6), 'accent', 2);
        }
    }
}

// https://commons.wikimedia.org/wiki/File:NYC_subway_Union_Square_49.JPG
// Each relief cross is a single glazed piece. Four L-shaped cuts leave
// square recesses inside its arms, in line with the raised frame rails.
function union(width: number, height: number, place: PlaceTile) {
    const corner = Math.min(height / 3, 22, width * 0.38);
    const rail = corner * 0.77;
    const span = width - 2 * corner;
    const bands = [[0, 0.435, 'outer', 1], [0.435, 0.565, 'accent', 2], [0.565, 0.77, 'rim', 1]] as const;
    for (const bottom of [false, true]) {
        const row = mirror(place, width, height, false, bottom);
        course(span, corner, (x, w) => {
            for (const [a, b, color, level] of bands) {
                row(rectangle(corner + x, a * corner, w, (b - a) * corner), color, level);
            }
        });
    }
    for (const right of [false, true]) {
        const side = mirror(place, width, height, right, false);
        for (const [a, b, color, level] of bands) {
            side(rectangle(a * corner, corner, (b - a) * corner, height - 2 * corner), color, level);
        }
        for (const bottom of [false, true]) {
            const tile = mirror(place, width, height, right, bottom);
            const c = corner / 2, a = corner * 0.435, b = corner * 0.565;
            tile([[a, 0], [b, 0], [b, a], [corner, a], [corner, b], [b, b],
                [b, corner], [a, corner], [a, b], [0, b], [0, a], [a, a]], 'accent', 2);
            const d = corner * 0.17;
            const notch: Polygon = [[0, 0], [a, 0], [a, a - d], [a - d, a - d], [a - d, a], [0, a]];
            for (const u of [-1, 1]) {
                for (const v of [-1, 1]) {
                    tile(notch.map(([x, y]) => [c + u * (c - x), c + v * (c - y)]), 'outer', 1);
                    tile(rectangle(c + u * (c - a), c + v * (c - a), u * d, v * d), 'trim');
                }
            }
        }
        side(rectangle(rail, corner, corner - rail, height - 2 * corner), 'field');
    }
    course(span, 28, (x, w) => {
        course(height - 2 * rail, 35, (y, h) => place(rectangle(corner + x, rail + y, w, h), 'field'));
    });
}

// https://commons.wikimedia.org/wiki/File:City_Hall_Station_(32092)b.jpg
// Old City Hall has two reeded frames separated by amber faience. The
// outer one turns at a mitre. The inner one opens into ivory fan ends.
function city(width: number, height: number, place: PlaceTile) {
    const reeds = [
        [0, 0.2, 'trim', 1], [0.2, 0.32, 'accent', 2], [0.32, 0.64, 'rim', 1],
        [0.64, 0.76, 'accent', 2], [0.76, 1, 'trim', 1],
    ] as const;
    const span = width - 56;
    course(span, 14, (x, w) => {
        course(height - 33, 22, (y, h) => place(rectangle(28 + x, 16.5 + y, w, h), 'field'));
    });
    for (const bottom of [false, true]) {
        const rail = mirror(place, width, height, false, bottom);
        course(span, 22, (x, w) => {
            rail(rectangle(28 + x, 4.5, w, 8.5), 'outer');
            for (const [a, b, color, level] of reeds) {
                rail(rectangle(28 + x, 13 + a * 3.5, w, (b - a) * 3.5), color, level);
            }
        });
        course(width - 9, 22, (x, w) => {
            for (const [a, b, color, level] of reeds) {
                rail(rectangle(4.5 + x, a * 4.5, w, (b - a) * 4.5), color, level);
            }
        });
        for (const right of [false, true]) {
            const tile = mirror(place, width, height, right, bottom);
            tile(rectangle(4.5, 4.5, 23.5, 17), 'outer');
            if (!bottom) tile(rectangle(4.5, 21.5, 23.5, height - 43), 'outer');
            const turn = (x: number, y: number, depth: number, t: number): Polygon => {
                const x1 = x - (1 - t) * depth, y1 = y + t * depth;
                return t === 1 ? [[x, y1], [x, height / 2]] : [[x, y1], [x1, y1], [x1, height / 2]];
            };
            const fan = (d: number): Polygon => [
                [9.6 + d, height / 2], [9.6 + d, 20], [9.3 + d, 19.2], [8.3 + d, 18.6],
                [8.3 + d, 13 + d], [14.6 - 0.45 * d, 13 + d], [15 - 0.45 * d, 14.4 + d],
                [16 - 0.45 * d, 15.3 + d], [28 - d, 23.4 + 0.48 * d], [28 - d, height / 2],
            ];
            for (const [a, b, color, level] of reeds) {
                tile([...turn(4.5, 0, 4.5, a), ...turn(4.5, 0, 4.5, b).reverse()], color, level);
                tile([...turn(28, 13, 3.5, a), ...turn(28, 13, 3.5, b).reverse()], color, level);
            }
            for (const [a, b, color, level] of reeds) {
                tile([...fan(3.5 * a), ...fan(3.5 * b).reverse()], color, level);
            }
            tile(fan(3.5), 'field');
        }
    }
}

export const stepInset = 7;

// The 28 and 50 Street castings step in at each corner. Divide each
// straight run into separate blocks while keeping the miters intact.
// https://www.nycsubway.org/perl/show?7864 and ?7865
export function stepped(width: number, height: number, tile: PlaceTile) {
    const corner = stepInset;
    course(width - 2 * corner, 17, (x, w) => tile(rectangle(corner + x, 0, w, height), 'field', 1));
    for (const right of [false, true]) {
        const side = mirror(tile, width, height, right, false);
        side(rectangle(0, corner, corner, height - 2 * corner), 'field', 1);
        for (const bottom of [false, true]) {
            const quadrant = mirror(tile, width, height, right, bottom);
            const outline = (d: number): Polygon => [
                [width / 2, d], [corner + d, d], [corner + d, corner + d], [d, corner + d], [d, height / 2],
            ];
            for (const [a, b, material, z] of [
                [0, 1.3, 'trim', 1.4], [1.3, 3.6, 'outer', 2], [3.6, 4.8, 'rim', 2.2], [4.8, 6, 'trim', 1.6],
            ] as const) {
                quadrant([...outline(a), ...outline(b).reverse()], material, z);
            }
        }
    }
}
