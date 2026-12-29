import { glassTile, random, rectangle, type Point } from '../../rendering/geometry.ts';
import { glassBed, type Wall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';
import { ceilingPanels } from './ceiling.ts';

// The Broadway name interrupts the band. On the Manhattan Bridge
// branch two rows of square tile separate the band and the tablet.
// https://commons.wikimedia.org/wiki/File:NYC,_Canal_St.jpg
// https://www.nycsubway.org/perl/show?1662
const pitch = 9;
const unit = pitch / 7;
const rows = 21;
const columns = 210;
const span = columns * unit;
const gold = '#e9bc5f', clay = '#9d4937';
const glass = { surface: 'smalti', glass: glassTile(unit, .072) } as const;

export function canalWall(id: 'canal' | 'canalBridge', { sign, bounds }: WallSubject): Wall {
    const bridge = id === 'canalBridge';
    const top = sign.y - (bridge ? 5 : 2) * pitch;
    const bottom = bounds.y + bounds.height + (bridge ? 1 : 3) * pitch;
    return {
        grid: 'square', pitch,
        area: { x: bounds.x - 3 * pitch, width: bounds.width + 6 * pitch, y: top, height: bottom - top },
        draw: context => install(bridge, context),
    };
}

function install(bridge: boolean, context: WallContext) {
    const { sign, bounds, tile, crop } = context;
    const right = crop.x + crop.width;
    const bottom = crop.y + crop.height;
    const band = sign.y - (bridge ? 5 * pitch : 0);
    const ceiling = band - 3 * pitch;
    ceilingPanels(context, ceiling, '#b7ad9d', .28);
    if (band + 3 * pitch > crop.y && band < bottom) {
        const start = bridge ? sign.x + (sign.width - span) / 2 : sign.x;
        // A short name still gets a complete return on each side.
        // Extend both halves outwards from the ends of the tablet.
        const draw = (left: number, n: number) => {
            const put: WallTile = (shape, color) => {
                const cut = shape.map(([x, y]): Point => [left + unit * x, band + unit * y]);
                if (cut.every(([x]) => x < crop.x) || cut.every(([x]) => x > right)) return;
                tile(cut, color, 0, glass);
            };
            glassBed(context, left, band, span, rows * unit);
            frieze(put, n);
        };
        if (bridge) {
            for (let i = Math.floor((crop.x - start) / span); start + i * span < right; i++) draw(start + i * span, i);
        } else {
            for (let i = 0; sign.x - i * span > crop.x; i++) draw(sign.x - (i + 1) * span, -i - 1);
            for (let i = 0; sign.x + sign.width + i * span < right; i++) draw(sign.x + sign.width + i * span, i);
        }
    }
    const min = Math.max(sign.y + sign.height + (bridge ? 6 : 7) * pitch, bounds.y + bounds.height + pitch);
    const base = Math.ceil((min - sign.y) / pitch) * pitch + sign.y;
    for (let y = base; y < bottom; y += pitch) {
        for (let i = Math.floor((crop.x - sign.x) / pitch); sign.x + i * pitch < right; i++) {
            tile(rectangle(sign.x + i * pitch, y, pitch, pitch), bridge ? '#214452' : '#723330');
        }
    }
}

// The step opens into the pair of interlocking diamonds. Short
// gold keys further along the band reverse at the center of the bay.
// https://www.nycsubway.org/perl/show?1660
function frieze(tile: WallTile, panel: number) {
    const roll = random(937 + panel * 19);
    const navy = ['#231e38', '#141429', '#35497d', '#415d86', '#2e356d', '#3c4978'];
    const aqua = ['#83a8a1', '#799d91', '#abc1af', '#658879', '#80aea6', '#95bcad'];
    const red = ['#762833', '#8d3f3f', '#9c5455', '#5c2636'];
    const center = columns / 2;
    const breaks = [1, 4, 5, center - 14, center - 13, center + 13, center + 14, columns - 5, columns - 4, columns - 1, columns];
    const pick = (colors: string[]) => colors[Math.floor(roll() * colors.length)];
    for (let y = 0; y < rows; y++) {
        const dy = Math.min(y, rows - 1 - y);
        for (let x = 0; x < columns;) {
            const dx = Math.min(x, columns - x - 1);
            const seam = Math.abs(x - center + .5);
            const step = seam < 14;
            const border = dx < 4 || (!step && dy < 4);
            const trim = dx === 4 || dy === (step ? 1 : 4) || (seam === 13.5 && dy < 5);
            const color = !dy || !dx ? pick(red) : trim ? gold : border ? pick(navy) : pick(aqua);
            const count = x === 0 && y % 2 ? 1 : 1.29 + .65 * roll();
            const limit = breaks.find(end => end > x)!;
            const end = x + count + .59 > limit ? limit : x + count;
            tile(rectangle(x, y, end - x, 1), color);
            x = end;
        }
    }
    for (const s of [-1, 1]) {
        const apply: WallTile = (shape, color) => tile(shape.map(([x, y]) => [center + s * x, y + rows / 2]), color);
        for (const start of [35, 73]) {
            for (let y = -5; y <= 5; y++) {
                for (let i = 0; i < 10; i++) {
                    if (i === 0 || i === 9 || (!y && i <= 6) || (Math.abs(y) === 3 && i >= 3)) {
                        apply(rectangle(start + i, y - .5, 1, 1), gold);
                    }
                }
            }
        }
        for (const start of [17, 26]) {
            for (let y = -2; y <= 2; y++) {
                for (let x = 0; x < 5; x++) {
                    if (x === 0 || y === 2 || (y === -2 && x < 4) || (x === 4 && y <= 0) || (!y && x > 1)) {
                        apply(rectangle(start + x, y - .5, 1, 1), clay);
                    }
                }
            }
        }
        for (let i = -4; i <= 4; i++) {
            for (let j = -4; j <= 4; j++) {
                if (Math.abs(i) < 4 && Math.abs(j) < 4) continue;
                const x = 3.64 + (i + j) * .764, y = (i - j) * .764;
                apply([[x, y - .764], [x + .764, y], [x, y + .764], [x - .764, y]], gold);
            }
        }
        for (const [x, y] of [[3.64, 0], [10.54, 0], [3.64, 6.87], [3.64, -6.87]]) {
            apply([[x, y - 1.43], [x + 1.43, y], [x, y + 1.43], [x - 1.43, y]], x === 3.64 && !y ? '#233451' : clay);
        }
    }
}
