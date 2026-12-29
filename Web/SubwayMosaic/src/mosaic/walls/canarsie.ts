import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { montroseWall } from './montrose.ts';
import { mixedGlass } from '../glass-colors.ts';
import { badge as placeBadge, shards } from '../canarsie-panel.ts';
import { canarsieWalls, trackWalls, type CanarsieWall, type TrackWall } from './canarsie-catalog.ts';
import { disc, type Wall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';

type PanelWall = Exclude<CanarsieWall, 'montrose'>;
type Glazes = typeof canarsieWalls[PanelWall];
const ivory = '#eee2c6';
const pitch = 7;
const height = 24, span = 74;
const unit = 4 * pitch / height;

function panel(tile: WallTile, index: number, badge: string, { border, glass }: Glazes) {
    const roll = random(9534 + index);
    const pick = (colors: string[]) => colors[Math.floor(roll() * colors.length)];
    const [dark, middle, trim, accent] = border;
    const body = [dark, dark, middle, accent];
    // Widen the mullion only where there is a letter. Consecutive panels
    // share one mullion, so a wider wallpaper reveals the same joints.
    const first = index % 3 === 0 ? 14 : 5;
    const last = span - ((index + 1) % 3 === 0 ? 14 : 5);
    for (let x = 0; x < span; x++) {
        const side = Math.min(x - first, last - x - 1);
        for (let y = 0; y < height; y++) {
            const edge = Math.min(y, height - y - 1);
            if (edge >= 6 && side >= 0) continue;
            let color = pick(body);
            if (edge === 2 || (side === -3 && edge > 2)) color = trim;
            if (edge === 5 && side >= -1 || side === -1 && edge > 4) color = dark;
            if (side === -2 && edge > 2 && roll() > .7) color = ivory;
            tile(rectangle(x, y, 1, 1), color);
        }
    }
    for (const x of [first, (first + last) / 2, last]) {
        tile(rectangle(x - 3, 1.3, 6, 2.4), dark);
        tile([[x - 2.7, 2.5], [x, 1.4], [x + 2.7, 2.5], [x, 3.6]], trim);
    }
    shards(first, last, roll, piece => tile(piece, pick(glass)));
    if (index % 3 === 0) placeBadge(badge, (piece, material) => tile(piece, material === 'letter' ? ivory : pick(body)));
}

function band(id: PanelWall, { crop, sign, badge, tile, area, bounds }: WallContext) {
    const glazes = canarsieWalls[id];
    const center = sign.x + sign.width / 2;
    const end = crop.x + crop.width;
    // Draw the glass over both halves of the shared mullion, including
    // one just outside the crop if its rim is still visible.
    const first = Math.floor((crop.x - center - 9 * unit) / (span * unit));
    for (let i = first; center + (i * span - 9) * unit < end; i++) {
        const left = center + i * span * unit;
        const point = ([x, y]: Point): Point => [left + unit * x, area.y + unit * y];
        panel((pieces: Polygon, color: string) => {
            if (pieces.every(([x]) => left + x * unit < crop.x) || pieces.every(([x]) => left + x * unit > end)) return;
            tile(pieces.map(point), color);
        }, i, badge || glazes.badge, glazes);
    }
    const bottom = crop.y + crop.height;
    const top = Math.max(sign.y + sign.height + 9 * pitch, bounds.y + bounds.height + 2 * pitch);
    const y = sign.y + Math.ceil((top - sign.y) / pitch) * pitch;
    if (y >= bottom) return;
    for (let i = Math.floor((crop.x - sign.x) / pitch); sign.x + i * pitch < end; i++) {
        const x = sign.x + i * pitch;
        tile(rectangle(x, y, pitch, pitch), glazes.stripe);
        tile(rectangle(x, y + pitch, pitch, 2 * pitch), '#53504f');
        for (let row = y + 3 * pitch; row < bottom; row += 5 * pitch) {
            tile(rectangle(x, row, pitch, 5 * pitch), '#6c655d');
        }
    }
}

export function canarsieWall(id: CanarsieWall, subject: WallSubject): Wall {
    if (id === 'montrose') return montroseWall(subject);
    const { sign, bounds } = subject;
    const y = sign.y - 5 * pitch;
    return {
        area: { x: bounds.x - 2 * pitch, y, width: bounds.width + 4 * pitch, height: bounds.y + bounds.height + 2 * pitch - y },
        grid: 'square', pitch, draw: (context: WallContext) => band(id, context),
    };
}

function upright(x: number, kind: TrackWall, { sign, crop, tile }: WallContext) {
    const { side } = trackWalls[kind];
    const y = sign.y;
    const end = crop.y + crop.height;
    if (kind === 'eighthL' || kind === 'unionL') {
        const width = kind === 'eighthL' ? 6 : 8;
        for (let row = Math.floor((crop.y - y) / 6); y + 6 * row < end; row++) {
            const top = y + row * 6;
            tile(rectangle(x, top, width, 6), side);
            if (kind === 'eighthL') tile(rectangle(x + 12, top, width, 6), side);
        }
        if (kind === 'eighthL') return;
    }
    // Riveted plates hold the edge of the bay under the ceiling girder.
    const limit = kind === 'unionL' ? y + sign.height : end;
    for (let row = Math.floor((crop.y - y) / 72); y + 72 * row < limit; row++) {
        const top = y + 72 * row;
        const h = kind === 'unionL' ? Math.min(72, limit - top) : 72;
        tile(rectangle(x, top, 8, h), '#251f1c', 1.3);
        tile(rectangle(x + .34, top, 7.2, h), '#403933', 1.5);
        tile(rectangle(x + .63, top, .42, h), '#5a5650', 1.6);
        tile(rectangle(x + 6.8, top, .68, h), '#1f1c1b', 1.6);
    }
    const lip = kind === 'bedfordL' ? y + 3 : y + sign.height;
    tile(rectangle(x + .55, lip - 9, 6.9, 9), '#2c2a27', 1.7);
    for (const u of [2.2, 5.6]) {
        for (const v of [-2.18, -6.4]) tile(disc(x + u, lip + v, .95), '#403c36', 2.1);
    }
}

function trackBand(id: TrackWall, context: WallContext) {
    const { sign, crop, tile } = context;
    const { edge, side, colors } = trackWalls[id];
    const ribbon = id === 'myrtleL', terminal = id === 'eighthL';
    const left = crop.x, right = left + crop.width;
    const bottom = crop.y + crop.height;
    const ceiling = sign.y - (ribbon ? 9 : terminal ? 36 : 0);
    const lip = sign.y + sign.height;
    const b = terminal ? 18 : ribbon ? 0 : 8;
    for (let x = sign.x + Math.floor((left - sign.x) / 6) * 6; x < right; x += 6) {
        if (!ribbon) tile(rectangle(x, lip, 6, 3), edge);
        if (terminal) tile(rectangle(x, sign.y - 3, 6, 3), edge);
        if (ribbon) {
            for (let y = lip + 72; y < bottom; y += 6) tile(rectangle(x, y, 6, 6), side);
        }
    }
    for (let x = sign.x + Math.floor((left - sign.x) / 72) * 72; x < right; x += 72) {
        for (let y = ceiling; y > crop.y; y -= 24) {
            tile(rectangle(x, y - 24, 72, 24), '#302e2c', .3);
            tile(rectangle(x, y - 5, 72, 5), '#1c1b1b', .5);
        }
    }
    // Adjacent panels continue at a fixed spacing even if the editable
    // central bay expands to fit a longer inscription.
    for (const s of [-1, 1]) {
        const end = s < 0 ? left : right;
        const origin = s < 0 ? sign.x : sign.x + sign.width;
        for (let i = 0; s * (end - origin) > i * (span + b); i++) {
            const x = origin + s * i * (span + b);
            if (!ribbon) upright(s < 0 ? x - b : x, id, context);
            const roll = random(135 + i + s * 37);
            const cut: WallTile = (shape, color) =>
                tile(shape.map(([u, v]) => [x + s * (u + b), sign.y + v * sign.height / height]), color);
            const glaze = mixedGlass(colors, 'trackside', 986 + 472 * i + s * 99);
            for (let u = 0; u < span; u++) {
                for (let v = 0; v < height; v++) {
                    const rim = Math.min(u, v, span - 1 - u, height - 1 - v);
                    if (rim < 6) cut(rectangle(u, v, 1, 1), glaze(rim === 1 || rim === 4 ? 'rim' : 'outer')!);
                }
            }
            shards(6, span - 6, roll, piece => cut(piece, glaze(roll() < .35 ? 'accent' : 'trim')!));
        }
    }
}

export function trackWall(id: TrackWall, { bounds }: WallSubject): Wall {
    return {
        area: { x: bounds.x - 16, y: bounds.y - 8, width: bounds.width + 32, height: bounds.height + 25 },
        grid: 'square', pitch: 6, draw: (context: WallContext) => trackBand(id, context),
    };
}
