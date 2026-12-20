import { random, rectangle, type PlaceTile, type Point } from '../../rendering/geometry.ts';
import { rosette, scroll } from '../bleecker.ts';
import type { View } from '../layout.ts';
import { placeLine, typeset } from '../lines.ts';
import type { WallContext, WallSubject, WallTile } from './geometry.ts';
import { platformWalls, type PlatformWall } from './platform-catalog.ts';

// Leave a course of white tile between the lettering and each Dual Contracts
// frieze. The Eighth Avenue tablets have no color band at this height.
const margins = {
    bridge181: [14, 17, 31], ferry: [91, 47, 18], college137: [12, 40, 13],
    sheridan: [12, 31.5, 14], hunter: [12, 36, 14], eastern: [12, 31.5, 14],
    bushwick: [18, 40.5, 14], dekalb: [18, 36, 14], vernon: [12, 27, 14],
    chelsea: [23.2, 23.2, 19], eighth50: [46.4, 17.4, 19],
};

export function platformArea(id: PlatformWall, { bounds, sign }: WallSubject): View {
    const [side, top, bottom] = margins[id];
    const y = sign.y - top;
    return { x: bounds.x - side, y, width: bounds.width + 2 * side, height: bounds.y + bounds.height + bottom - y };
}

// Repeating in sign coordinates keeps each panel and its glaze anchored
// when a wallpaper or a larger margin reveals more wall at either end.
function repeat({ crop, tile }: WallContext, anchor: number, span: number, top: number,
    draw: (place: WallTile, index: number) => void, scale = 1) {
    const end = crop.x + crop.width;
    for (let i = Math.floor((crop.x - anchor) / span); anchor + i * span < end; i++) {
        const left = anchor + i * span;
        draw((shape, color, level) => {
            const pieces: Point[] = shape.map(([x, y]) => [left + x * scale, top + y * scale]);
            if (pieces.every(p => p[0] < crop.x) || pieces.every(p => p[0] > end)) return;
            tile(pieces, color, level);
        }, i);
    }
}

function ellipse(tile: WallTile, cx: number, cy: number, w: number, h: number, color: string, level = 1) {
    tile(Array.from({ length: 24 }, (_, i) => [
        cx + w * Math.cos(i * Math.PI / 12), cy + h * Math.sin(i * Math.PI / 12),
    ]), color, level);
}

function inscription(tile: WallTile, text: string, cx: number, cy: number, w: number, h: number, color: string) {
    const line = typeset(text, 'dual', true);
    placeLine(line, cx, cy, Math.min(w / line.width, h / 16), (shape, material) => {
        if (material === 'letter') tile(shape, color, 2);
    });
}

function diamond(tile: WallTile, x: number, y: number, w: number, h: number, color: string) {
    tile([[x - w, y], [x, y - h], [x + w, y], [x, y + h]], color);
}

export function platformWall(id: PlatformWall, context: WallContext) {
    const { sign, area, bounds, badge } = context;
    const center = sign.x + sign.width / 2;
    const bottom = bounds.y + bounds.height;
    switch (id) {
        case 'ferry': return ferry(context);
        case 'bridge181': return washingtonHeights(context, bottom);
        case 'college137': return college(context, center);
        case 'chelsea': case 'eighth50': return eighthAvenue(id, context, bottom);
        case 'sheridan': repeat(context, center - 54, 108, area.y, christopher, 1.125); break;
        case 'hunter': repeat(context, center - 54, 108, area.y, hunter, 1.5); break;
        case 'eastern': repeat(context, center - 45, 90, area.y, eastern, 1.5); break;
        case 'vernon': repeat(context, center - 9, 36, area.y, vernon, 1.5); break;
        case 'dekalb': repeat(context, center - 45, 90, area.y, (t, i) => canarsie(t, i, false), 1.5); break;
        case 'bushwick':
            repeat(context, center - 63, 126, area.y, (t, i) =>
                canarsie(t, i, true, badge || platformWalls.bushwick.badge), 1.5);
            break;
    }
    const base = sign.y + 9 * Math.ceil(Math.max(sign.height + 45, bottom - sign.y + 18) / 9);
    const curb = id === 'sheridan' ? '#bd8160' : id === 'vernon' ? '#59524a' : '#635146';
    wainscot(context, base, curb);
}

