import { random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { placeLine, typeset } from '../lines.ts';
import { canarsieWalls, type CanarsieWall } from './canarsie-catalog.ts';
import type { WallContext, WallSubject, WallTile } from './geometry.ts';

type Glazes = typeof canarsieWalls[CanarsieWall];
const ivory = '#eee2c6';
const pitch = 7;
const height = 24, span = 74;
const unit = 4 * pitch / height;

// The white capitals and the contour course around them are cut into
// the same glass as the hexagon. Its fine rim follows both sloping edges.
function monogram(text: string, tile: WallTile, glass: () => string) {
    const line = typeset(text, 'dual');
    const scale = Math.min(.75, 14 / line.width);
    for (let col = -9; col < 9; col++) {
        const top = (x: number) => 1 + Math.abs(x) / 3;
        const a = top(col), b = top(col + 1);
        for (const sign of [-1, 1]) {
            const edge = (y: number) => sign > 0 ? y : height - y;
            const strip = (l: number, r: number, u: number, v: number, color: string) =>
                tile([[col, edge(l)], [col + 1, edge(r)], [col + 1, edge(v)], [col, edge(u)]], color);
            strip(a, b, a + .43, b + .43, ivory);
            const start = Math.max(a, b) + .43;
            for (let row = Math.floor(start); row < height / 2; row++) {
                const left = Math.max(row, a + .43), right = Math.max(row, b + .43);
                strip(left, right, row + 1, row + 1, col === -9 || col === 8 ? ivory : glass());
            }
        }
    }
    placeLine(line, 0, height / 2, scale, (piece, material) => tile(piece, material === 'letter' ? ivory : glass()));
}

// Pack large porcelain pieces between the narrow courses of glass. Split
// corners along either diagonal and let joints stop at the next large cut.
function shards(tile: WallTile, start: number, end: number, roll: () => number, pick: () => string) {
    const cols = Math.round((end - start) / 2.5), width = (end - start) / cols;
    const depth = new Array<number>(cols).fill(0);
    for (let row = 0; row < 5; row++) {
        for (let col = 0; col < cols; col++) {
            if (depth[col] > row) continue;
            const across = depth[col + 1] === row && roll() < .7 ? 2 : 1;
            const down = row < 4 && roll() < .57 ? 2 : 1;
            depth.fill(row + down, col, col + across);
            const corners = rectangle(start + width * col, 6 + 2.4 * row, width * across, 2.4 * down);
            if (roll() < .29) {
                const [a, b, c, d] = roll() < .5 ? corners : [...corners.slice(1), corners[0]];
                tile([a, b, c], pick());
                tile([a, c, d], pick());
            } else tile(corners, pick());
        }
    }
}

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
    shards(tile, first, last, roll, () => pick(glass));
    if (index % 3 === 0) monogram(badge, tile, () => pick(body));
}

function band(id: CanarsieWall, { crop, sign, badge, tile, area, bounds }: WallContext) {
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
        tile(rectangle(x, y, pitch, pitch), glazes.base);
        tile(rectangle(x, y + pitch, pitch, 2 * pitch), '#53504f');
        for (let row = y + 3 * pitch; row < bottom; row += 5 * pitch) {
            tile(rectangle(x, row, pitch, 5 * pitch), '#6c655d');
        }
    }
}

export function canarsieWall(id: CanarsieWall, { sign, bounds }: WallSubject) {
    const y = sign.y - 5 * pitch;
    return {
        area: { x: bounds.x - 2 * pitch, y, width: bounds.width + 4 * pitch, height: bounds.y + bounds.height + 2 * pitch - y },
        square: true, pitch, draw: (context: WallContext) => band(id, context),
    };
}
