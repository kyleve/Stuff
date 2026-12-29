import { rectangle, type PlaceTile, type Polygon } from '../rendering/geometry.ts';

// Keep the large glazed panels intact beneath the raised figures. The relief
// and its shadows follow the same outlines as the editable pieces.
function oval(cx: number, cy: number, rx: number, ry = rx, angle = 0): Polygon {
    return Array.from({ length: 16 }, (_, i) => {
        const x = rx * Math.cos(i * Math.PI / 8);
        const y = ry * Math.sin(i * Math.PI / 8);
        return [cx + x * Math.cos(angle) - y * Math.sin(angle), cy + x * Math.sin(angle) + y * Math.cos(angle)];
    });
}

function reflect(place: PlaceTile, sign: number): PlaceTile {
    return (shape, material, height) => place(shape.map(([x, y]) => [sign * x, y]), material, height);
}

// https://commons.wikimedia.org/wiki/File:Astor_Place_IRT_004_crop.jpg
export function beaver(place: PlaceTile) {
    place(rectangle(-15, -15, 30, 30), 'leaf');
    place(rectangle(-7, -14, 14, 22), 'ivory', 1);
    place(rectangle(-6.5, -13.5, 13, 21), 'ocean');
    for (const side of [-1, 1]) {
        const tile = reflect(place, side);
        tile(rectangle(7, -14, 7, 7), 'leaf', 1);
        tile([[7, -10.5], [10.5, -14], [14, -10.5], [10.5, -7]], 'ochre', 2);
        tile(rectangle(8.5, -7, 4, 16), 'leaf', 1);
        tile(rectangle(10.3, -6.6, 0.4, 14.8), 'leaf', 2);
        for (const y of [-5.8, -3.4, -1, 2.7, 6.4]) {
            for (const edge of [-1, 1]) {
                const down = y < -2 ? -1 : 1;
                tile(oval(10.5 + edge * .82, y + down * .7, .52, 1.2, -.78 * edge * down), 'leaf', 2);
            }
            tile(oval(10.5, y, .42), 'leaf', 2);
        }
        tile(rectangle(8, 9, 6, 4), 'leaf', 1);
        tile(rectangle(8, 9, 4, 4), 'leaf', 2);
        for (const x of [1.5, 4.8]) {
            tile(oval(x, 11, 1.85, .68, -.72), 'leaf', 2);
            tile(oval(x + 1.3, 11, 1.42, .56, .86), 'leaf', 2);
        }
    }

    // The trunk is notched where the beaver has been gnawing at it.
    place([[4.2, -13.5], [6.5, -13.5], [6.5, 7.5], [4.6, 7.5], [4.1, 1], [3.3, -2],
        [2.3, -2.8], [2.9, -3.9], [4.1, -3.7], [4.3, -8], [5.5, -10.2], [4.3, -11.3]], 'umber', 1);
    place([[5.1, -8.4], [5.9, -10], [6.1, 4.3], [5.5, 3.2]], 'ochre', 1);
    place([[-6.5, 7.5], [-6.5, 5], [-3.4, 2.4], [.5, -1.5], [2.4, -.8], [4.6, 3.8], [6.5, 4.8], [6.5, 7.5]], 'umber', 1);
    for (const [x, y, angle] of [[2, 2.1, 1], [-.6, 2.8, -.4], [-2.8, 5.6, -.4], [.8, 5.4, -.5], [4, 6, .4]]) {
        place(oval(x, y, 2.2, 1.16, angle), 'ochre', 1);
    }

    // Broad, flat paddle with diagonal cuts, reaching past the hind feet.
    place(oval(-4, 3.2, 3.6, 1.55, -.86), 'ochre', 1);
    place(oval(-4.2, 3.1, 3.1, 1.22, -.86), 'ivory', 2);
    for (let i = -2; i <= 2; i++) {
        const x = -4.2 + .6 * i, y = 3.1 - .7 * i;
        place([[x - .6, y - .52], [x + .7, y + .42], [x + .5, y + .65]], 'ochre', 2);
    }
    place([[-3.9, 1.7], [-3.5, -2.2], [-3, -4.9], [-1.9, -7.1], [.6, -10.5], [2, -11.9],
        [4.1, -12.3], [5, -12], [5.1, -11.3], [4, -10.6], [4.4, -9.2], [3.6, -8.3],
        [2.1, -7.8], [1.4, -5], [.7, -2.9], [.1, -.9], [-1.6, 1.1]], 'ivory', 1);
    place(oval(-1.18, -3.7, 2.1, 4.56, .36), 'ivory', 2);
    place(oval(1.2, -8.3, 1.78, 2.52, .64), 'ivory', 2);
    for (let i = 0; i < 7; i++) {
        const x = -2.68 + .47 * i, y = -.9 - 1.17 * i;
        place([[x, y], [x + .28, y - 1.08], [x + .35, y - .54]], 'ochre', 2);
    }
    place(oval(3, -8, 2.15, .78, -.54), 'ivory', 2);
    place(oval(-.37, .89, 1.84, .56, -.34), 'ivory', 2);
    for (let i = 0; i < 3; i++) {
        place(oval(4.82, -9.18 + .32 * i, .61, .14, .22), 'ivory', 2);
        place(oval(1.17, .13 + .31 * i, .65, .14, .32), 'ivory', 2);
    }
    place(oval(1.58, -10.78, .54), 'ochre', 2);
    place(oval(3.29, -11.37, .32), 'ink', 2);
    place(oval(4.96, -11.91, .39, .26, .5), 'umber', 2);
}