function wainscot(context: WallContext, base: number, color: string) {
    const floor = context.crop.y + context.crop.height;
    if (base >= floor) return;
    repeat(context, context.sign.x, 36, base, tile => {
        tile(rectangle(0, 0, 36, 9), color, 1);
        for (let y = 9; base + y < floor; y += 36) {
            tile(rectangle(0, y, 36, 36), '#726859', .5);
        }
    });
}

// An ochre and gray saltire interrupts the salmon field at Christopher St.
function christopher(tile: WallTile) {
    const clay = '#c98670', blue = '#303241', green = '#556556';
    for (let x = 0; x < 96; x++) {
        const dx = Math.min(x, 95 - x);
        for (let y = 0; y < 20; y++) {
            let color = clay;
            if (y >= 2 && y <= 5 && x % 8 !== 0) color = y === 2 || y === 5 ? blue : green;
            if (y === 7 || y === 17 || y === 19) color = blue;
            if (y === 18 && x % 2) color = '#86746b';
            if (dx <= 6 && y >= 7 && y <= 17) {
                const v = Math.abs(y - 12);
                if (dx <= v) color = '#d2b45c';
                if (Math.abs(dx - v) <= 1) color = '#65677b';
                if (dx === v) color = blue;
            }
            tile(rectangle(x, y, 1, 1), color);
        }
    }
}

function hunter(tile: WallTile) {
    for (let x = 0; x < 72; x++) {
        const dx = Math.min(x, 71 - x);
        for (let y = 0; y < 18; y++) {
            const edge = Math.min(y, 17 - y);
            let color = edge < 2 || dx < 8 ? '#936a41' : edge === 2 || dx === 8 ? '#394951' : '#e4cf84';
            if (!dx && edge >= 1) color = '#383d7b';
            if (dx === 1 && edge >= 1) color = '#674c72';
            tile(rectangle(x, y, 1, 1), color);
        }
    }
    for (const x of [5, 67]) {
        for (const y of [5, 13]) diamond(tile, x, y, 2.5, 3.5, '#813a28');
    }
}

function eastern(tile: WallTile) {
    const brown = '#3c3029', ivory = '#d7bf98';
    for (let x = 0; x < 60; x += 3) {
        for (const y of [0, 13]) tile(rectangle(x, y, 3, 2), brown);
    }
    for (let x = 0; x < 60; x++) {
        const dx = Math.min(x, 59 - x);
        for (let y = 2; y < 13; y++) {
            let color = '#3c5542';
            if (y <= 3) color = (x + 1) % 10 < 7 && dx > 1 ? ivory : '#2e2833';
            if (y === 4 || dx === 1) color = '#302b33';
            if (dx === 0 || dx === 2 || y === 5 || y === 12) color = ivory;
            tile(rectangle(x, y, 1, 1), color);
        }
    }
}

function vernon(tile: WallTile, panel: number) {
    const colors = ['#463944', '#485179', '#86563f', '#bc974c', '#805d53', '#e1be5c', '#693e31', '#35476e'];
    for (const y of [0, 9]) {
        for (let i = 0; i < 8; i++) tile(rectangle(3 * i, y, 3, 3), colors[(i + panel + y) & 7]);
    }
    for (let x = 0; x < 24; x++) {
        for (let y = 3; y < 9; y++) {
            if (y === 3 || y === 8 || x % 12 === 0) tile(rectangle(x, y, 1, 1), '#bfab8c');
        }
    }
    tile(rectangle(1, 4, 11, 4), '#47333b');
    diamond(tile, 6.5, 6, 5.4, 2, '#deaf4c');
    tile(rectangle(13, 4, 11, 4), '#9d723f');
    tile([[16, 4], [21, 8], [16, 8]], '#d8ad74');
    tile([[16, 4], [21, 4], [21, 8]], '#79513b');
}

