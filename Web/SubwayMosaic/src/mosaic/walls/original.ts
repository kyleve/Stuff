import { rectangle, type PlaceTile } from '../../rendering/geometry.ts';
import { rosette, scroll } from '../bleecker.ts';
import type { View } from '../layout.ts';
import { placeLine, typeset } from '../lines.ts';
import type { WallContext, WallSubject, WallTile } from './geometry.ts';
import { originalWalls, type OriginalWall } from './original-catalog.ts';

const cream = '#efe3be';
const gold = '#c09855';
const buff = '#cfb584';
const blue = '#344968';
const green = '#385c4d';
const blueGrey = '#798f9e';
const brick = '#9f6644';
const plum = '#60445b';

// The station schedule in Framberger's 1978 survey records the materials
// and color families even where the only photographic views are monochrome.
// https://www.nycsubway.org/wiki/Architectural_Designs_for_New_York%27s_First_Subway_(Framberger)
interface Finish {
    cornice: string;
    band: string;
    plaque: string;
    accent: string;
    base: string;
}

function finish(cornice: string, band: string, plaque: string, accent: string, base = brick): Finish {
    return { cornice, band, plaque, accent, base };
}

const finishes: Record<OriginalWall, Finish> = {
    bridge1904: finish(green, '#697c75', blue, '#87a5a7'),
    worth1904: finish(green, buff, buff, '#425f50', '#74442d'),
    canal1904: finish(buff, '#73955f', green, '#ebe1bf'),
    spring1904: finish('#dfd9c6', blueGrey, '#435d74', '#ced2cc'),
    union1904: finish('#b38f4c', blueGrey, '#253c5a', cream, '#84603b'),
    irt18: finish(plum, buff, green, '#9e8d9f'),
    irt23: finish('#8d8a7c', '#9a8496', '#923828', cream, '#ccaba2'),
    irt28: finish(blue, '#456286', '#1f354f', '#a5b6c2', '#72482d'),
    eagle: finish('#af8948', '#bba775', '#39533f', '#d0a763'),
    grand1904: finish('#b1aa91', '#9e3931', '#211e1b', cream, '#746e67'),
    times1904: finish('#b79c74', '#be8f88', blue, '#c3afa1', '#704e3b'),
    irt50: finish(green, '#5d7c9c', blue, '#acbda9'),
    columbus: finish('#3c5541', '#698066', '#254d62', '#b98953'),
    irt66: finish('#c3a65f', buff, blue, '#e1c273'),
    irt79: finish('#305777', buff, '#d5af61', green),
    irt86: finish('#3e5677', '#ceae7a', '#d4a447', blue),
    irt91: finish('#b99854', '#7b8c69', plum, '#394e40', '#674635'),
    irt96: finish(buff, '#bc9386', '#804131', '#8f483a'),
    irt103: finish('#c49d52', '#6f835f', '#33486c', '#b56a55'),
    cathedral: finish('#587361', '#bea565', '#384e69', '#aa6346', '#ba8a49'),
    columbia: finish('#395556', '#36628a', '#233953', '#a6935c'),
    irt137: finish(buff, '#d2cbc1', '#53735a', '#f1e8cb'),
    irt145: finish('#d7d4bf', '#48628b', blueGrey, '#254362'),
};

const { PI, sin, cos } = Math;

export function originalArea(id: OriginalWall, { sign, bounds }: WallSubject): View {
    const center = sign.x + sign.width / 2;
    const radius = Math.max(center - bounds.x, bounds.x + bounds.width - center);
    const margin = id === 'spring1904' || id === 'irt50' ? 50 : 67;
    const top = sign.y - 27;
    const bottom = Math.max(top + 99, bounds.y + bounds.height + 22);
    return { x: center - radius - margin, y: top, width: (radius + margin) * 2, height: bottom - top };
}

