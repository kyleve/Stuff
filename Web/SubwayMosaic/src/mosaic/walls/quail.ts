import { random } from '../../rendering/geometry.ts';
import { patch } from '../patch.ts';
import type { WallTile } from './geometry.ts';
import { glassRows } from './inlay.ts';

// Different scales of tile distinguish the shadow from the living bird.
// https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_074.jpg
export function quail(left: number, top: number, pitch: number, place: WallTile) {
    const unit = pitch / 77;
    const tile: WallTile = (shape, color, elevation, surface) => place(
        shape.map(([x, y]) => [left + (x - 221) * unit, top - pitch + (y - 430) * unit]),
        color, elevation, surface);
    silhouette(tile);
    plumage((shape, color) => tile(shape, color, 0, 'smalti'));
}

function silhouette(tile: WallTile) {
    const rows = glassRows(tile, 21);
    const grey = '#a6aaad', ash = '#b7b5ad', blue = '#a4acb2';
    rows([grey, blue, grey], [-106, 536, -85, 557], [82, 416, 115, 462],
        [134, 353, 182, 402], [154, 309, 246, 330], [213, 235, 283, 279]);
    rows([grey, blue], [88, 301, 93, 312], [135, 273, 161, 308]);
    rows([grey, blue, grey, ash, grey], [135, 273, 161, 308],
        [202, 201, 239, 323], [262, 153, 307, 316]);
    rows([grey, blue, blue, grey, ash, grey, blue], [262, 153, 307, 316],
        [308, 133, 388, 284], [367, 126, 459, 253],
        [409, 119, 489, 227], [431, 112, 499, 181]);
    rows([grey, blue, grey, ash], [431, 112, 499, 181], [451, 80, 499, 126],
        [463, 70, 503, 115]);
    rows([blue, grey, blue], [463, 70, 503, 115], [479, 66, 508, 113],
        [504, 70, 518, 111], [525, 81, 526, 112]);
    rows([grey, blue], [525, 81, 526, 112], [534, 96, 536, 117]);
    rows([blue], [534, 96, 536, 117], [552, 110, 549, 121], [554, 114, 552, 119]);
    rows([ash, grey], [344, 327, 368, 320], [345, 367, 359, 353], [419, 370, 421, 392]);

}

const ink = '#20191e', coal = '#383036', walnut = '#624948', rust = '#93412e';
const slaty = '#696473', grey = '#857985', clay = '#a38276', ash = '#c3b4a8';