// Both Canarsie Line friezes frame larger, irregularly cut pieces with a
// fine border of glass. Each bay gets a repeatable mix of cuts and colors.
function canarsie(tile: WallTile, index: number, bushwick: boolean, initial?: string) {
    const roll = random(1877 + index);
    const border = bushwick ? ['#785035', '#9f6942', '#af8c63'] : ['#273052', '#283658', '#345353'];
    const colors = bushwick
        ? ['#583323', '#856344', '#331e1a', '#bc913b', '#957558', '#e0cc9d', '#c2a77e', '#b9964e', '#506344']
        : ['#ad9570', '#d9ceb8', '#efe6d9', '#927453', '#bba079', '#fae9d7', '#ecc143', '#b9a981'];
    const width = bushwick ? 84 : 60;
    const height = bushwick ? 21 : 18;
    const step = height - 10;
    const start = bushwick ? 10 : 6;
    const dark = bushwick ? '#2c2018' : '#44332b';
    const gold = bushwick ? '#d1a336' : '#ac9f78';
    const pick = (palette: string[]) => palette[Math.floor(roll() * palette.length)];
    for (let x = 0; x < width; x++) {
        const dx = Math.min(x, width - x - 1);
        for (let y = 0; y < height; y++) {
            const dy = Math.min(y, height - y - 1);
            if (dy >= 5 && dx >= start) continue;
            let color = pick(border);
            if (dy === 2 && dx >= start) color = gold;
            if (dx === start - 3 && dy >= 3) color = gold;
            if ((dx === start - 1 && dy >= 4) || (dy === 4 && dx >= start)) color = dark;
            tile(rectangle(x, y, 1, 1), color);
        }
    }
    if (bushwick) {
        for (const x of [20, 42, 64]) {
            for (const y of [2, height - 3]) {
                tile(rectangle(x - 2, y - .5, 4, 2), dark);
                diamond(tile, x, y + .5, 2, 1, '#936749');
            }
        }
    }
    // Vary the heights within each column and split a few blocks diagonally.
    for (let x = start; x < width - start;) {
        const w = Math.min(width - start - x, 2 + Math.floor(4 * roll()));
        for (let y = 5; y < 5 + step;) {
            const h = Math.min(5 + step - y, 2 + Math.floor(3 * roll()));
            const block = rectangle(x, y, w, h);
            if (h >= 2 && w >= 2 && roll() < .35) {
                const [a, b, c, d] = roll() < .5 ? block : [...block.slice(1), block[0]];
                tile([a, b, c], pick(colors));
                tile([a, c, d], pick(colors));
            } else tile(block, pick(colors));
            y += h;
        }
        x += w;
    }
    if (initial && index % 2 === 0) {
        const x = width / 2, y = height / 2;
        for (const [r, color] of [[11.5, '#88603c'], [10.5, '#d1ae78'], [9.7, '#4a3027']] as const) {
            tile([[x - r, y - .55 * r], [x, y - .9 * r], [x + r, y - .55 * r],
                [x + r, y + .55 * r], [x, y + .9 * r], [x - r, y + .55 * r]], color, 1);
        }
        inscription(tile, initial, x, y, 16, 13, '#ede1c6');
    }
}