// Cuts are spaced from the start of each bay, so a portrait export and
// the wide editor produce the same joins, even on the stepped corners.
function mosaic(tile: WallTile, x: number, y: number, w: number, h: number, color: string) {
    const nx = Math.max(1, Math.round(w / 1.65));
    const ny = Math.max(1, Math.round(h / 1.65));
    for (let i = 0; i < nx; i++) {
        for (let j = 0; j < ny; j++) {
            tile(rectangle(x + i * w / nx, y + j * h / ny, w / nx, h / ny), color);
        }
    }
}

function glaze(tile: WallTile, low: string, high: string): PlaceTile {
    return (shape, color, level) => tile(shape, color === 'accent' ? high : low, level);
}

function oval(tile: WallTile, x: number, y: number, w: number, h: number, color: string, level = 1) {
    tile(Array.from({ length: 32 }, (_, i) => [x + w * cos(i * PI / 16), y + h * sin(i * PI / 16)]), color, level);
}

function inscription(tile: WallTile, badge: string, x: number, y: number, width: number, height: number, color = cream) {
    const line = typeset(badge, 'dual', true);
    placeLine(line, x, y, Math.min(height / 16, width / line.width), (shape, material) => {
        if (material === 'letter') tile(shape, color, 2.2);
    });
}

// A stepped rectangle has square notches at the four corners.
function panel(tile: WallTile, x: number, y: number, width: number, height: number, step: number, color: string) {
    for (const v of [y, y + height - 3]) mosaic(tile, x + step, v, width - 2 * step, 3, color);
    for (const u of [x, x + width - 3]) {
        mosaic(tile, u, y + step, 3, height - 2 * step, color);
        const inner = u === x ? x + step : u - step;
        for (const v of [y, y + height - step]) {
            mosaic(tile, inner, v, 3, step, color);
            mosaic(tile, Math.min(u, inner), v === y ? v + step : v - 3, step + 3, 3, color);
        }
    }
}

function cornice(tile: WallTile, w: number, f: Finish, meander: boolean) {
    const n = Math.max(1, Math.round(w / 17));
    const dx = w / n;
    for (let i = 0; i < n; i++) {
        const x = i * dx;
        tile(rectangle(x, 0, dx, 13.5), f.cornice, 1);
        for (const y of [0, 12]) tile(rectangle(x, y, dx, 1.5), f.band, 1.7);
        if (meander) {
            const maze = [[0, 10], [2, 10], [2, 3], [12, 3], [12, 8], [7, 8], [7, 6],
                [10, 6], [10, 5], [4, 5], [4, 10], [14, 10], [14, 3], [17, 3],
                [17, 5], [16, 5], [16, 12], [0, 12]];
            tile(maze.map(([u, v]) => [x + u * dx / 17, v]), f.accent, 1.7);
        } else {
            for (const side of [-1, 1]) {
                scroll(glaze(tile, f.band, f.accent), x + dx * (.5 + side * .24), 7, 3, PI / 2, side);
            }
            tile([[x + dx / 2, 2], [x + dx / 2 + 1.9, 5], [x + dx / 2, 10],
                [x + dx / 2 - 1.9, 5]], f.band, 1.7);
        }
    }
}

