import { glassTile, random, rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import { paintedWall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';

// Each repeat is measured in that station's own frieze tesserae. Leave
// enough white courses below the frieze for any pendant to clear the name.
const bands = {
    prince: { unit: .75, columns: 111, rows: 24, gap: 9, draw: prince },
    canal: { unit: 1.5, columns: 96, rows: 18, gap: 9, draw: canal },
    cypress: { unit: 2.25, columns: 36, rows: 10, gap: 9, draw: cypress },
};
type DualWall = keyof typeof bands;

export function dualArea(id: DualWall, { sign, bounds }: WallSubject): View {
    const { unit, rows, gap } = bands[id];
    const y = sign.y - gap - rows * unit;
    const bottom = bounds.y + bounds.height + (id === 'prince' ? 10 : 4.5);
    return { x: bounds.x - gap, y, width: bounds.width + 2 * gap, height: bottom - y };
}

export function dualWall(id: DualWall, context: WallContext) {
    const { crop, area, sign, tile } = context;
    const { unit, columns, draw } = bands[id];
    const span = unit * columns;
    const frieze = id === 'prince' ? { surface: 'smalti', glass: glassTile(unit, .132) } as const : undefined;
    const pendants = id === 'prince' || id === 'cypress';
    const start = sign.x + sign.width / 2 - (pendants ? 0 : span / 2);
    // The Prince Street pendants cross the white mitered frame.
    if (id === 'prince') princeFrame(context);
    // Anchor each panel and its color variations to the name. A wider
    // export only reveals more panels at the ends of the same wall.
    for (let i = Math.floor((crop.x - start) / span); start + i * span < crop.x + crop.width; i++) {
        const left = start + i * span;
        if (id === 'prince' && crop.y < area.y) princeCeiling(tile, left, area.y, span, crop.y);
        draw((shape, color, level, finish) => {
            if (shape.every(([x]) => left + x * unit < crop.x) ||
                shape.every(([x]) => left + x * unit > crop.x + crop.width)) return;
            tile(shape.map(([x, y]) => [left + x * unit, area.y + y * unit]), color, level, finish ?? frieze);
        }, i);
    }
    base(id, context);
}

function diamond(tile: WallTile, x: number, y: number, r: number, color: string) {
    tile([[x, y - r], [x + r, y], [x, y + r], [x - r, y]], color);
}

// Prince St, nycsubway.org/perl/show?127025. White corner joints run at
// 45 degrees into the tablet. The checked line is a separate inlay below.
function princeFrame({ tile, crop, sign, bounds, white }: WallContext) {
    const { x, y, width, height } = sign;
    const h = 4.5;
    const across = Math.round(width / (2 * h)), down = Math.round(height / (2 * h));
    for (const side of [-1, 1]) {
        const row = side < 0 ? y : y + height;
        const col = side < 0 ? x : x + width;
        for (let i = 0; i < across; i++) {
            const a = x + width * i / across, b = x + width * (i + 1) / across;
            tile([[a, row], [b, row], [b + (i === across - 1 ? h : 0), row + side * h],
                [a - (i === 0 ? h : 0), row + side * h]], white);
        }
        for (let i = 0; i < down; i++) {
            const a = y + height * i / down, b = y + height * (i + 1) / down;
            tile([[col, a], [col, b], [col + side * h, b + (i === down - 1 ? h : 0)],
                [col + side * h, a - (i === 0 ? h : 0)]], white);
        }
    }
    for (let i = Math.floor(crop.x / 0.75); i * 0.75 < crop.x + crop.width; i++) {
        tile(rectangle(i * 0.75, bounds.y + bounds.height + 2 * h - 0.375, 0.75, 0.75), i % 2 ? '#2b2632' : '#f9efdc');
    }
}

// On a taller wall the ends of the beams sit over the pendants.
// Keep each plaster bay fixed to its panel, even on portrait wallpaper.
function princeCeiling(tile: WallTile, left: number, bottom: number, span: number, top: number) {
    const x = left + span / 2;
    for (let edge = bottom; edge > top; edge -= 50) {
        const y = edge - 50;
        const end = Math.min(edge + .25, bottom - 10);
        tile(rectangle(left - .15, y, span + .3, 50.25), '#bbb5a3', .02, paintedWall);
        tile(rectangle(x - 7.5, y, 14, end - y), '#6b6656', .11, paintedWall);
        tile(rectangle(x - 6.4, y, 12, end - y - .2), '#98907a', .55, paintedWall);
        tile(rectangle(x + 5.6, y, .37, end - y - .2), '#bfb59c', .55, paintedWall);
    }
    tile(rectangle(left - .15, bottom - .43, span + .3, .56), '#d9ccac', .06, paintedWall);
}

// The staggered cream and slate courses stop at a square grid around
// the pendant. The six-by-six inset is turned 45 degrees in that grid.
// https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG
function prince(tile: WallTile, panel: number) {
    const roll = random(302 + panel);
    const pick = (colors: string[]) => colors[Math.floor(roll() * colors.length)];
    const slate = ['#354159', '#343c4b', '#545c66', '#3d4757', '#4c5262', '#343d52', '#60656b'];
    const amber = ['#bd9245', '#c29749', '#c09a51', '#ab8139', '#cc9e57'];
    const green = ['#879368', '#8b9a70', '#819467', '#89945e', '#788c5a'];
    const cream = ['#d8c5a8', '#deceb5', '#dfd7c6', '#cebf98', '#b2a784', '#e8d8c8', '#e2d9be', '#c0b59e', '#b8b598', '#ccc59f'];
    const olive = ['#50633c', '#545d3c', '#535d33', '#5b633d', '#606738'];
    const center = 55.5;
    for (let row = 0; row < 24; row++) {
        const y = Math.abs(row + .5 - 12);
        const stagger = y < 6 || y > 9;
        if (stagger) {
            const count = 39 + Math.floor(5 * roll());
            for (const left of [0, 65]) {
                let x = left;
                for (let i = 1; i <= count; i++) {
                    const end = left + (i === count ? 46 : i * 46 / count + .45 * (roll() - .5));
                    tile(rectangle(x, row, end - x, 1), pick(y < 6 ? cream : slate));
                    x = end;
                }
            }
        }
        for (let column = stagger ? 46 : 0; column < (stagger ? 65 : 111); column++) {
            const x = Math.abs(column + .5 - center);
            if (x + y < 4.5) continue;
            let color = pick(y > 9 ? slate : y > 8 ? amber : y > 6 ? green : cream);
            if (x <= 9 && y < 7) color = x >= 7 || y >= 6 ? pick(green) : x === 6 || y >= 5 ? '#1a2f55' : pick(cream);
            if (x <= 2) color = pick(x === 2 ? amber : slate);
            // The field pieces touching the inset are triangles.
            // The center column meets its tip.
            const square = rectangle(column, row, 1, 1);
            const cut = x && x + y === 4.5 ? square.filter(([u, v]) => Math.abs(u - center) + Math.abs(v - 12) >= 4.5) : square;
            tile(cut, color);
        }
    }
    for (let i = 0; i < 6; i++) {
        for (let j = 0; j < 6; j++) {
            const border = i === 0 || i === 5 || j === 0 || j === 5;
            diamond(tile, center + (i - j) * .75, 12 + (i + j - 5) * .75, .75, pick(border ? amber : olive));
        }
    }
    for (let y = 24; y < 30; y++) {
        for (let x = 54; x <= 56; x++) tile(rectangle(x, y, 1, 1), pick(slate));
    }
    diamond(tile, center, 30, 2.14, '#111f3f');
    diamond(tile, center, 30, 1.9, '#233b62');
}

// Canal St, nycsubway.org/perl/show?1662 and ?1660. The green field
// steps into both blue borders above the center of the name.
function canal(tile: WallTile, panel: number) {
    const roll = random(624 + panel);
    const gold = '#efd282', clay = '#a35039', navy = '#324c78';
    const aqua = ['#7ba5a2', '#85a998', '#9bc0af', '#8cb0a3', '#93ada3'];
    for (let x = 0; x < 96; x++) {
        const dx = Math.abs(x + 0.5 - 48);
        for (let y = 0; y < 18; y++) {
            const dy = Math.abs(y + 0.5 - 9);
            let color = aqua[Math.floor(roll() * aqua.length)];
            if (dy > 8) color = clay;
            else if (dx > 14 && dy > 5) color = roll() < 0.25 ? '#202842' : navy;
            else if (dx > 13 && dy > 4) color = gold;
            else if (dx > 17 && dx < 25 && dy < 4) {
                if (dx < 18 || dx > 24 || dy > 3 || (y === 7 && dx < 23) || (y === 10 && dx > 19)) color = gold;
            } else if (dx > 7 && dx < 13 && dy < 3) {
                if (dx < 8 || dy > 2 || (dx > 11 && y < 10) || (y === 9 && dx > 9)) color = clay;
            }
            tile(rectangle(x, y, 1, 1), color);
        }
    }
    for (const [x, y] of [[45, 9], [51, 9]]) {
        diamond(tile, x, y, 4.5, gold);
        diamond(tile, x, y, 3, '#76a29c');
        diamond(tile, x, y, 1.25, navy);
    }
    for (const [x, y] of [[41, 9], [55, 9], [48, 4], [48, 14]]) diamond(tile, x, y, 1.2, clay);
}

// Cypress Ave, nycsubway.org/perl/show?88867. Blue diamonds form a chain
// along either edge, with a green pendant under each larger gold diamond.
function cypress(tile: WallTile) {
    const blue = '#2c4588', clay = '#b66939', leaf = '#659441';
    for (const y of [0, 9]) {
        for (let x = 0; x < 36; x += 2) tile(rectangle(x, y, 2, 1), '#7c9477');
    }
    for (const left of [0, 20]) {
        for (let x = left; x < left + 16; x += 4) tile(rectangle(x, 3, 4, 4), '#ddc79e');
        for (let x = left; x < left + 16; x++) {
            for (const y of [1, 7]) {
                tile(rectangle(x, y, 1, 2), clay);
                diamond(tile, x + 0.5, y === 1 ? 1.5 : 8.5, 0.5, blue);
            }
        }
    }
    for (let i = 0; i < 6; i++) {
        const t = i * 4 / 6;
        for (const x of [14, 20]) tile(rectangle(x, 3 + t, 2, 4 / 6), clay);
        for (const y of [1, 7]) tile(rectangle(16 + t, y, 4 / 6, 2), clay);
    }
    for (const x of [14, 20]) {
        for (const y of [1, 7]) {
            tile(rectangle(x, y, 2, 2), '#dfc890');
            diamond(tile, x + 1, y + 1, 1, leaf);
        }
    }
    tile(rectangle(16, 3, 4, 4), blue);
    diamond(tile, 18, 5, 2, '#edbf49');
    diamond(tile, 18, 10, 1.2, leaf);
}

function base(id: DualWall, { sign, bounds, tile, crop }: WallContext) {
    if (id === 'cypress') return;
    const floor = crop.y + crop.height;
    const pitch = id === 'prince' ? 4.5 : bands[id].gap;
    // Round down the wall to a full course, clear of any arrows or artwork.
    const minimum = Math.max(sign.y + sign.height + 45, bounds.y + bounds.height + 18);
    const bottom = sign.y + Math.ceil((minimum - sign.y) / pitch) * pitch;
    if (bottom > floor) return;
    if (id === 'prince') {
        for (let i = Math.floor(crop.x); i < crop.x + crop.width; i++) {
            for (let row = 0; row < 4; row++) {
                tile(rectangle(i, bottom + row, 1, 1), row === 0 || row === 3 ? '#293662' : '#7d905f');
            }
        }
    } else {
        for (let y = bottom; y < floor; y += pitch) {
            const start = Math.floor((crop.x - sign.x) / pitch);
            for (let i = start; sign.x + i * pitch < crop.x + crop.width; i++) {
                tile(rectangle(sign.x + i * pitch, y, pitch, pitch), id === 'canal' ? '#234554' : '#29385b');
            }
        }
    }
}
