import { curve, type Point } from '../../rendering/geometry.ts';
import { indSquare as pitch, type Wall, type WallSubject, type WallTile } from './geometry.ts';
import { glassRows } from './inlay.ts';

const shadow = '#132023', teal = '#174744', green = '#3d6538';
const lime = '#afb347', olive = '#818b30', gold = '#c3b652';

// The lizard climbs above and to the right of 81. The tail wraps
// around the whole inscription, including any extra arrows or motifs.
// https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_155.jpg
export function lizardWall({ bounds }: WallSubject): Wall {
    const area = {
        x: bounds.x - .8 * pitch, y: bounds.y - 1.9 * pitch,
        width: bounds.width + 4.55 * pitch, height: bounds.height + 2.95 * pitch,
    };
    return { area, pitch, grid: 'square', draw({ tile }) {
        const step = pitch / 14;
        const right = bounds.x + bounds.width;
        lizard(-bounds.width / step, bounds.height / step, (shape, color) =>
            tile(shape.map(([x, y]) => [right + x * step, bounds.y + y * step]), color, 0, 'smalti'));
    } };
}

function lizard(left: number, bottom: number, tile: WallTile) {
    const rows = glassRows(tile, 1.58);
    const toes = [teal, olive];

    // Raised leg on the far side.
    rows([shadow], [9.2, -19.9, 9.2, -20.4], [12.2, -20, 11.65, -20.5],
        [12.85, -22.4, 12.1, -23.1], [16, -22.4, 16.4, -22.8]);
    rows([shadow, green, olive, lime, teal], [7, -6, 13, -6], [11, -8.6, 15, -8.5],
        [13.6, -12, 17, -13.6]);
    rows([teal, olive, lime, green], [17, -12.2, 15.7, -15], [13.7, -12, 13.7, -15.6],
        [9.2, -13.8, 10, -16.2]);
    rows([shadow, teal, olive, lime], [8, -14.6, 10.8, -14], [9.4, -19.2, 12, -18.5],
        [12, -21, 13.7, -19.2], [12.4, -23, 14.1, -22.4]);
    rows(toes, [9.5, -16, 11, -15], [14, -19, 15, -17.8], [15.5, -22.6, 16.3, -22]);
    rows(toes, [9.7, -15.3, 11, -14.7], [14.5, -19.1, 15.1, -18]);
    rows([green], [8, -15.2, 9.4, -15], [9.2, -20.3, 9.8, -20.2]);

    // A dark, segmented belly beneath the yellow-green stripe.
    tile([[-12, -3.6], [8, -8], [24, -11], [31, -17], [35, -20.4], [39, -21.5],
        [47.5, -20], [48.6, -18], [47, -15.1], [40, -10.5], [34, -7.6], [31, -3.7],
        [26, -1.7], [17, -.5], [13, -.4], [6, -1.6], [0, -2.6]], shadow);
    rows([green, olive, lime, olive, teal, green, teal, shadow], [-3, -6.1, -3, -3.2], [6.5, -7, 6.2, -2], [13.8, -9.2, 15.3, -.8],
        [23.2, -11, 24, -1.7], [27, -11.8, 29.5, -3.2], [31, -12.7, 32.8, -5.8]);
    rows([teal, olive, gold, lime], [-3, -6, -3, -3.8], [2, -6.9, 2.4, -3.8],
        [10, -8.3, 10.6, -4.9], [18.4, -10, 19.3, -6.1], [25, -11.2, 26.2, -8.6],
        [29, -14, 31, -11], [34, -18.7, 36.4, -15.5]);
    rows([teal, olive, gold, olive], [31, -15.7, 33, -12.4], [36.5, -20.8, 38, -16.5],
        [40, -21.3, 40.5, -17.5], [46.5, -19.9, 45.5, -16.9], [48, -19, 47.4, -17]);
    rows([teal, olive, gold, olive, green], [28.5, -10.4, 31, -8.3], [34, -15.1, 35.2, -10],
        [38, -17.6, 38.5, -13.7], [42, -17.1, 42, -13.6], [47.7, -18.2, 46.5, -15.7]);
    rows([green, teal], [29, -8.6, 31, -6.4], [33, -10, 33.4, -7.3],
        [38, -11.4, 39.4, -9.9], [44, -14.5, 44.6, -13.3], [48, -17.9, 48, -16.9]);
    rows([olive, teal, shadow], [35, -13, 38, -13], [36.5, -10.5, 38.5, -12],
        [39.7, -10.8, 39.5, -12.7], [42, -12.7, 40.3, -13.5]);
    rows([green, teal], [35.2, -12.7, 37.5, -12.6], [37.5, -15.6, 38.4, -13.4],
        [40.5, -16, 40, -13.7], [43.1, -15.4, 41.1, -13]);
    tile([[37.5, -12.9], [39, -13.9], [40.6, -14], [40.7, -12.7], [38.5, -12.2]], '#121416');
    tile([[45.1, -18.7], [46.4, -18.3], [46.3, -17.5], [45.4, -17.5]], shadow);

    // Front leg with three splayed toes.
    rows([shadow], [42.3, -3.2, 42.7, -3.5], [41.5, -.2, 42.2, -.5], [41.9, 1.2, 42.4, 2.1],
        [38.9, 2.6, 39, 3.1]);
    rows([shadow, olive, gold, teal], [27.9, -5.6, 33.6, -7.2], [29.8, -4, 33, -4.9],
        [26.7, -.3, 30.9, .2], [26.4, 2, 30, 1.5]);
    rows([teal, olive, lime], [27, 2, 28, -.4], [30, 2.1, 30, -.9], [35.5, .6, 35.5, -1.3],
        [37.2, .5, 38, -2.4]);
    rows(toes, [36.3, -1.5, 37.5, -.4], [39.7, -3, 39.8, -1.7], [42.3, -3.6, 42.5, -2.8]);
    rows(toes, [37.1, -1.6, 36.7, -.1], [40, -.3, 39.2, 1.3], [42.3, 1.4, 42, 2]);
    rows(toes, [35.9, .3, 37.1, -.8], [38.7, 3.1, 39.4, 2.5]);

    // Hind foot beside the last number.
    rows([shadow], [3.2, 11.7, 3.4, 11.2], [8.4, 14, 8.2, 13.5], [12.9, 11.9, 12.6, 11.5]);
    rows([teal, green, gold, olive, shadow], [4.2, -2.2, 9.4, -4.2], [8.3, .7, 12.1, -2],
        [12.3, 3.2, 14.7, 1.5], [12.9, 4, 15.2, 4.3]);
    rows([teal, olive, lime], [15, 4.5, 13.8, 2], [12.2, 5.2, 12, 2.9],
        [7, 5.7, 6, 3.5], [5, 7.1, 4.3, 4.2]);
    rows([teal, green, olive], [4.2, 7.8, 4.7, 5], [7, 7.5, 7.3, 4.7], [8.8, 8.6, 10.4, 6.5],
        [10, 10.4, 11.5, 8.8]);
    rows(toes, [3.9, 6.1, 5.8, 6.7], [2.6, 9, 4.2, 9.7], [2.9, 11.7, 3.7, 11.8]);
    rows(toes, [6.9, 7, 8.9, 7], [7.4, 10, 9, 10], [7.6, 13.8, 8.6, 13.7]);
    rows(toes, [9.3, 9.2, 10.6, 8.1], [12.3, 12.1, 13, 11.6]);

    // The outside edge sweeps farther than the inside around each
    // bend. Stretch the connecting courses to clear the edited words.
    function bend(a: Point[], b: Point[]) {
        return a.flatMap(([x, y], i): [number, number, number, number][] => i % 2 ? [] : [[x, y, b[i][0], b[i][1]]]);
    }
    rows([teal, lime, olive, teal], [1.3, -7, 2.6, -2.5], [-3, -6.1, -3, -3.4],
        [left + 9, -5.9, left + 9, -3.6], [left + 5, -5.8, left + 5, -3.5]);
    rows([teal, lime, green], ...bend(
        curve(left + 5, -5.8, left - 4.3, -5.5, left - 7.6, -1.1, left - 7.6, 5.5),
        curve(left + 5, -3.5, left - 2.8, -3.3, left - 5.4, .3, left - 5.4, 5.5),
    ), ...bend(
        curve(left - 7.6, bottom - 6, left - 7.6, bottom + 5, left + 6, bottom + 10.4, left + 16, bottom + 11),
        curve(left - 5.4, bottom - 6, left - 5.4, bottom + 4, left + 6, bottom + 8.2, left + 16, bottom + 9),
    ));
    rows([teal, lime], [left + 16, bottom + 11, left + 16, bottom + 9], [7, bottom + 11.5, 7, bottom + 9.6],
        [17, bottom + 10.8, 17, bottom + 9], [25, bottom + 9.2, 25, bottom + 7.4]);
    rows([teal, green], [25, bottom + 9.2, 25, bottom + 7.4], [32, bottom + 7.7, 31.8, bottom + 6.1],
        [38, bottom + 5, 37.4, bottom + 3.9], [46, bottom + .3, 45.8, bottom - .4]);
}