export function originalWall(id: OriginalWall, context: WallContext, pairedShips = false) {
    const { area, crop, tile, white } = context;
    const badge = context.badge || originalWalls[id].badge;
    const f = finishes[id];
    const w = area.width - 50;
    const start = area.x + 25;
    const end = crop.x + crop.width;
    const height = area.height - 10;
    const base = area.y + height;
    const marble = id === 'irt23' || id === 'grand1904';
    const step = marble ? 40 : 16;
    const dy = marble ? 41 : 4;
    for (let row = 0; base + row * dy < crop.y + crop.height; row++) {
        const origin = area.x - (row % 2) * step / 2;
        for (let i = Math.floor((crop.x - origin) / step); origin + i * step < end; i++) {
            tile(rectangle(origin + i * step, base + row * dy, step, dy), f.base, 1);
        }
    }
    function shift(x: number): WallTile {
        return (shape, color, level) => {
            if (shape.every(([u]) => u + x < crop.x) || shape.every(([u]) => u + x > end)) return;
            tile(shape.map(([u, v]) => [x + u, area.y + v]), color, level);
        };
    }
    // Run the rails continuously first, then place the reliefs which
    // overlap the seams between neighboring bays.
    for (let i = Math.floor((crop.x - start) / w); start + i * w < end; i++) {
        const cut = shift(start + i * w);
        if (id === 'grand1904') {
            const n = Math.max(1, Math.round(w / 12));
            for (let j = 0; j < n; j++) {
                const x = j * w / n, dx = w / n;
                cut([[x, 12], [x + dx / 2, 3], [x + dx, 12]], f.plaque);
                cut([[x, height - 2], [x + 4, height - 10], [x + 10, height - 10], [x + 6, height - 2]], f.band);
            }
            continue;
        }
        cornice(cut, w, f, id === 'eagle' || id === 'cathedral' || id === 'columbia' || id === 'irt23');
        mosaic(cut, 0, 13.5, w, 3, f.band);
        if (['eagle', 'bridge1904', 'columbus', 'irt28', 'irt96', 'irt103', 'cathedral', 'columbia', 'union1904', 'irt18'].includes(id)) {
            panel(cut, 24, 20, w - 48, height - 24, 7, id === 'eagle' ? f.band : f.accent);
            if (id === 'irt96') {
                for (const x of [24.5, w - 28]) {
                    for (const y of [20, height - 7.5]) cut(rectangle(x, y, 3.5, 3.5), f.plaque, 1);
                }
            }
        }
    }
    for (let i = Math.floor((crop.x - area.x) / w); area.x + i * w < end; i++) {
        const cut = shift(start + i * w);
        pier(cut, id, f, badge, height, white, pairedShips ? 0 : i);
    }
}

function pier(tile: WallTile, id: OriginalWall, f: Finish, badge: string, h: number, white: string, index: number) {
    const relief = glaze(tile, f.accent, cream);
    if (id === 'grand1904') {
        tile(rectangle(-5, 0, 10, h), '#a59072', 1);
        tile(rectangle(-12, 10, 24, 14), f.plaque, 1);
        inscription(tile, badge, 0, 17, 20, 9);
        return;
    }
    if (id === 'spring1904' || id === 'canal1904' || id === 'worth1904' || id === 'irt50') {
        const round = id !== 'irt50';
        for (const [r, color] of [[16, f.band], [14, f.plaque]] as const) {
            tile(rectangle(-r, 0, 2 * r, 14), color, 1);
            if (round) oval(tile, 0, 14, r, r * .88, color);
            else tile(rectangle(-r, 13, 2 * r, r), color, 1);
        }
        for (const side of [-1, 1]) {
            if (round) {
                scroll(relief, side * 13, 4, 3.3, 0, side);
            } else {
                const x = side * 16;
                tile(rectangle(x - 4, 0, 8, 28), f.cornice, 1);
                for (const dx of [-2, 0, 2]) tile(rectangle(x + dx - .5, 8, 1, 19), f.band, 1.5);
                tile([[x - 4, 4], [x, 0], [x + 4, 4], [x, 8]], f.plaque, 1.8);
            }
        }
        inscription(tile, badge, 0, 13, 21, 14, f.accent);
        return;
    }
    if (id === 'irt79' || id === 'irt86' || id === 'irt91') {
        pilaster(tile, f, badge, h);
        return;
    }
    const wide = ['columbus', 'eagle', 'cathedral', 'columbia', 'irt96', 'irt28'].includes(id);
    if (wide) {
        for (const x of [-21, 14]) mosaic(tile, x, 12, 7, h - 12, f.band);
        for (const y of [14, h - 7]) mosaic(tile, -14, y, 28, 7, f.band);
        if (id === 'irt96') {
            for (const x of [-8, 5]) mosaic(tile, x, 20, 3, h - 27, f.band);
        }
    } else {
        mosaic(tile, -12, 12, 24, h - 12, f.band);
        for (const x of [-9, 7]) mosaic(tile, x, 23, 2, h - 27, f.cornice);
        tile(rectangle(-7, 25, 14, h - 31), white, 1);
    }
    switch (id) {
        case 'union1904': case 'eagle':
            eagle(tile, f, badge);
            break;
        case 'columbus':
            if (index % 2 === 0) ship(tile, f);
            else shield(tile, f, badge);
            break;
        case 'columbia':
            if (index % 2 === 0) seal(tile, f);
            else shield(tile, f, badge);
            break;
        case 'cathedral': case 'irt103': case 'irt96':
            shield(tile, f, badge);
            break;
        case 'irt28': {
            tile(rectangle(-21, 0, 42, 26), f.plaque, 1);
            for (const x of [-12, 12]) {
                tile(rectangle(x - 8, 0, 16, 24), f.band, 1.4);
                tile([[x, 1], [x + 8, 11], [x, 22], [x - 8, 11]], cream, 1.8);
                inscription(tile, badge, x, 11, 11, 7, f.plaque);
            }
            for (let x = -20; x <= 20; x += 2.5) oval(tile, x, 25, 1.1, 1.1, f.accent, 1.8);
            break;
        }
        default: {
            const field = id === 'irt145' ? f.accent : cream;
            tile(rectangle(-18, 0, 36, 26), f.cornice, 1);
            tile(rectangle(-15, 2, 30, 22), f.band, 1);
            tile(rectangle(-13, 4, 26, 18), f.plaque, 1.3);
            if (id === 'irt23') {
                for (const x of [-5, -2, 1, 4]) tile(rectangle(x, 30, 1.5, h - 38), f.cornice, 1.2);
                tile(rectangle(-16, 19, 32, 3), f.plaque, 1.7);
                tile(rectangle(-10, 23, 20, 3), f.plaque, 1.3);
            }
            if (id === 'times1904' || id === 'irt23') {
                for (const x of [-15, 15]) rosette(relief, x, 12, 3.4, 6);
            }
            inscription(tile, badge, 0, 13, 21, 12, field);
        }
    }
}

