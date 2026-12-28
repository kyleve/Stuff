import type { WallTile } from './geometry.ts';
import { glassRows } from './inlay.ts';

const umber = '#42281e', copper = '#8e5234', chestnut = '#643b29', straw = '#d8b887';
const cream = '#ffebc3', ochre = '#bb8c5f', buff = '#e1be9a', peat = '#33221b';

// The bird stands just over four wall tiles tall. Work in roughly
// one-centimetre pieces, starting at the leftmost feather.
// https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_134.jpg
export function kiwi(x: number, ground: number, pitch: number, place: WallTile) {
    const unit = pitch / 11.5;
    const tile: WallTile = (shape, color) => place(shape.map(([u, v]) => [x + u * unit, ground + (v - 49) * unit]), color, 0, 'smalti');
    const rows = glassRows(tile, 1.25);
    const foot = '#574632';

    // The nearer foot is planted. The far foot is just lifting.
    rows([peat, foot], [12.5, 36, 14.5, 36], [14.5, 40, 15.8, 40], [14.7, 43, 16, 43], [14, 45, 17, 45]);
    for (const toe of [12.4, 15.7, 18.7]) {
        rows([foot], [15, 44.4, 16, 44.4], [toe, toe === 15.7 ? 48.8 : 47, toe + .55, toe === 15.7 ? 48.7 : 47]);
    }
    rows([foot], [12.5, 46.8, 12.5, 47.2], [15.5, 48.3, 15.5, 48.8], [18.9, 46.6, 18.9, 47.2]);
    rows([peat, foot], [21, 34.5, 22.6, 34.5], [24.2, 41, 25.6, 41], [24.3, 44.1, 27, 43]);
    rows([foot], [24.6, 43, 25.7, 43], [24, 46, 24.7, 46]);
    rows([foot], [25, 44, 25.9, 42.6], [29, 47, 29.6, 46]);
    rows([foot], [25.6, 43.9, 26, 42.7], [30.9, 45.7, 31, 45]);

    rows([foot], [29, 46.8, 29.3, 47], [30.8, 45.5, 31, 45.8]);

    // Long, loose feathers fall from a pale shoulder into a dark skirt.
    tile([[0, 33], [2, 27], [1, 28], [1, 21], [4, 12], [9, 6.6], [17, 1.2], [25, .2], [32, 1.7],
        [37.5, 8], [40, 13.5], [46, 15], [49, 20.6], [46, 24], [37, 29], [33, 31], [29, 29.6],
        [25, 34], [21, 36], [20, 40], [17, 38], [14, 39], [13, 36], [8, 40], [5, 39], [4, 36], [2, 36], [2.4, 31]], umber);
    rows([peat, chestnut, umber, copper], [1, 29, 1.8, 30], [3.5, 13, 7.5, 15], [8.5, 7, 10.5, 12]);
    rows([umber, chestnut, peat], [5, 25, 9, 28], [2.3, 33, 5.7, 35], [3.4, 36.6, 4.9, 36.3]);
    rows([copper, peat, chestnut, umber], [14, 29, 18, 29], [13.4, 34.4, 18.4, 35.6], [14.2, 39, 17, 38]);
    rows([chestnut, copper, ochre, buff, copper], [1, 22, 2, 24], [4, 12, 7, 16], [10, 5.8, 12, 10],
        [17, .8, 19, 6], [26, 0, 24, 6], [32, 1.6, 28, 7], [37.6, 8.4, 33, 12], [39.5, 14, 35, 20]);
    rows([peat, chestnut, copper, ochre], [1, 28, 1, 28], [4, 23, 8, 25], [9, 15, 13, 17], [13, 11, 15, 14]);
    rows([umber, copper, buff, chestnut], [33, 16, 28, 14], [31, 9, 26, 11], [26, 5, 24, 9],
        [20, 3, 20, 8], [14, 5.2, 17, 10], [8, 10, 12.5, 14], [4.8, 16, 9, 18], [.5, 21.5, 1, 21.5]);
    rows([chestnut, straw, buff, peat, ochre], [0, 33, 0, 33], [4, 26, 7, 29], [9, 20, 13, 23],
        [12.6, 11, 16, 15], [17, 7.5, 19, 13], [24, 6.6, 22, 12], [29, 8.6, 26, 14], [34.5, 16, 30.5, 16]);
    rows([umber, chestnut, peat, copper], [3, 35.5, 4, 36], [6, 30, 11, 32], [8, 27, 13, 29], [10, 24, 13.2, 24]);
    rows([peat, copper, chestnut, ochre], [4.4, 39.5, 4.4, 39.5], [7.3, 32, 12.8, 35], [10, 28, 15, 30],
        [10.4, 21, 16, 23], [14, 12, 18.6, 15]);
    rows([chestnut, buff, cream, copper, straw], [7, 40, 7, 40], [12, 31, 16, 33], [12, 23, 18, 25],
        [14, 16, 19, 19], [17, 10.5, 21, 16.5], [23, 9.4, 22, 15], [29, 11.3, 26, 16], [35, 17, 30, 17]);
    rows([peat, chestnut, copper, umber], [13, 34, 17.4, 36], [15, 24, 20, 26], [17, 17.5, 21, 20], [21, 14.8, 22.7, 17]);
    rows([umber, straw, buff, cream], [20, 40.2, 20, 40.2], [15.3, 32, 19.5, 32], [16, 24.5, 21.1, 26],
        [20.7, 16.2, 24, 19], [25.2, 13.3, 26, 18], [31, 14.3, 29, 18.5], [36, 17.6, 34, 20]);
    rows([chestnut, copper, ochre, umber, straw, cream], [16.7, 37, 21, 38], [17, 28, 23, 29], [20, 21.2, 24, 26],
        [26, 17.8, 27.8, 23], [32, 16.5, 32, 21.5], [36.5, 18.6, 35, 22.6]);
    rows([umber, copper, buff, straw, ochre], [21, 37.5, 24, 34.3], [19.5, 30, 25, 30.2], [21, 25, 25.7, 27],
        [26.3, 21, 28, 25.7], [31, 20, 32, 23.7], [36, 20.6, 35, 22]);
    rows([peat, chestnut, copper, buff, copper], [24, 34, 26.4, 33], [23, 27, 28.5, 30], [28.5, 24, 31, 28],
        [35, 22, 35.7, 24.4]);
    rows([copper, chestnut, umber, ochre, copper], [29.5, 26, 28.6, 29.2], [34.9, 24, 33.8, 31.4],
        [38, 22.7, 37.5, 30], [41, 22.8, 41, 27], [45, 22, 46.2, 24.3]);
    rows([chestnut, ochre, straw, chestnut], [27, 29, 34.5, 31], [34, 22.6, 38, 28], [37, 20, 41, 25.6]);

    // Shorter pieces change direction around the eye and bill.
    rows([copper, ochre, straw, buff], [34, 26, 37, 28.8], [37, 20, 41, 24.5], [38, 13.4, 42, 17.8],
        [43.6, 14, 42.6, 18.5], [47, 16, 44, 19], [49.5, 21, 45.7, 22]);
    rows([straw, cream, ochre], [35.5, 22, 38.6, 22], [36.6, 16, 39.2, 19.4], [42, 16.8, 41, 20.7],
        [46, 19, 43.8, 21.2], [47, 21.6, 44, 22.8]);
    rows([chestnut, copper, straw, buff], [35, 30, 34, 27], [40, 26.4, 37, 23.3], [44, 24, 42.8, 21], [47.5, 23.2, 47.5, 21]);
    tile([[40.9, 19.8], [43.7, 20.3], [43.4, 21.9], [42.1, 21.7]], '#1b1512');
    tile([[41.4, 19.8], [42.6, 20.2], [42.5, 20.7], [41.6, 20.6]], '#eee5c7');
    rows([straw, cream, ochre], [47.8, 19.8, 45.5, 23.9], [51, 23.3, 49, 25], [56, 27, 54.9, 28.5],
        [60.1, 30.5, 59.1, 31.6], [61.7, 33.5, 61.1, 34]);
}