// This later name tablet sits immediately above the fretted band on
// Washington Heights' subway platform. The marble ledge caps the brick.
function washingtonHeights(context: WallContext, bottom: number) {
    const { sign, crop, area } = context;
    const top = bottom + .4;
    const scale = 1.05;
    const green = '#354c48', cream = '#f0e4c8', clay = '#9a5c33';
    repeat(context, sign.x, 40 * scale, top, tile => {
        // Each plaque is ten squares across, including its green
        // perimeter. One leg of the fret extends right from its top edge
        // while the other turns out from the foot of the next plaque.
        for (let x = 0; x < 40; x++) {
            const col = x % 20;
            for (let y = 0; y < 22; y++) {
                const edge = Math.min(y, 21 - y);
                let color = cream;
                if (edge === 0) color = '#536999';
                if (edge === 3) color = green;
                if (edge >= 6) {
                    if (col < 10) {
                        if (col === 0 || col === 9 || edge === 6) color = green;
                        else if (col >= 2 && col <= 7 && edge >= 8) {
                            const check = (Math.floor(col / 2) + Math.floor(y / 2)) % 2;
                            color = x < 20 ? clay : check ? '#985c38' : '#ddb669';
                        }
                    } else {
                        const u = y < 11 ? col - 10 : 19 - col;
                        if ((u <= 7 && edge === 6) || u === 7 || (u === 2 && edge >= 9) ||
                            (edge === 9 && u > 2 && u <= 5)) color = green;
                    }
                }
                tile(rectangle(x, y, 1, 1), color);
            }
        }
        const petal: PlaceTile = shape => tile(shape, cream);
        rosette(petal, 5, 11, 2, 4);
    }, scale);
    const ledge = top + 22 * scale;
    repeat(context, sign.x, 36, ledge, tile => {
        tile(rectangle(0, 0, 36, 7), '#aca9a3', 1);
        tile(rectangle(0, 6.2, 36, .8), '#674f43', 1);
    });
    for (let row = 0; ledge + 7 + 6 * row < crop.y + crop.height; row++) {
        repeat(context, sign.x + (row % 2) * 9, 18, ledge + 7 + row * 6, (tile, col) => {
            tile(rectangle(0, 0, 18, 6), col % 2 ? '#955335' : '#a35e3c');
        });
    }
    repeat(context, sign.x, 66, area.y, tile => {
        for (const y of [0, 3.3, 7.5]) {
            tile(rectangle(0, y, 66, 3.2), '#594333', .7);
            tile(rectangle(0, y, 66, 2.4), '#bca487', 1);
            tile(rectangle(0, y + .3, 66, .9), '#e9dac3', 1.5);
            tile(rectangle(y * 2, y - .3, 1.6, 3.3), '#947864', 2);
        }
    });
}

// The cable drops to its connection just above the name tablet. It runs
// under clamps anchored in the glazed tile.
function conduit(context: WallContext, top: number, color: string) {
    const { sign, tile } = context;
    repeat(context, sign.x, 54, top, t => {
        t(rectangle(0, 0, 54, 1.8), '#554b41', .5);
        t(rectangle(0, .15, 54, 1.1), color, 1);
        t(rectangle(22, -.5, 1.6, 2.8), '#75624d', 1.5);
    });
    const x = sign.x + sign.width / 2;
    const y = sign.y - top - 7;
    tile([[x + 7, top + 1], [x + 8.5, top + 1], [x + 8.5, top + y - 4], [x + 8, top + y - 2],
        [x + 6, top + y - .5], [x + 4, top + y], [x - 8, top + y], [x - 8, top + y - 1.5],
        [x + 4, top + y - 1.5], [x + 6, top + y - 2.3], [x + 7, top + y - 4]], color, 1);
    tile(rectangle(x - 10, top + y - 2, 4, 2.6), '#706655', 1.5);
    tile(rectangle(x - 9.5, top + y - 1.6, 3, 1.5), '#948370', 2);
    tile(rectangle(x + 6.5, top + 5, 2.6, 1), '#726a61', 1.5);
}

