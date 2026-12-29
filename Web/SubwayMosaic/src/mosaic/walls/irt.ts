import { glassTile, random, rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { rosette as glassFlower } from '../irt/foliage.ts';
import { rosette, scroll } from '../bleecker.ts';
import { styles } from '../design.ts';
import type { View } from '../layout.ts';
import { placeLine, typeset } from '../lines.ts';
import { placeMotif } from '../motifs.ts';
import { disc, paintedWall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';

type IrtWall = 'astor' | 'bleecker' | 'stockade' | 'city';

const course = 4.5;
const archDepth = 5 * course;
const { PI, cos, sin } = Math;

// The platforms repeat in bays. Expand the bay around the name so a long
// direction or an off-center illustration stays clear of both piers.
export function irtArea(id: IrtWall, { sign, bounds }: WallSubject): View {
    const cx = sign.x + sign.width / 2;
    const half = Math.max(cx - bounds.x, bounds.x + bounds.width - cx);
    const bottom = bounds.y + bounds.height;
    function frame(radius: number, top: number, base: number) {
        return { x: cx - radius, y: top, width: 2 * radius, height: base - top };
    }
    if (id === 'city') {
        // Pass the inner ellipse outside both upper corners, even when
        // another line pushes the spring of the arch farther down the wall.
        const spring = bottom + 4 * course;
        const rise = spring - sign.y + 9 * course;
        const fraction = Math.sqrt(1 - ((spring - sign.y) / rise) ** 2);
        return frame((half + 7) / fraction + archDepth, spring - rise - archDepth, spring + 3 * course);
    }
    if (id === 'bleecker') return frame(half + 45, sign.y - 8 * course, bottom + 11 * course);
    const wallStreet = id === 'stockade';
    const sill = Math.max(bottom + 1.5 * course, sign.y + sign.height + (wallStreet ? 10 : 7) * course);
    return frame(half + (wallStreet ? 94.5 : 81), sign.y - (wallStreet ? 7 : 3.5) * course, sill + 3.5 * course);
}

export function irtWall(id: IrtWall, context: WallContext) {
    if (id === 'city') return cityHall(context);
    const { area, crop, tile } = context;
    const stockade = id === 'stockade';
    const pier = stockade ? 54 : 45;
    const period = area.width - pier;
    const base = area.y + area.height - 2 * course;
    const start = area.x + pier / 2;
    if (stockade) {
        if (crop.y < area.y) {
            tile(rectangle(crop.x - 1, crop.y - 1, crop.width + 2, area.y - crop.y + 1), '#74685b', .6, paintedWall);
        }
        for (let i = Math.floor((crop.x - start) / 54); start + i * 54 < crop.x + crop.width; i++) {
            for (let j = 0; base + j * 54 < crop.y + crop.height; j++) {
                marble(context, start + i * 54, base + j * 54, 54, 54);
            }
        }
    } else masonry(context, base, 3.6, 15, '#b47f4e');
    const end = crop.x + crop.width;
    const bay: WallContext = {
        ...context,
        tile(shape, color, level, finish) {
            if (shape.every(([x]) => x < crop.x) || shape.every(([x]) => x > end)) return;
            tile(shape, color, level, finish);
        },
    };
    for (let i = Math.floor((crop.x - start) / period); start + i * period < end; i++) {
        const left = start + i * period;
        if (id === 'astor') astor(bay, left, period, base);
        if (id === 'bleecker') bleecker(bay, left, period, base);
        if (id === 'stockade') stockadeBay(bay, left, period, base);
    }
    // A relief straddles two bays, so place it after the adjoining friezes.
    const palette = stockade
        ? { ...styles.irt.palettes[0], leaf: '#68735e', sky: '#8ca1b7', ochre: '#d79655', umber: '#936a50', ivory: '#c6b174' }
        : { ...styles.irt.palettes[0], leaf: '#56704d', ocean: '#2b3f56', ivory: '#e6cd92' };
    for (let i = Math.floor((crop.x - area.x) / period); area.x + i * period < end; i++) {
        const x = start + i * period;
        if (id === 'bleecker') {
            cartouche(context, x, area.y, true);
            continue;
        }
        if (x + pier / 2 < crop.x || x - pier / 2 > end) continue;
        const y = area.y + (stockade ? 2 * course : 0);
        const height = stockade ? 36 : 45;
        // The reliefs use 30 units of their 32-unit drawing surface.
        placeMotif(stockade ? 'stockade' : 'beaver', x, y + height / 2, pier * 32 / 30,
            (shape, color, level) => tile(shape, palette[color], level));
        const top = y + height;
        if (stockade) {
            tile(rectangle(x - 20, top, 40, base - top), '#929b7e', 1);
            marble(context, x - 16, top, 32, base - top);
            cartouche(context, x, top, false);
        } else {
            cuts(base - top, 3.6, (v, h) => bricks(tile, x, top + v, h, 22.5, 15, '#b7894d'));
        }
    }
}

// Stagger the head joints and cut the two end bricks to fit the pier.
function bricks(tile: WallTile, cx: number, y: number, h: number, half: number, w: number, color: string) {
    const shift = Math.round(y / h) % 2 ? w / 2 : 0;
    for (let col = Math.floor((-half - shift) / w); col * w + shift < half; col++) {
        const x = col * w + shift;
        const start = Math.max(-half, x);
        tile(rectangle(cx + start, y, Math.min(half, x + w) - start, h), color, 1);
    }
}

// Anchor each course to the wall. Expanding a wallpaper crop must not
// change a brick's center, which also determines its glaze and weathering.
function masonry({ crop, area, tile }: WallContext, top: number, h: number, w: number, color: string) {
    for (let row = 0; top + row * h < crop.y + crop.height; row++) {
        const origin = area.x - (row % 2) * w / 2;
        for (let i = Math.floor((crop.x - origin) / w); origin + i * w < crop.x + crop.width; i++) {
            tile(rectangle(origin + i * w, top + row * h, w, h), color, 1);
        }
    }
}

function cuts(span: number, pitch: number, draw: (offset: number, size: number) => void) {
    const count = Math.max(1, Math.round(span / pitch));
    const size = span / count;
    for (let i = 0; i < count; i++) draw(i * size, size);
}

function mosaic(tile: WallTile, x: number, y: number, w: number, h: number, color: string) {
    cuts(w, 1.55, (u, dx) => cuts(h, 1.55, (v, dy) => tile(rectangle(x + u, y + v, dx, dy), color)));
}

function glaze(tile: WallTile, dark: string, light: string): PlaceTile {
    return (shape, color, level) => tile(shape, color === 'accent' ? light : dark, level);
}

function frieze(tile: WallTile, x: number, y: number, w: number, h: number, id: Exclude<IrtWall, 'city'>) {
    const green = id === 'astor';
    const base = green ? '#41583d' : id === 'bleecker' ? '#112443' : '#263649';
    const leaf = green ? '#607b54' : id === 'bleecker' ? '#294c76' : '#445567';
    const relief = glaze(tile, leaf, id === 'stockade' ? '#c4a672' : leaf);
    cuts(w, h * 2, (u, size) => {
        const cx = x + u + size / 2, cy = y + h / 2;
        tile(rectangle(x + u, y, size, h), base, 1);
        for (const v of [0.04, 0.89]) tile(rectangle(x + u, y + h * v, size, h * .07), leaf, 2);
        if (green && Math.abs(u + size / 2 - w / 2) > Math.min(52, w / 2 - 23)) return;
        for (const side of [-1, 1]) {
            const sx = cx + side * .27 * size;
            scroll(relief, sx, cy, .32 * h, PI / 2, side);
            const stem = [[.27, .33], [.17, .3], [.1, .2], [.05, .08], [.01, -.15], [-.06, -.29],
                [.03, -.26], [.08, -.14], [.13, -.2], [.1, -.02], [.16, .16], [.27, .23]];
            tile(stem.map(([u, v]) => [cx + side * u * size, cy + v * h]), leaf, 2);
        }
        if (id === 'stockade') rosette(relief, cx, cy, 2.1, 4);
    });
}

// https://commons.wikimedia.org/wiki/File:Astor_Place_IRT_009.JPG
// The beavers sit on Roman brick piers. The slate mosaic turns down
// alongside the piers, enclosing a field of staggered white subway tile.
function astor({ area, sign, tile }: WallContext, left: number, span: number, base: number) {
    const rail = 1.5 * course;
    const blue = '#78869a';
    const x = left + 22.5, width = span - 45;
    const h = sign.y - area.y;
    frieze(tile, x, area.y, width, h, 'astor');
    for (const y of [sign.y, base - rail]) mosaic(tile, x, y, width, rail, blue);
    for (const side of [x, x + width - rail]) {
        mosaic(tile, side, sign.y + rail, rail, base - sign.y - 2 * rail, blue);
    }
    for (const cx of [x + h, x + width - h]) {
        tile(rectangle(cx - h / 2, area.y, h, h), '#354e35', 1);
        tile(rectangle(cx - 6.7, area.y + 1, 13.4, h - 2), '#5c7551', 2);
        for (const d of [-1, 1]) {
            const urn: PlaceTile = (shape, material, level) =>
                tile(shape.map(([u, v]) => [cx + d * u, area.y + v]), material === 'rim' ? '#496040' : '#718562', level);
            scroll(urn, 4, 6.7, 1.8, PI / 2);
            urn([[0, 4], [1.8, 5], [3.7, 6], [2.9, 9], [1, 11], [2.4, 12.4], [0, 12.4]], 'accent', 2);
        }
    }
}

function cartouche({ tile, text }: WallContext, cx: number, top: number, cobalt: boolean) {
    const field = cobalt ? '#193968' : '#4c6e91';
    const trim = cobalt ? '#315680' : '#aeb8a4';
    const cy = top + (cobalt ? 12.5 : 7);
    if (cobalt) {
        tile(rectangle(cx - 16, top, 32, 18), field, 1);
        tile(rectangle(cx - 13, top + 18, 26, 4.5), field, 1);
    } else {
        tile(rectangle(cx - 16, top, 32, 14), trim, 1);
        tile(rectangle(cx - 10, top + 2, 20, 10), '#efe2c1', 2);
        tile(rectangle(cx - 9, top + 3, 18, 8), field, 1);
    }
    for (const side of [-1, 1]) {
        scroll(glaze(tile, trim, field), cx + side * 12.5, cy - 3, 2.6, PI / 2, side);
        if (cobalt) {
            const leaf = [[2, 9], [7, 6], [9, -3], [10, 2], [14, -3], [12, 3], [8, 8]];
            tile(leaf.map(([x, y]) => [cx + side * x, cy + y]), trim, 2);
        } else scroll(glaze(tile, trim, field), cx + side * 12.5, cy + 3, 2.6, -PI / 2, -side);
    }
    const letter = typeset(text.match(/[A-Z0-9]/i)?.[0].toUpperCase() ?? (cobalt ? 'B' : 'W'), 'dual', true);
    placeLine(letter, cx, cy, cobalt ? .78 : .4, (shape, material) => {
        if (material !== 'letter') return;
        const spread = cobalt ? shape : shape.map(([x, y]): Point => [cx + (x - cx) * 1.77, cy + (y - cy) * .88]);
        tile(spread, '#ffedcb', 2);
    });
}

// https://commons.wikimedia.org/wiki/File:IRT_Lexington_Bleecker_Street.jpg
// The pair of lower stripes steps up one course below each initial.
function bleecker({ area, tile, white }: WallContext, left: number, span: number, base: number) {
    const blue = '#70839e';
    frieze(tile, left, area.y, span, 2 * course, 'bleecker');
    mosaic(tile, left, area.y + 4 * course, span, course, blue);
    for (const [x, w, step] of [[left, 16, 1], [left + 16, span - 32, 0], [left + span - 16, 16, 1]]) {
        const y = base - (4 + step) * course;
        mosaic(tile, x, y, w, course, blue);
        cuts(w, 9, (u, dx) => tile(rectangle(x + u, y + course, dx, course), white));
        mosaic(tile, x, y + 2 * course, w, course, blue);
    }
    cuts(span, 45, (u, w) => tile(rectangle(left + u, base - course, w, course), '#b9a380', 1));
}

// https://commons.wikimedia.org/wiki/File:Wall_Street_IRT_004.JPG
// The pink marble continues down from the initials into the base.
// Veins change direction within each slab and stop at the joint.
function marble({ tile, stencil }: WallContext, x: number, y: number, width: number, height: number) {
    tile(rectangle(x, y, width, height), '#d8ac88', 1, 'satin');
    const roll = random(783 + Math.floor(x * 137));
    for (let i = 0; i < 36; i++) {
        const u = roll() * width, v = roll() ** 2 * (height - 9);
        const depth = (height - v) * (.24 + .76 * roll());
        const slope = roll() * 8 - 4;
        const path: Point[] = [];
        for (let j = 0; j <= 9; j++) {
            const drift = j * slope / 9 + Math.sin(j * .7) * 1.27 + roll() * 1.22;
            path.push([x + Math.abs(u + drift), y + v + depth * j / 9]);
        }
        if (path.some(([a]) => a + 3.05 > x + width)) continue;
        for (const w of [3.05, 1.1]) {
            const edge = path.slice(1, -1).map(([a, b], j): Point => [a + w * Math.sin(.35 * (j + 1)), b]);
            stencil([...path, ...edge.reverse()], w > 2 ? '#dedddd' : '#d4d1db');
        }
    }
}

// https://commons.wikimedia.org/wiki/File:Wall_Street_IRT_011.JPG
function pendant(tile: WallTile, x: number, y: number) {
    const relief = glaze(tile, '#484a32', '#867e53');
    tile(rectangle(x - 5.6, y, 11.2, 22.5), '#a6a697', 1);
    tile(rectangle(x - 4.65, y + 2, 9.3, 18.7), '#454738');
    for (const side of [-1, 1]) {
        scroll(relief, x + side * 3.46, y + 4.07, 1.34, PI / 2, side);
        tile([[2.94, 4], [4, 4.62], [2.12, 7.7], [3.7, 9.72], [2.66, 13], [2.12, 9.18], [.9, 8.25]]
            .map(([a, b]) => [x + side * a, y + b]), '#696345', 1.83);
    }
    for (const dx of [-1.46, -.34, .81]) {
        tile(rectangle(x + dx, y + 3, .75, 9.73), '#958761', 2);
    }
    for (const [r, color] of [[2.46, '#6a6549'], [1.84, '#afa380'], [1.37, '#5b543a']] as const) {
        tile(disc(x, y + 2.69, r), color, 2);
    }
    for (const dx of [-1.52, 1.52]) rosette(relief, x + dx, y + 13.52, 2.68, 5);
    rosette(relief, x, y + 17.12, 3.15, 8);
}

// https://commons.wikimedia.org/wiki/File:Wall_Street_IRT_003.JPG
function stockadeBay({ area, sign, tile, overhang, crop }: WallContext, left: number, span: number, base: number) {
    const sage = '#999979';
    const glass = { surface: 'smalti', glass: glassTile(1, .056) } as const;
    function panel(x: number, y: number, w: number, h: number, color: string) {
        if (y > crop.y + crop.height || y + h < crop.y) return;
        cuts(w, 1, (u, dx) => {
            if (x + u + dx >= crop.x && x + u <= crop.x + crop.width) {
                cuts(h, 1, (v, dy) => tile(rectangle(x + u, y + v, dx, dy), color, 0, glass));
            }
        });
    }
    const x = left + 27, width = span - 54;
    frieze(tile, left, area.y, span, 2 * course, 'stockade');
    const y = area.y + 2 * course;
    cuts(width, 20, (u, w) => {
        tile(rectangle(x + u, y, w, 5 * course), '#99a59f', 1);
        tile(rectangle(x + u, y + 1.8, w, 5 * course - 3.6), '#b4c0bd');
    });
    for (const cx of [x + 6, x + width / 2, x + width - 6]) {
        pendant(tile, cx, y);
    }
    const sill = base - 1.5 * course;
    panel(x - 7, sill, width + 14, 1.5 * course, sage);
    panel(x - 7, sign.y, width + 14, 4 * course, sage);
    for (const start of [x, x + width - 40.5]) {
        const first = start === x;
        const inset = start + (first ? 2 : 14);
        panel(inset, sign.y + 4.5, 24.5, 9, '#eddfc6');
        panel(inset + 1, sign.y + 5.5, 22.5, 7, '#435741');
        const cx = start + (first ? 35.5 : 5);
        panel(cx - 4.5, sign.y + 4.5, 9, 9, '#495270');
        glassFlower((shape, material) => tile(shape.map(([u, v]) => [cx + u * 1.125, sign.y + 9 + v * 1.125]),
            material === 'rim' ? '#d49d55' : '#ede0a0', 0, glass));
    }
    overhang(rectangle(x, sign.y - .93, width, .93), '#787668', 1.09, { kind: 'soffit', reach: 7.33 });
}

// https://commons.wikimedia.org/wiki/File:City_Hall_subway_NYC_3109146936_a4c41446bc.jpg
// Roman brick fills each lunette. The narrow ends of the courses slip
// beneath the green glazed arch, with the vault's herringbone beyond.
function cityHall(context: WallContext) {
    const { area, crop, tile, white: brick } = context;
    const spring = area.y + area.height - 3 * course;
    const end = crop.x + crop.width;
    const p = 6;
    const vault = [[0, 0], [2, 2], [1, 3], [-1, 1]];
    for (let j = Math.floor((crop.y - spring) / (2 * p)) - 1; j < 0; j++) {
        const side = j % 2 ? 1 : -1;
        for (let i = Math.floor((crop.x - area.x) / (2 * p)) - 1; area.x + 2 * p * (i - 1) < end; i++) {
            tile(vault.map(([x, y]) => [area.x + (2 * i + side * x) * p, spring + (2 * j + y) * p]), '#c5ae8a', 1);
        }
    }
    const radius = area.width / 2 - archDepth;
    const rise = spring - area.y - archDepth;
    const spacing = area.width + archDepth;
    const green = '#345535';
    for (let i = Math.floor((crop.x - area.x) / spacing); area.x + spacing * i < end; i++) {
        const cx = area.x + spacing * i + area.width / 2;
        cuts(rise, course, (y, h) => {
            const reach = radius * Math.sqrt(1 - (y / rise) ** 2) + 1;
            bricks(tile, cx, spring - y - h, h, reach, 18, brick);
        });

        // Stagger the radial joints by alternating one short and one long
        // tile in each wedge. All the cuts share the same ellipse.
        const count = Math.round(PI * (radius + rise) / 18);
        function point(index: number, depth: number): Point {
            const angle = PI * index / count;
            return [cx + (radius + depth) * cos(angle), spring - (rise + depth) * sin(angle)];
        }
        for (let k = 0; k < count; k++) {
            const split = k % 2 ? 1 : 2;
            for (const [a, b] of [[0, split], [split, 3]]) {
                // Keep the intermediate vertex where the next wedge splits.
                // Both sides then pick up the same small firing distortions.
                const edge = (i: number) => Array.from({ length: b - a + 1 }, (_, n) => point(i, (a + n) * archDepth / 3));
                tile([...edge(k), ...edge(k + 1).reverse()], green, 1);
            }
        }
        const pier = cx + area.width / 2;
        for (let j = 0; spring - 7.5 * j > crop.y; j++) {
            const y = spring - (j + 1) * 7.5;
            tile(rectangle(pier, y, archDepth, 7.5), green, 1);
            tile(rectangle(pier + (j % 2 ? 4 : 7.5), y, j % 2 ? 14.5 : 7.5, 7.5), '#f2e1bf', 1);
        }
    }
    masonry(context, spring, course, 18, brick);
    for (let i = Math.floor((crop.x - area.x) / 54); area.x + i * 54 < end; i++) {
        const x = area.x + i * 54;
        tile(rectangle(x, spring, 54, 9), '#d6c5a9', 1);
        tile(rectangle(x, spring, 54, 1.8), '#816a50', 2);
    }
}
