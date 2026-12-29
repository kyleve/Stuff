import { patch } from '../patch.ts';
import type { WallTile } from './geometry.ts';
import { glassRows } from './inlay.ts';

const black = '#161411', brown = '#281c19', soot = '#22211d', slate = '#4d4b42';
const pearl = '#d1c7a5', ash = '#aca593', umber = '#745536';
const gold = '#e5b03a', rust = '#b16e22', amber = '#cf902e', sun = '#f6ce67';

// The two animals move apart as the marker grows. Keep the size of
// the glass, the curve of each tail and the pattern on the back fixed.
// https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_040.jpg
export function salamanders(left: number, right: number, top: number, pitch: number, place: WallTile) {
    const glass = (x: number, y: number, size: number): WallTile => (shape, color) =>
        place(shape.map(([u, v]) => [x + u * size, y + v * size]), color, 0, 'smalti');
    striped(glass(left - 5.9 * pitch, top - 4.3 * pitch, pitch / 59));
    spotted(glass(right + .68 * pitch, top - .08 * pitch, pitch / 65));
}

function feet(rows: ReturnType<typeof glassRows>) {
    return (x: number, y: number, u: number, v: number, width = 13) => {
        const scale = width / (2 * Math.hypot(u - x, v - y));
        const a = (y - v) * scale, b = (u - x) * scale;
        rows([black, soot], [x + a, y + b, x - a, y - b],
            [u + .71 * a, v + .71 * b, u - .71 * a, v - .71 * b], [u + .4 * b, v - .4 * a, u + .4 * b, v - .4 * a]);
    };
}

function striped(tile: WallTile) {
    const rows = glassRows(tile, 7.4);
    const toe = feet(rows);
    rows([black, brown, slate, soot], [189, 336, 239, 325], [197, 307, 237, 301],
        [201, 280, 227, 280], [193, 259, 212, 249]);
    toe(209, 278, 201, 249);
    toe(210, 279, 226, 251);
    toe(218, 288, 241, 284);
    rows([black, soot, slate, black], [153, 339, 201, 357], [131, 411, 157, 422],
        [124, 451, 147, 465]);
    for (const [x, y] of [[122, 483], [157, 510], [184, 492], [179, 467], [173, 444]]) {
        toe(141, 453, x, y);
    }
    rows([black, slate, soot, black], [363, 459, 326, 436], [373, 446, 369, 418], [406, 461, 406, 433]);
    toe(399, 450, 430, 445);
    toe(401, 451, 434, 475);
    rows([black, soot, slate, brown], [329, 520, 342, 493], [276, 499, 284, 476],
        [233, 487, 231, 467], [190, 480, 190, 472]);
    toe(213, 478, 222, 496);

    rows([soot, ash, black], [-44, 155, -42, 155], [-20, 128, -11, 143],
        [12, 108, 22, 129], [52, 101, 52, 122]);
    rows([soot, slate, ash, black, brown], [52, 101, 52, 122], [86, 107, 72, 130],
        [129, 150, 96, 168], [152, 206, 107, 201], [147, 265, 104, 265],
        [157, 296, 117, 317]);
    rows([soot, brown, slate, ash, soot, brown, black], [131, 152, 98, 166], [153, 196, 106, 200],
        [148, 237, 105, 244], [152, 274, 106, 268], [158, 301, 116, 324]);
    for (const y of [174, 217, 253]) rows([ash, pearl, ash], [109, y, 109, y + 18],
        [126, y + 4, 126, y + 24], [149, y + 1, 149, y + 19]);

    const body = [black, slate, ash, brown, black, brown, slate, soot, black, brown, slate, black];
    rows(body, [158, 292, 114, 330], [208, 311, 159, 374], [263, 329, 207, 408],
        [311, 360, 238, 433], [332, 407, 269, 474], [353, 449, 306, 508],
        [380, 464, 335, 526], [424, 486, 366, 559], [450, 512, 411, 572], [451, 554, 436, 568]);
    rows([slate, ash, pearl, ash], [149, 286, 174, 297], [132, 314, 149, 327], [151, 345, 179, 335]);
    rows([slate, ash, pearl, ash], [192, 358, 234, 376], [210, 334, 242, 349], [217, 316, 242, 325]);
    rows([slate, ash, pearl, ash], [245, 381, 263, 394], [261, 350, 287, 369], [273, 334, 292, 347]);
    rows([slate, ash, pearl, ash], [280, 432, 274, 409], [317, 416, 305, 389], [339, 429, 327, 398]);
    rows([slate, pearl, ash], [306, 475, 288, 457], [332, 458, 321, 440], [351, 454, 338, 436]);
    rows([slate, ash, pearl], [338, 502, 352, 481], [314, 483, 336, 471]);
    const mask = [slate, ash, pearl, pearl, ash];
    rows(mask, [350, 485, 381, 501], [388, 468, 387, 492], [422, 480, 406, 504],
        [452, 512, 422, 523], [456, 547, 430, 537], [439, 564, 422, 540]);
    rows(mask, [352, 481, 382, 497], [340, 503, 369, 503], [362, 540, 382, 520],
        [395, 550, 398, 526], [436, 560, 425, 532]);
    rows([black, brown, soot, black], [377, 504, 385, 487], [388, 527, 407, 496], [419, 527, 420, 516]);
}