// Flutes break around a small numbered tablet. The two horns meet just
// under the cornice, with a second pair flanking the central number.
function pilaster(tile: WallTile, f: Finish, badge: string, h: number) {
    mosaic(tile, -12, 13, 24, h - 13, f.band);
    for (let x = -8; x <= 8; x += 4) mosaic(tile, x - 1, 13, 2, h - 13, f.accent);
    const cy = 17 + (h - 17) * .37;
    for (const [y, height] of [[0, 17], [cy - 10, 20], [h - 8, 8]]) {
        tile(rectangle(-16, y, 32, height), f.band, 1);
        tile(rectangle(-15, y + 1, 30, height - 2), f.cornice, 1);
    }
    mosaic(tile, -14, cy - 14, 28, 4, f.band);
    mosaic(tile, -14, cy + 10, 28, 4, f.band);
    tile(rectangle(-21, cy - 8, 42, 16), f.plaque, 1);
    tile(rectangle(-11, cy - 7, 22, 14), f.accent, 1.2);
    inscription(tile, badge, 0, cy, 18, 10);
    for (const side of [-1, 1]) {
        const horn: WallTile = (shape, color, z) => tile(shape.map(([x, y]) => [side * x, y]), color, z);
        horn([[0, 13], [4, 12], [7, 7], [14, 8], [11, 12], [6, 14], [2, 14]], f.band, 1.7);
        for (let k = 0; k < 3; k++) {
            horn([[5 + 2 * k, 11 - k], [7 + 2 * k, 13 - k], [8 + 2 * k, 12 - k],
                [6 + 2 * k, 10 - k]], f.plaque, 2);
        }
        for (const [x, y] of [[7, 6], [10, 5], [13, 6], [10, 7]]) oval(horn, x, y, 1.6, 1.65, f.plaque, 2);
        rosette(glaze(horn, f.accent, cream), 16, cy, 3.7, 5);
    }
}