function plumage(tile: WallTile) {
    const rows = glassRows(tile, 6.65);
    const foot = '#554643';
    rows([ink, foot], [294, 324, 310, 331], [300, 364, 310, 360], [319, 408, 328, 406]);
    rows([foot], [322, 403, 328, 409], [306, 422, 311, 425]);
    rows([coal, foot], [321, 407, 325, 400], [352, 419, 355, 411], [359, 426, 363, 423]);
    rows([coal, foot], [350, 327, 371, 325], [378, 356, 387, 348], [407, 378, 414, 370]);
    rows([foot], [396, 366, 406, 369], [388, 395, 392, 397]);
    rows([foot, coal], [408, 378, 413, 369], [439, 385, 441, 378], [456, 395, 462, 392]);

    // Body, throat and stepped tail feathers.
    tile([[247, 308], [251, 270], [270, 247], [319, 211], [354, 199], [379, 188],
        [411, 151], [433, 133], [461, 125], [480, 134], [482, 155], [450, 191],
        [455, 240], [448, 282], [430, 306], [370, 335], [317, 351], [281, 333]], ink);
    rows([walnut, slaty, coal, walnut, slaty, grey, coal, ink], [207, 373, 233, 378],
        [244, 313, 273, 356], [266, 284, 308, 329], [296, 264, 350, 297]);
    rows([coal, grey, walnut, clay, ink, ash], [206, 373, 216, 372], [244, 315, 282, 333],
        [266, 296, 309, 316], [278, 285, 333, 292]);
    rows([coal, walnut, slaty, coal, walnut, grey, ink], [283, 309, 283, 338],
        [330, 302, 350, 344], [376, 292, 403, 321], [394, 241, 448, 268], [404, 203, 449, 198]);
    rows([coal, walnut, grey, clay, slaty, coal], [283, 316, 297, 333], [310, 295, 335, 329],
        [345, 277, 355, 307], [374, 262, 381, 290], [395, 247, 430, 249]);
    rows([grey, walnut, coal, ash, clay, ink], [280, 319, 290, 339], [311, 304, 320, 327],
        [325, 292, 353, 310], [335, 269, 373, 278]);

    // Overlapping rows fan round the shoulder, with short contrasting
    // crescents under the flight feathers.
    rows([ink, walnut, clay, coal, slaty, grey, clay, coal], [254, 299, 306, 309],
        [251, 269, 331, 288], [291, 228, 355, 270], [350, 200, 370, 261], [399, 173, 424, 232]);
    rows([coal, clay, grey, slaty, walnut, clay, grey, walnut],
        [350, 207, 428, 277], [394, 176, 449, 232], [412, 151, 446, 200], [431, 134, 455, 167]);
    const mix = random(53);
    function feather(cx: number, cy: number, size: number, colors: string[]) {
        const start = .06 + mix() * .19;
        const slope = .15 + mix() * .35;
        patch(tile, Math.round(size / 2.9), colors.length, (u, v) => {
            const angle = Math.PI * (start + .69 * u);
            const r = size * (.37 + .63 * v) * (.95 + .09 * Math.sin(3 * angle + cx));
            return [cx + r * Math.cos(angle), cy + r * (.82 * Math.sin(angle) - slope * Math.cos(angle))];
        }, (_, row) => colors[mix() < .24 ? Math.floor(mix() * colors.length) : row]);
    }
    feather(342, 269, 35, [walnut, slaty, grey, ink]);
    feather(383, 246, 39, [walnut, clay, ash, walnut, coal]);
    feather(426, 255, 25, [walnut, clay, slaty]);
    feather(348, 251, 33, [clay, slaty, grey, walnut]);
    feather(391, 224, 29, [grey, slaty, clay, walnut]);
    feather(422, 212, 28, [walnut, slaty, rust, clay]);
    feather(296, 266, 25, [walnut, grey, coal]);
    for (let i = 0; i < 5; i++) {
        feather(326 + 19 * i, 218 - 8 * i + 6 * mix(), 15 + 7 * mix(), [slaty, walnut, grey]);
        feather(374 + 13 * i, 291 - 6 * i, 13, [walnut, coal]);
    }

    // Rust cap, black plume and white stripe above the eye.
    rows([ink, rust, rust, ink], [400, 167, 409, 173], [426, 135, 434, 151],
        [454, 126, 459, 143], [472, 126, 474, 138], [481, 135, 479, 139]);
    rows([walnut, slaty, ash, coal], [393, 188, 421, 198], [419, 151, 444, 178],
        [455, 139, 455, 170], [481, 139, 481, 158]);
    rows([ink, ash], [413, 151, 416, 156], [444, 143, 446, 150], [477, 134, 482, 142]);
    rows([clay, rust, ash, ink], [426, 163, 447, 181], [447, 153, 454, 167], [463, 143, 468, 157]);
    rows([coal, ink], [475, 134, 479, 142], [498, 125, 498, 133], [518, 126, 514, 133],
        [536, 135, 527, 143], [542, 149, 536, 151]);
    tile([[459, 148], [466, 145], [470, 149], [467, 155], [460, 154]], ink);
    tile([[458, 156], [473, 147], [479, 153], [473, 166], [463, 172]], ink);
    tile([[470, 155], [482, 154], [495, 167], [469, 168]], ink);
    tile([[475, 158], [486, 159], [490, 165]], rust);
}