function spotted(tile: WallTile) {
    const rows = glassRows(tile, 8.1);
    const toe = feet(rows);
    rows([black, soot, slate, black, brown], [263, 268, 278, 332], [322, 279, 313, 340],
        [363, 305, 340, 354], [395, 342, 356, 368], [418, 382, 399, 389]);
    toe(368, 328, 403, 388, 20);
    toe(347, 321, 364, 389, 19);
    rows([soot, slate, black], [379, 457, 398, 449], [367, 417, 390, 422],
        [387, 397, 396, 420], [410, 409, 397, 430], [449, 439, 422, 455]);
    rows([black, slate, slate, soot, black], [147, 321, 195, 374], [113, 366, 152, 402],
        [93, 437, 145, 431], [99, 468, 130, 455]);
    toe(111, 419, 98, 469, 22);
    toe(121, 436, 124, 492, 23);
    toe(126, 443, 164, 488, 22);
    toe(141, 435, 174, 458, 20);

    // The hooked tail turns from two rows into a broad field of dark glass.
    rows([black, slate, soot], [35, 136, 31, 138], [35, 99, 13, 110], [54, 71, 22, 57],
        [85, 59, 70, 24], [122, 65, 133, 28]);
    rows([black, soot, ash, slate, brown, black], [122, 65, 133, 28], [154, 91, 192, 66],
        [165, 123, 207, 109], [148, 164, 202, 159], [127, 207, 191, 206], [137, 263, 213, 229]);
    const body = [black, brown, black, soot, slate, slate, soot, black, brown, black, brown, black, soot, black, brown, black, soot];
    rows(body, [136, 263, 202, 215], [147, 320, 270, 271], [182, 385, 306, 308],
        [215, 455, 338, 368], [280, 521, 356, 424], [359, 563, 409, 449],
        [437, 569, 472, 446], [509, 555, 535, 434], [586, 539, 591, 436],
        [615, 525, 628, 470], [632, 510, 634, 478]);
    rows([black, soot, black, brown, soot, black, black, brown, black, soot, black],
        [447, 465, 469, 544], [489, 441, 511, 554], [544, 423, 547, 544], [591, 435, 591, 537],
        [623, 465, 620, 521], [636, 488, 633, 510]);
    rows([brown, soot, slate, soot], [439, 542, 419, 512], [397, 552, 382, 528],
        [375, 574, 346, 567], [375, 595, 344, 601], [383, 602, 352, 622], [391, 605, 382, 630]);
    toe(370, 611, 403, 593, 16);
    toe(371, 618, 426, 613, 17);
    toe(376, 618, 410, 625, 15);
    rows([slate, ash, slate], [150, 258, 168, 247], [204, 306, 217, 293],
        [240, 411, 255, 398], [287, 461, 305, 447], [365, 497, 375, 480],
        [453, 506, 458, 490], [507, 530, 520, 518]);
    rows([brown, slate], [270, 282, 281, 277], [312, 332, 323, 324], [340, 415, 351, 407],
        [378, 462, 381, 446], [463, 461, 465, 455]);

    // Spots and broken gold stripes have their own cuts.
    const stripe = [rust, gold, sun, amber];
    function spot(cx: number, cy: number, radius: number) {
        patch(tile, 4, 4, (u, v) => {
            const x = 2 * u - 1, y = 2 * v - 1;
            return [cx + (x * (1 - .24 * y * y) + .3 * y) * radius,
                cy + y * radius * (.94 - .2 * x * x) - .18 * x * radius];
        }, (i, j) => [amber, gold, sun, umber][(3 * i + j * i + j) % 4]);
    }
    for (const [x, y, r] of [[165, 245, 16], [247, 333, 16], [402, 438, 14],
        [575, 444, 17], [564, 502, 12], [163, 334, 13]]) spot(x, y, r);
    rows([rust, amber, rust], [135, 192, 142, 173], [161, 184, 159, 171], [182, 195, 180, 175]);
    rows(stripe, [235, 446, 249, 457], [271, 407, 289, 421], [247, 377, 271, 369]);
    rows(stripe, [336, 489, 348, 464], [387, 509, 396, 486]);
    rows([rust, amber], [472, 449, 466, 443], [496, 441, 499, 429], [541, 434, 541, 425]);
    rows(stripe, [421, 506, 430, 486], [456, 502, 467, 481], [479, 525, 492, 505], [517, 532, 526, 514]);
    rows([amber, sun, rust], [275, 514, 286, 499], [324, 544, 328, 527], [352, 556, 359, 540]);
    rows([amber, rust], [318, 408, 328, 400], [332, 436, 342, 426]);
}