// https://commons.wikimedia.org/wiki/File:Wall_Street_IRT_008b.JPG
export function stockade(place: PlaceTile) {
    place(rectangle(-15, -10, 30, 20), 'leaf');
    place(rectangle(-14.5, -9.5, 29, 19), 'ivory', 1);
    for (let i = 0; i < 3; i++) place(rectangle(-14 + i * 28 / 3, -9, 28 / 3, 18), 'sky');

    // A Dutch stepped gable rises above the pointed fence posts.
    place([[-4.5, 2], [-4.5, 0], [-3.3, 0], [-3.3, -1.5], [-2.1, -1.5], [-2.1, -3], [-1, -3],
        [-1, -4.5], [1, -4.5], [1, -3], [2.1, -3], [2.1, -1.5], [3.3, -1.5], [3.3, 0],
        [4.5, 0], [4.5, 2]], 'ivory', 1);
    for (const [x, y] of [[-1.13, -1.62], [1.13, -1.62], [0, -2.85]]) {
        place(rectangle(x - .26, y, .52, 1.06), 'umber', 1);
        place(rectangle(x - .04, y, .08, 1.06), 'ivory', 1.3);
    }
    for (let i = 0; i < 40; i++) {
        const x = -14 + i * .7;
        place([[x, 8.5], [x, 1.55], [x + .35, .75], [x + .7, 1.55], [x + .7, 8.5]], 'ochre', 1);
        place([[x, 1.55], [x + .35, .75], [x + .19, 1.55], [x + .15, 8.5], [x, 8.5]], 'umber', 1);
    }
    place(rectangle(-14, 8.4, 28, .6), 'ochre', 1);
    for (const side of [-1, 1]) {
        const tile = reflect(place, side);
        tile([[10.5, 8.4], [10.9, 2], [10.7, -1.4], [9.7, -3.4], [11.3, -2], [11.5, .2],
            [13, -1.2], [11.8, 1.5], [12, 7.8], [12.5, 8.4]], 'umber', 2);
        for (let j = 0; j < 4; j++) {
            const y = -4.6 + 1.5 * j;
            const x = 8.7 - j * .87;
            tile([[x, y + 1], [x + 2.5, y], [11.5, y + .65], [13.9, y], [11.6, y + 1.18],
                [x + 2.5, y + .43]], 'umber', 2);
            for (let i = 0; i < 5; i++) {
                const a = x + (13 - x) * i / 4;
                tile(oval(a, y + .38 + .45 * Math.cos(i * 2), .93, .42, .33 * Math.sin(i * 3 + j)), 'leaf', 2);
            }
        }
        for (let i = 0; i < 11; i++) {
            tile(oval(.64 + 1.25 * i, 8.08, .86, .45, .54 * Math.sin(i * 2)), 'leaf', 2);
        }

        // Leaf garlands dip from the central boss to the outer corners.
        for (let i = 0; i < 12; i++) {
            const x = 2.3 + i;
            const y = -8.6 + 2.1 * Math.sin(Math.PI * i / 11);
            const angle = .51 * Math.cos(Math.PI * i / 11);
            tile(oval(x, y, .83, .4, angle - .62), 'leaf', 2);
            tile(oval(x, y + .58, .77, .37, angle + .63), 'leaf', 2);
        }
    }
    // Two ribbons cross each swag. The central shield has a blue
    // inset between the turned leaves, above the gabled house.
    for (const side of [-1, 1]) {
        const half = reflect(place, side);
        half([[6.5, -6.92], [7.04, -7.09], [8.28, -5.41], [7.58, -5.39]], 'ivory', 2);
        half([[7.67, -7.1], [8.32, -7.05], [6.83, -5.38], [6.1, -5.48]], 'ivory', 2);
        half([[0, -9.32], [1.52, -8.98], [2.65, -9.25], [2.16, -7.81],
            [2.61, -6.49], [1.64, -6.59], [0, -6.91]], 'leaf', 2);
        for (const v of [-8.83, -6.6]) {
            half(oval(2.11, v, .7), 'leaf', 2.3);
            half(oval(2.11, v, .34), 'umber', 1.8);
        }
    }
    place([[-1.38, -8.47], [-.57, -8.42], [0, -8.85], [.57, -8.42], [1.38, -8.47],
        [1.52, -7.3], [0, -7.64], [-1.52, -7.3]], 'sky', 1.7);
}