function eighthAvenue(id: 'chelsea' | 'eighth50', context: WallContext, bottom: number) {
    const { sign, area, badge, white } = context;
    const p = 5.8;
    const base = sign.y + p * Math.ceil((bottom + 10 - sign.y) / p);
    if (id === 'chelsea') {
        conduit(context, area.y + 2, '#ada59a');
    } else {
        // Inset blue tile at the ends of the square piers on the lower level.
        // https://commons.wikimedia.org/wiki/File:50th_St_IND_8th_Av_15.jpg
        const span = area.width - 4 * p;
        const ink = '#202340';
        repeat(context, area.x, span, area.y, tile => {
            const height = base - area.y;
            for (let y = height - p; y > context.crop.y - area.y - p; y -= p) {
                for (let i = 0; i < 4; i++) {
                    tile(rectangle(i * p, y, p, p), y < .1 || i === 0 || i === 3 ? ink : white, .7);
                }
            }
            tile(rectangle(p, 5 * p, 2 * p, p), '#101315', 1);
            inscription(tile, badge || platformWalls.eighth50.badge, p * 2, p * 5.5, 1.75 * p, p * .8, '#f3eedd');
        });
    }
    wainscot(context, base, id === 'chelsea' ? '#765e4a' : '#645043');
}

// 137 St's later pink tablet carries a three-faced relief, flanked by
// a stepped Greek key under an egg-and-dart cornice.
function college(context: WallContext, cx: number) {
    const { sign, tile, area } = context;
    const pink = '#c78d78', ink = '#38282a';
    repeat(context, cx - 5, 10, area.y, t => {
        t(rectangle(0, 0, 10, 12), '#67422d', 1);
        t(rectangle(0, 0, 10, 1.6), '#c5a87c', 2);
        t(rectangle(0, 10, 10, 2), '#bda581', 1.5);
        ellipse(t, 5, 5.3, 4.4, 5.1, '#dfc391', 1.4);
        ellipse(t, 5, 5, 3.5, 4.6, '#7f5e3a', 1.7);
        ellipse(t, 5, 4.8, 2.8, 4, '#cfa971', 2);
        t([[.2, 9.6], [1.3, 6], [2.1, 7.4], [2.6, 9.6]], '#c1a074', 1.5);
        t([[9.8, 9.6], [8.7, 6], [7.9, 7.4], [7.4, 9.6]], '#c1a074', 1.5);
    });
    const y = sign.y - 28;
    const width = Math.max(sign.width, 54);
    // One complete turn of the black key, read down six courses.
    const key = ['11111110', '10000010', '10111010', '11101010', '00001010', '11111011'];
    const unit = width / (8 * Math.round(width / 8));
    for (let col = 0; col < Math.round(width / unit); col++) {
        const x = cx - width / 2 + col * unit;
        const raised = Math.abs(x + unit / 2 - cx) < 22;
        for (let row = raised ? 0 : 16; row < 28; row++) {
            const side = Math.floor(Math.abs(x + unit / 2 - cx));
            const fret = row >= 19 && row < 25 && key[row - 19][col % 8] === '1';
            const shoulder = row > 2 && row < 19 && side >= 13 && side < 19 &&
                key[18 - side][(row - 3) % 8] === '1';
            const border = row === 1 || row === 26 || (raised && side >= 20 && side < 21 && row < 18);
            const black = border || fret || shoulder || (row === 17 && side >= 20);
            tile(rectangle(x, y + row, unit, 1), black ? ink : pink);
        }
    }
    const portrait: WallTile = (shape, color, level) =>
        tile(shape.map(([x, v]) => [cx + x, y + 14 + v]), color, level);
    for (const [r, color] of [[13.7, ink], [13.1, pink], [12.2, '#885835'], [11, '#19181c']] as const) {
        ellipse(portrait, 0, 0, r, r, color, .8);
    }
    const clay = '#a76d57', light = '#daa18a', dark = '#764937';
    ellipse(portrait, 0, 0, 7, 8.5, clay, 1);
    for (let i = 0; i < 25; i++) {
        const a = i * Math.PI * 2 / 25;
        ellipse(portrait, 11.6 * Math.cos(a), 11.6 * Math.sin(a), .47, .47, '#dba260', 1.1);
    }
    const curl: PlaceTile = shape => portrait(shape, light, 1.6);
    for (const side of [-1, 1]) {
        const half: WallTile = (shape, color, level) =>
            portrait(shape.map(([x, v]) => [x * side, v]), color, level);
        half([[2, -6], [7.2, -5], [8, -3], [7.5, -1.7], [8.6, .1], [7.7, .3],
            [7.7, 2], [6.4, 3.7], [5.4, 4], [4, 3.4], [4, 7], [1, 7]], '#bd7e65', 1.3);
        half([[5.5, -2.1], [7.5, -2], [6.6, -1.2]], dark, 1.4);
        half([[6.3, 1.1], [7.8, 1], [7.6, 1.6]], dark, 1.4);
        half([[4.6, -3.3], [5.8, -4], [7.8, -2.9], [7.4, -2.5], [5.8, -3.3]], light, 1.65);
        for (let i = 0; i < 5; i++) {
            const a = i * .36;
            ellipse(half, Math.sin(a) * 7.8, -4.1 - Math.cos(a) * 3.8, 1.35, 1, '#c3886a', 1.55);
        }
        scroll(curl, side * 5, -5.2, 2.2, .7, side);
        scroll(curl, side * 4.3, 2.3, 2.4, 1, side);
    }
    portrait([[-4.8, -4.4], [-3, -5.4], [0, -6], [3, -5.4], [4.8, -4.4],
        [3.7, .6], [2.1, 2.1], [0, 2.9], [-2.1, 2.1], [-3.7, .6]], light, 1.6);
    for (const x of [-2, 2]) {
        ellipse(portrait, x, -2.7, 1.4, .75, clay, 1.75);
        ellipse(portrait, x, -2.9, 1.25, .48, '#f4b999', 1.85);
        ellipse(portrait, x, -2.5, .52, .38, dark, 1.9);
    }
    portrait([[-.3, -3.5], [.2, -3.5], [.8, -.4], [-.7, -.4]], '#e8b497', 2);
    portrait([[-1.4, .7], [0, .4], [1.4, .7], [0, 1.3]], dark, 2);
}