function shield(tile: WallTile, f: Finish, badge: string) {
    tile(rectangle(-20, 0, 40, 31), f.cornice, 1);
    tile(rectangle(-18, 1, 36, 28), f.band, 1);
    tile(rectangle(-16, 3, 32, 24), f.cornice, 1.4);
    const shield = [[0, 3], [8, 6], [14, 6], [13, 15], [10, 21], [0, 26], [-10, 21], [-13, 15], [-14, 6], [-8, 6]];
    for (const [scale, color] of [[1, gold], [.87, f.plaque]] as const) {
        tile(shield.map(([x, y]) => [scale * x, 13 + scale * (y - 13)]), color, 1.5);
    }
    for (const side of [-1, 1]) {
        const relief = glaze(tile, buff, cream);
        scroll(relief, side * 13, 6, 2.7, 0, side);
        for (let i = 0; i < 4; i++) {
            const x = 14 - i * 2, y = 15 + i * 2.7;
            tile([[x, y], [x + 2, y - 1], [x + 1.4, y + 2], [x - 3, y + 4]].map(([u, v]) => [u * side, v]), gold, 2);
        }
    }
    inscription(tile, badge, 0, 13, 19, 10);
}

// Eagle with the numbered shield held by its talons. Three ranks of
// feathers rise above the breast. A small fan of tail feathers falls below.
function eagle(tile: WallTile, f: Finish, badge: string) {
    const feather = f.cornice;
    tile(rectangle(-21, 0, 42, 39), f.cornice, 1);
    tile(rectangle(-19, 1, 38, 36), f.plaque, 1);
    tile(rectangle(-14, 34, 28, 9), f.plaque, 1);
    for (let i = -3; i <= 3; i++) {
        const x = i * 2.6;
        const y = 42 - .27 * i * i;
        tile([[i * 1.3, 27], [x + 1.4, y - 1], [x, y], [x - 1.4, y - 1]], i % 2 ? buff : feather, 1.7);
    }
    for (const side of [-1, 1]) {
        const wing: WallTile = (shape, color, z) => tile(shape.map(([x, y]) => [x * side, y]), color, z);
        wing([[1, 16], [8, 11], [11, 4], [14, 2], [18, 9], [18, 18], [17, 26],
            [13, 33], [12, 21], [6, 17]], '#835b34', 1.3);
        for (let i = 0; i < 4; i++) {
            const x = 18 - i * 1.75, y = 21 + i * 4;
            wing([[x - 4, 6 + i * 2], [x - 1, 7 + i * 2], [x, y - 4], [x - 1, y], [x - 3, y - 7]],
                i % 2 ? feather : buff, 1.65);
        }
        for (let i = 0; i < 4; i++) {
            const x = 13 - i * 2.2, y = 4 + i * 2.8;
            wing([[x, y - 2], [x + 3, y + 1], [x + 3, y + 6], [x, y + 4], [x - 2, y + 1]], buff, 1.8);
            wing([[x + 1, y], [x + 2.2, y + 4], [x, y + 1.5]], cream, 2);
        }
    }
    tile([[-5, 14], [-3, 9], [-3, 5], [0, 3], [3, 4], [4, 6], [7, 7], [6, 10],
        [5, 8], [2, 9], [3, 11], [6, 14]], buff, 2);
    oval(tile, 1.6, 5.8, 1.05, .84, '#513b2d', 2.1);
    const crest = [[0, 10], [4, 13], [12, 14], [12, 27], [9, 31], [0, 36], [-9, 31], [-12, 27], [-12, 14], [-4, 13]];
    for (const [s, fill] of [[1, gold], [.91, cream], [.82, '#25476e']] as const) {
        tile(crest.map(([x, y]) => [x * s, 22 + s * (y - 22)]), fill, 1.6);
    }
    inscription(tile, badge, 0, 22, 16, 11);
    for (const side of [-1, 1]) {
        for (let j = 0; j < 3; j++) oval(tile, side * (10.5 + .6 * j), 20 + j * 2, 1.5, .9, buff, 2);
    }
}

