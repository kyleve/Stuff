import { rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import type { WallContext, WallSubject, WallTile } from './geometry.ts';
import { indArea, indWall } from './ind.ts';
import type { LostWall } from './lost-catalog.ts';

// The old names at 65 St, Court Sq and Briarwood survive on the
// same standard IND bands as the rest of the Queens Boulevard line.
const borders = {
    lostHudson: { top: 40, sides: 10 },
    lostVernon: { top: 27, sides: 10 },
    lostPacific: { top: 4, sides: 62 },
    lostCentral: { top: 10, sides: 34 },
    lostMott: { top: 8, sides: 18 },
};

export function lostArea(id: LostWall, subject: WallSubject): View {
    if (id === 'lostEly' || id === 'lostVan' || id === 'lostRowan') return indArea(id, subject);
    const { top, sides } = borders[id];
    const { sign, bounds } = subject;
    const y = sign.y - top;
    return {
        x: bounds.x - sides, y, width: bounds.width + 2 * sides,
        height: bounds.y + bounds.height - y + (id === 'lostMott' ? 18 : 12),
    };
}

// Cut both halves of each diagonal joint. This keeps the contrasting
// ground flush with the diamond in the relief renderer.
function diamond(tile: WallTile, cx: number, cy: number, count: number, fill: string, edge: string, ground: string) {
    const unit = 1.5;
    for (const u of [-1, 1]) {
        for (const v of [-1, 1]) {
            for (let i = 0; i < count; i++) {
                for (let j = 0; j < count; j++) {
                    const cut = rectangle(cx + u * i * unit, cy + v * j * unit, u * unit, v * unit);
                    if (i + j === count - 1) {
                        tile([cut[0], cut[1], cut[3]], edge);
                        tile([cut[1], cut[2], cut[3]], ground);
                    } else {
                        tile(cut, i + j >= count ? ground : i + j >= count - 3 ? edge : fill);
                    }
                }
            }
        }
    }
}

// Pacific Street is set into the frieze. Run the gold and umber rails
// straight out from the Dual Contracts border before placing the rosettes.
function pacific({ crop, sign, tile }: WallContext) {
    const gold = '#d7a448', umber = '#534431', green = '#2f362c';
    const center = sign.y + sign.height / 2;
    for (const side of [-1, 1]) {
        const edge = sign.x + (side < 0 ? 0 : sign.width);
        const extent = side < 0 ? edge - crop.x : crop.x + crop.width - edge;
        for (let i = 0; i < extent; i += 2) {
            const x = edge + side * i;
            for (let j = 0; j < sign.height; j += 2) {
                const depth = Math.min(j, sign.height - 2 - j);
                const color = depth < 4 ? '#ad7d35' : depth < 6 ? umber : gold;
                tile(rectangle(x, sign.y + j, side * 2, 2), color);
            }
        }
        for (let i = 35; i < extent + 21; i += 100) {
            const cx = edge + side * i;
            diamond(tile, cx, center, 7, '#a06a43', green, gold);
            for (const dx of [-15, 15]) {
                for (const dy of [-4.5, 4.5]) diamond(tile, cx + dx, center + dy, 3, green, umber, gold);
            }
        }
    }
    const y = sign.y + sign.height + 108;
    if (y > crop.y + crop.height) return;
    for (let x = sign.x + 9 * Math.floor((crop.x - sign.x) / 9); x < crop.x + crop.width; x += 9) {
        tile([[x, y + 4.5], [x + 4.5, y], [x + 9, y], [x + 4.5, y + 4.5]], '#be493b');
        tile([[x, y], [x + 4.5, y], [x, y + 4.5]], '#eeeadf');
        tile([[x + 4.5, y + 4.5], [x + 9, y], [x + 9, y + 4.5]], '#eeeadf');
    }
}

// Cortlandt's little green diamonds flank a larger one at each joint.
// The Vernon Avenue sign has a shallower olive and ochre frieze.
function frieze(context: WallContext, hudson: boolean) {
    const { tile, crop, sign, area } = context;
    const gold = hudson ? '#cea14a' : '#c59638';
    const green = hudson ? '#416352' : '#344533';
    const rows = hudson ? 20 : 12;
    const width = hudson ? 64 : 42;
    const count = hudson ? 6 : 4;
    const size = width * 1.5;
    const anchor = sign.x + sign.width / 2;
    const flecks = ['#c1aa78', '#b4a887', '#b6b9a8', '#ab8d63', '#cdc5a7'];
    for (let k = Math.floor((crop.x - anchor) / size); anchor + k * size < crop.x + crop.width; k++) {
        const start = anchor + size * k;
        for (let i = 0; i < width; i++) {
            for (let j = 0; j < rows; j++) {
                const dx = Math.abs(i + .5 - width / 2);
                const dy = Math.min(j, rows - 1 - j);
                const edge = Math.min(dx - count - .5, dy);
                let color = gold;
                if (edge === 2) color = green;
                if (edge >= 4) color = hudson ? flecks[(i * i + j * 3 + i * j) % flecks.length] : '#263b45';
                if (dx < 2 && dy >= 2) color = '#58252a';
                tile(rectangle(start + 1.5 * i, area.y + 1.5 * j, 1.5, 1.5), color);
            }
        }
        const x = start + size / 2, y = area.y + .75 * rows;
        diamond(tile, x, y, count, green, '#63805c', gold);
        if (hudson) {
            for (const dx of [-8, 8]) {
                for (const dy of [-8, 8]) diamond(tile, x + dx, y + dy, 2, green, green, gold);
            }
        }
    }
}

export function lostWall(id: LostWall, context: WallContext) {
    switch (id) {
        case 'lostEly': case 'lostVan': case 'lostRowan': return indWall(id, context);
        case 'lostPacific': return pacific(context);
        case 'lostHudson': case 'lostVernon': return frieze(context, id === 'lostHudson');
    }
    const { sign, tile, crop, white } = context;
    if (id === 'lostCentral') {
        // A porcelain moulding caps the transfer corridor at East 149th.
        for (let x = sign.x + 18 * Math.floor((crop.x - sign.x) / 18); x < crop.x + crop.width; x += 18) {
            tile(rectangle(x, sign.y - 10, 18, 3), white, 1.6);
            tile(rectangle(x, sign.y - 7, 18, 7), white, .5);
        }
        for (const x of [sign.x - 9, sign.x + sign.width + 9]) {
            diamond(tile, x, sign.y + 9, 6, '#a55136', '#243158', '#697777');
        }
        return;
    }
    // The dark rails above and below Mott Avenue sit outside the blue frame.
    for (let x = sign.x; x < sign.x + sign.width; x += 1.5) {
        const w = Math.min(1.5, sign.x + sign.width - x);
        for (const start of [sign.y - 7.5, sign.y + sign.height]) {
            for (let j = 0; j < 5; j++) {
                tile(rectangle(x, start + 1.5 * j, w, 1.5), j === 0 || j === 4 ? '#3e554d' : '#463441');
            }
        }
    }
}