function ferry(context: WallContext) {
    const { area, crop, badge, white } = context;
    const end = area.y + area.height - 9;
    const ink = '#53271d', relief = '#9b4c2d', buff = '#dda65e';
    repeat(context, area.x, 18, area.y, tile => {
        tile(rectangle(0, 0, 18, 38), ink, 1);
        tile(rectangle(.7, 10, 16.6, 26.9), '#98412e', 1.4);
        tile(rectangle(1.3, 10.5, 15.4, 25.8), '#6e2f20', 1.2);
        tile(rectangle(2, 11.4, 14, 24.3), '#803323', 1.1);
        tile(rectangle(0, 0, 18, 1), relief, 2);
        tile(rectangle(0, 7, 18, 1.8), relief, 2);
        const leaf: PlaceTile = (shape, material, elevation) =>
            tile(shape, material === 'rim' ? relief : buff, elevation);
        scroll(leaf, 4, 4, 3.3, -.2);
        scroll(leaf, 14, 4, 3.3, 2.9);
        rosette(leaf, 9, 4.2, 2.3, 6);
        for (let x = 0; x < 18; x += 1.5) {
            for (let y = 38; y < 44; y += 1.5) tile(rectangle(x, y, 1.5, 1.5), '#c18a69');
        }
    });
    // The ship plaques sit astride each panel division. The narrower marble
    // pier continues under the initials all the way to the sill.
    repeat(context, area.x, area.width - 81, area.y + 9, tile => {
        const place: WallTile = (shape, color, level) =>
            tile(shape.map(([x, y]) => [40.5 + x, y]), color, level);
        const height = end - area.y - 9;
        for (const x of [-20, 15.5]) {
            for (let j = 0; j < 3; j++) {
                for (let row = 34; row < height; row += 1.5) {
                    place(rectangle(x + 1.5 * j, row, 1.5, 1.5), '#bc835f');
                }
            }
        }
        place(rectangle(-15.5, 34, 31, height - 34), white, .5);
        ship(place);
        place(rectangle(-15.5, 38, 31, 13), '#aa673b', 1);
        place(rectangle(-14, 39.5, 28, 10), buff, 1.2);
        place(rectangle(-12.5, 40.3, 25, 8.4), '#802f24', 1.4);
        for (const x of [-12, 12]) {
            ellipse(place, x, 44.5, 3.4, 6.2, '#ba9956', 1.5);
            const spiral: PlaceTile = shape => place(shape, '#666b38', 1.8);
            for (const y of [42, 47]) scroll(spiral, x, y, 2.7, Math.PI / 2);
        }
        inscription(place, badge || platformWalls.ferry.badge, 0, 44.5, 17, 7, '#e2ce88');
    });
    repeat(context, area.x, 36, end, tile => {
        tile(rectangle(0, 0, 36, 1.5), ink, 1.3);
        tile(rectangle(0, 1.5, 36, 7.5), '#92452c', 1);
        const petal: PlaceTile = shape => tile(shape, '#c27550', 2);
        for (const x of [0, 18]) {
            scroll(petal, x + 5, 5.2, 3.5, 0);
            rosette(petal, x + 11, 5.2, 3.2, 6);
            scroll(petal, x + 16, 5.2, 2, Math.PI);
        }
        for (let y = 9; y + end < crop.y + crop.height; y += 9) tile(rectangle(0, y, 36, 9), ink, 1);
    });
}