// The Santa María floats inside a rope moulding above a garland.
// https://www.nycsubway.org/perl/show?7871
function ship(tile: WallTile, f: Finish) {
    tile(rectangle(-21, 0, 42, 45), f.cornice, 1);
    tile(rectangle(-19, 1, 38, 36), '#233e38', 1);
    tile(rectangle(-14, 3, 28, 32), f.plaque, 1.2);
    for (const x of [-16.5, 16.5]) {
        for (let y = 0; y < 33; y += 2.25) {
            tile([[x - .7, y + 1], [x + .7, y], [x + .7, y + 2], [x - .7, y + 3]], buff, 1.5);
        }
        for (const y of [3, 14, 25, 35]) rosette(glaze(tile, f.band, buff), x, y, 2.4, 6);
    }
    for (let i = -4; i <= 4; i++) {
        const x = i * 2.7, y = 30 - i % 2;
        tile([[x - 2, y + 2], [x, y], [x + 2, y + 1.8], [x + 1, y + 1.5],
            [x, y + 1], [x - 1, y + 2]], '#72a1a5', 1.6);
    }
    tile([[-11, 21], [-6, 24], [5, 23], [12, 20], [8, 27], [3, 29], [-5, 28], [-9, 25]], '#98623e', 1.7);
    tile([[-9, 23], [7, 23], [11, 21], [7, 25], [-7, 25]], buff, 2);
    for (const [x, y, w] of [[-9, 11, 5], [5, 10, 6], [-3, 6, 9]]) {
        tile(rectangle(x - .5, y, 1, 17), '#c7a477', 1.7);
        tile([[x, y], [x + 3, y - .4], [x + 6, y + 1.7], [x + 3, y + 1], [x, y + 2]], '#b85a41', 1.9);
        tile([[x - 2, y + 3], [x + w - 1, y + 5], [x + w, y + 9],
            [x + w - 2, 20], [x - 1.5, 22], [x, y + 8]], cream, 1.9);
        tile([[x + w - 1, y + 5], [x + w, y + 9], [x + w - 2, 20], [x + w - 4, 21], [x + w - 2, y + 10]], '#b8b493', 2);
    }
    for (let k = -4; k <= 4; k++) {
        rosette(glaze(tile, f.band, gold), k * 4.2, 44 - k * k * .4, 2.6, 5);
    }
}

// Alternate Columbia's laurel-framed seal with the 116 shield.
// https://www.nycsubway.org/perl/show?7886
function seal(tile: WallTile, f: Finish) {
    tile(rectangle(-21, 0, 42, 39), f.cornice, 1);
    tile(rectangle(-18, 0, 36, 34), '#203146', 1);
    oval(tile, 0, 16, 13, 15, '#375b7b', 1.4);
    for (const side of [-1, 1]) {
        for (let n = 0; n < 11; n++) {
            const a = n * .24;
            const x = side * 14 * sin(a), y = 17 + 14 * cos(a);
            const leaf = [[0, 0], [1.5, 2.8], [4.7, 3.5], [3.4, .4]];
            tile(leaf.map(([u, v]) => [x + side * (u * cos(a) + v * sin(a)), y - u * sin(a) + v * cos(a)]),
                n % 2 ? buff : cream, 1.8);
        }
        const ornament = glaze(tile, f.accent, cream);
        scroll(ornament, 7 * side, 3, 2.8, PI / 2, side);
        scroll(ornament, 11 * side, 37, 2.7, PI / 2, side);
    }
    // A seated figure under a halo, flanked by a book and a child.
    oval(tile, 0, 9, 4.4, 4.7, f.accent, 1.55);
    oval(tile, 0, 9, 2.5, 2.7, cream, 1.9);
    tile([[-8, 13], [-3, 12], [-1, 10], [3, 12], [6, 16], [3, 15], [6, 25],
        [-6, 25], [-3, 14], [-7, 15]], cream, 1.9);
    tile([[-2, 14], [2, 16], [-1, 17], [-3, 24], [-2, 17]], buff, 2);
    tile([[-10, 10], [-8, 11], [-6, 10], [-6, 14], [-8, 15], [-10, 14]], buff, 2);
    oval(tile, 8, 17, 1.4, 1.6, buff, 2);
    tile([[7, 19], [9, 19], [10, 24], [6, 24]], buff, 1.9);
}
