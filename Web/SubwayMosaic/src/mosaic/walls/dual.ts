import { random, rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import type { WallContext, WallSubject, WallTile } from './geometry.ts';

// Each repeat is measured in that station's own frieze tesserae. Leave
// enough white courses below the frieze for any pendant to clear the name.
const bands = {
    prince: { unit: 1.125, columns: 64, rows: 16, gap: 9, draw: prince },
    canal: { unit: 1.5, columns: 96, rows: 18, gap: 9, draw: canal },
    montrose: { unit: 1.44, columns: 68, rows: 20, gap: 7.2, draw: montrose },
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
    const pendants = id === 'prince' || id === 'cypress';
    const start = sign.x + sign.width / 2 - (pendants ? 0 : span / 2);
    // The Prince Street pendants cross the white mitered frame.
    if (id === 'prince') princeFrame(context);
    // Anchor each panel and its color variations to the name. A wider
    // export only reveals more panels at the ends of the same wall.
    for (let i = Math.floor((crop.x - start) / span); start + i * span < crop.x + crop.width; i++) {
        const left = start + i * span;
        draw((shape, color) => {
            if (shape.every(([x]) => left + x * unit < crop.x) ||
                shape.every(([x]) => left + x * unit > crop.x + crop.width)) return;
            tile(shape.map(([x, y]) => [left + x * unit, area.y + y * unit]), color);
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

function prince(tile: WallTile, panel: number) {
    const roll = random(302 + panel);
    const blue = '#26366b', amber = '#dbab4d', green = '#899c63';
    const cream = ['#e0c896', '#ddcbaf', '#e4dbc8', '#c7ba91', '#d4d3b7', '#d2b692'];
    for (let x = 0; x < 64; x++) {
        const dx = Math.abs(x + 0.5 - 32);
        for (let y = 0; y < 16; y++) {
            const dy = Math.abs(y + 0.5 - 8);
            let color = dy > 6 ? '#3b4658' : dy > 5 ? amber : dy > 3 ? green : cream[Math.floor(roll() * cream.length)];
            if (dx < 7 && dy < 6) color = dx > 6 ? green : dx > 5 || dy > 5 ? blue : '#e2cfa3';
            if (dx < 2) color = dx < 1 ? '#404352' : amber;
            tile(rectangle(x, y, 1, 1), color);
        }
    }
    diamond(tile, 32, 8, 4.5, amber);
    diamond(tile, 32, 8, 3.2, '#637644');
    for (let y = 16; y < 20; y++) {
        for (const x of [31, 32]) tile(rectangle(x, y, 1, 1), '#38425a');
    }
    diamond(tile, 32, 20, 1.8, blue);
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

// Montrose Ave, nycsubway.org/perl/show?149510. The center panel consists
// of much larger, irregular porcelain pieces between narrow glass borders.
function montrose(tile: WallTile, panel: number) {
    const roll = random(9241 + panel);
    const blue = '#407fb2', white = '#f1e9d4';
    const dark = ['#33283d', '#431f2c', '#211d2d', '#703943', '#374264'];
    for (let x = 0; x < 68; x++) {
        const dx = Math.min(x, 67 - x);
        for (let y = 0; y < 20; y++) {
            const dy = Math.min(y, 19 - y);
            if (dx >= 6 && dy >= 5) continue;
            let color = dark[Math.floor(roll() * dark.length)];
            if (dy === 2) color = blue;
            if (dx === 2 && dy > 2) color = blue;
            if (dy >= 4 && dx >= 5) color = white;
            if (y === 2 && dx >= 4 && (dx - 4) % 17 < 5) color = '#e1b350';
            tile(rectangle(x, y, 1, 1), color);
        }
    }
    for (const x of [6.5, 23.5, 44.5, 61.5]) {
        tile([[x - 2.5, 2.5], [x, 1.5], [x + 2.5, 2.5], [x, 3.5]], '#9e4c39');
    }
    const pastel = ['#86aabe', '#c98f94', '#f0cf78', '#66889f', '#efe6cd', '#d9b776', '#b7b19e'];
    const color = () => pastel[Math.floor(roll() * pastel.length)];
    // Pack rectangles into a five-row grid, splitting some along a diagonal.
    // Starting at the next vacant square lets joints break between rows.
    const depth = new Array<number>(28).fill(0);
    for (let row = 0; row < 5; row++) {
        for (let col = 0; col < depth.length; col++) {
            if (depth[col] > row) continue;
            const w = depth[col + 1] === row && roll() < 0.7 ? 2 : 1;
            const h = row < 4 && roll() < 0.55 ? 2 : 1;
            depth.fill(row + h, col, col + w);
            const x = 6 + 2 * col, y = 5 + 2 * row;
            if (w === h && roll() < 0.25) {
                const corners = rectangle(x, y, 2 * w, 2 * h);
                const [a, b, c, d] = roll() < 0.5 ? corners : [...corners.slice(1), corners[0]];
                tile([a, b, c], color());
                tile([a, c, d], color());
            } else {
                tile(rectangle(x, y, 2 * w, 2 * h), color());
            }
        }
    }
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