// Original illustration of the Hudson River sloop against clouds and
// textured water in the old loop station's glazed terracotta.
function ship(tile: WallTile) {
    const sand = '#c39758', cream = '#e5d7aa', rust = '#936138', dark = '#5a382d';
    tile(rectangle(-40, 0, 80, 32), rust, 1);
    tile(rectangle(-39, 1, 78, 30), '#6e4932', 1.25);
    tile(rectangle(-27, 0, 54, 32), sand, 1.4);
    tile(rectangle(-15.5, 31, 31, 7), sand, 1.5);
    tile(rectangle(-25, 1.5, 50, 23), '#354b73', 1.5);
    const clouds: Point[] = [[-25, 18], [-23, 15.4], [-21, 14.8], [-19, 15.4], [-17, 14.2], [-15, 14.2],
        [-13, 15.5], [-12, 16.8], [-8, 17], [-6, 18.5], [-6, 22], [-25, 22]];
    for (const side of [-1, 1]) {
        const sky: WallTile = (shape, color, level) =>
            tile(shape.map(([x, y]) => [x * side, y + (side === 1 ? 1 : 0)]), color, level);
        sky(clouds, '#c4b597', 1.55);
        sky([[-25, 20], [-21, 16], [-18, 16], [-16, 17.5], [-15, 16], [-13, 19], [-9, 20],
            [-8, 22], [-25, 22]], '#a79277', 1.6);
        sky([[-21, 15.5], [-19, 15.8], [-17, 14.6], [-15, 14.6], [-13, 16.5], [-16, 15.4],
            [-19, 16.8]], '#ecdaaa', 1.6);
    }
    tile([[-25, 21], [25, 21], [25, 30], [13, 30], [13, 35], [-13, 35], [-13, 30], [-25, 30]], '#315843', 1.55);
    for (let i = 0; i < 40; i++) {
        const limit = i < 30 ? 21 : 10;
        const x = Math.sin(13 * i) * limit, y = 21.7 + .3 * i;
        tile([[x - 2.5, y], [x, y - .35], [x + 2.8, y], [x, y + .5]], i % 3 ? '#688272' : '#a2ad8a', 1.8);
    }
    tile([[-15, 22], [1, 23.5], [14, 21.2], [7, 26], [-4, 25.7], [-13, 24.5]], dark, 1.7);
    tile([[-13, 22.7], [1, 24], [10, 22.7], [6, 25.3], [-4, 25]], '#b88552', 1.85);
    tile([[-1.1, 5], [-.4, 4.5], [1, 23.5], [-.1, 23.5]], dark, 2);
    tile([[-12, 23], [-1.1, 6], [-.9, 6], [-11.2, 23]], dark, 1.75);
    tile([[-9, 22.5], [-8, 21], [-7.4, 20], [-6.8, 21.5], [-6, 22.8]], dark, 1.85);
    ellipse(tile, -7.6, 20, .6, .7, '#ae835e', 1.85);
    tile([[-1, 5], [4.5, 7], [-.6, 7.6]], '#d19468', 2);
    tile([[-1.2, 8.3], [-.4, 19.4], [-11, 21], [-5, 16.3]], cream, 2);
    tile([[-.2, 6], [5, 9], [10, 15.4], [12, 21], [8, 19.3], [4.4, 19.7], [3.6, 11.5]], '#ddc58d', 2);
    tile([[2, 8.2], [4.7, 10], [6.4, 15.7], [4.8, 18.6]], cream, 2);
    tile([[-1.4, 14], [-1, 19], [-8, 20.3]], '#fff1cd', 2);
    tile([[4, 10], [5, 10.5], [9, 22], [8.5, 22]], rust, 2);
    tile([[7, 17], [7.8, 12.9], [9.7, 17.2], [11.3, 20.3]], '#f8e8bd', 2);
    tile([[-5, 23], [5, 23], [9, 22.3], [6, 23.5], [1, 23.8]], sand, 2);
    for (const side of [-1, 1]) {
        const wreath: WallTile = (shape, color, level) =>
            tile(shape.map(([x, y]) => [x * side, y]), color, level);
        // Two lobes and a raised berry form a cluster of the festoon.
        function cluster(x: number, y: number, angle: number) {
            const leaf: WallTile = (shape, color, level) => wreath(shape.map(([u, v]) => [
                x + u * Math.cos(angle) - v * Math.sin(angle), y + u * Math.sin(angle) + v * Math.cos(angle),
            ]), color, level);
            leaf([[-2, 0], [-1.5, -1.9], [1, -2.3], [2.9, -2], [2, -.4], [0, .8]], '#a57b45', 1.7);
            leaf([[-2.5, .9], [-1, 1.8], [1.2, 2.5], [3.4, 2.4], [2, 1], [0, -.8]], '#d5a966', 1.8);
            ellipse(leaf, .25, 0, 1.2, 1, '#c39b5a', 1.9);
            ellipse(leaf, -.1, -.2, .5, .35, '#eed79b', 2);
        }
        for (let i = 0; i < 11; i++) {
            const a = i * Math.PI / 10;
            cluster(2 + i * 2.6, 1.8 + 4.2 * Math.sin(a), .5 * Math.cos(a));
            cluster(32 + .8 * Math.sin(i * .7), 4.8 + i * 2, 1.2 + i * .06);
        }
        for (const y of [10, 18]) {
            wreath([[29.3, y - 1], [29.3, y - 3], [35.3, y], [35.1, y + 2]], '#e3c58b', 2);
        }
        for (const x of [9, 19]) {
            tile([[side * (x - 2), 3], [side * x, 2.3], [side * (x + 2), 7],
                [side * x, 7.7]], '#e3c58b', 2);
        }
        ellipse(tile, side * 32, 2.5, 3.4, 3.4, dark, 1.9);
        ellipse(tile, side * 32, 2.5, 2.6, 2.6, '#d7af65', 2);
    }
}
