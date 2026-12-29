import { glassTile, rectangle, type PlaceTile, type Polygon } from '../../rendering/geometry.ts';
import { rosette, scroll } from '../bleecker.ts';
import { jointOverlap, type Wall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';
import { brickwork } from './brickwork.ts';
import { ceilingPanels } from './ceiling.ts';
import { shipPlaque } from './santa-maria.ts';
import { stoneTop } from './stone.ts';

// The survey describes fifteen feet between ships. Lay out each bay
// in 3-inch courses. The two-line casting sits lower than the glass,
// which interrupts the upper band just below the cornice.
// https://s-media.nyc.gov/agencies/lpc/lp/1096.pdf#page=8
// https://www.nytransitmuseum.org/wp-content/uploads/2025/11/Browse-File-St014-1-1536x1230-1-1200x961.webp
// https://images.cf.nycsubway.org/images/articles/subwaystations-2.jpg
export function gruebyWall(subject: WallSubject, cast: boolean): Wall {
    const { sign, bounds } = subject;
    const pitch = cast ? 7.5 : 4.5;
    const center = sign.x + sign.width / 2;
    const extent = Math.max(center - bounds.x, bounds.x + bounds.width - center) / pitch;
    const half = Math.max(30, Math.ceil(extent) + 9);
    const top = sign.y - (cast ? 13 : 6) * pitch;
    const base = stoneTop(subject, pitch, cast ? 3 : 7, 3);
    const y = cast ? sign.y - 2.75 * pitch : top;
    const radius = (cast ? extent + 7 : half + 5) * pitch;
    const wide = (half + 9) * pitch;
    return {
        area: { x: center - radius, width: 2 * radius, y, height: bounds.y + bounds.height - y + (cast ? 4 : 1) * pitch },
        platform: { x: center - wide, width: 2 * wide, y: top - 4 * pitch, height: base - top + 14 * pitch },
        pitch, grid: 'brick',
        draw(context) {
            const { crop, tile } = context;
            const left = (crop.x - center) / pitch, right = left + crop.width / pitch;
            const rows = Math.round((base - top) / pitch);
            const glass = glassTile(.25 * pitch, .068);
            function cut(offset: number): WallTile {
                return (shape, color, level, finish) => {
                    if (shape.every(([x]) => offset + x < left) || shape.every(([x]) => offset + x > right)) return;
                    tile(shape.map(([x, y]) => [center + (offset + x) * pitch, top + y * pitch]), color, level, finish ?? 'faience');
                };
            }
            if (crop.y < top) ceiling(context, top, pitch);
            const low = (crop.y - top) / pitch;
            for (let x = (2 * Math.floor((left + half) / (2 * half)) - 1) * half; x < right; x += 2 * half) {
                const span = cut(x);
                if (low <= 5) cornice(span, 2 * half);
                for (const row of [6, rows]) {
                    if (low < row + 1) band(span, 6, row, 2 * half - 12, 1, glass);
                }
            }
            for (let x = (2 * Math.floor((left - 7 + half) / (2 * half)) - 1) * half; x < right + 7; x += 2 * half) {
                if (x + 7 < left) continue;
                const pier = cut(x);
                frame(pier, rows, glass);
                if (low < 11.2) shipPlaque(pier);
            }
            if (crop.y + crop.height > base + pitch) brickBase(context, base + pitch, pitch);
        },
    };
}

const sage = '#838573', ochre = '#e6b871', red = '#c98161';
type Glass = ReturnType<typeof glassTile>;

function band(tile: WallTile, x: number, y: number, w: number, h: number, glass: Glass, color = sage) {
    const across = Math.round(4 * w), down = Math.round(4 * h);
    const face = { surface: 'smalti', glass } as const;
    for (let i = 0; i < across; i++) {
        for (let j = 0; j < down; j++) {
            tile(rectangle(x + i / 4, y + j / 4, .25, .25), color, 0, face);
        }
    }
}

// In the corners, two small red squares in ochre borders sit
// diagonally across a strip of white between the name and the pier.
function frame(tile: WallTile, rows: number, glass: Glass) {
    for (const side of [-1, 1]) {
        const half: WallTile = (shape, color, level, finish) =>
            tile(shape.map(([x, y]) => [side * x, y]), color, level, finish);
        for (const [x, y] of [[4, 6], [2, 10], [4, rows - 1], [2, rows - 3]]) {
            band(half, x, y, 2, 2, glass, ochre);
            band(half, x + .5, y + .5, 1, 1, glass, red);
        }
        band(half, 4, 8, 2, 1, glass);
        band(half, 4, rows - 2, 2, 1, glass);
        band(half, 4, 9, 1, rows - 11, glass);
        band(half, 0, 12, 4, rows - 15, glass);
        band(half, 0, rows - 3, 2, 4, glass);
        band(half, 2, rows - 1, 2, 2, glass);
        // The thin white return surrounds the inset green rectangle.
        half(rectangle(0, 12, 2.7, rows - 15), '#f1ead9', .22);
        band(half, 0, 12.64, 2, rows - 16.25, glass);
        band(half, 0, 13.14, 1.5, rows - 17.25, glass, '#d7c4a2');
    }
    band(tile, -2, 10, 4, 2, glass, ochre);
}

// The central urn sends out two stems. Each returning tendril wraps
// around a flower before the next casting begins.
// https://bostonvalley.com/wp-content/uploads/2014/12/Subway-Columbus-Circle02.jpg
function cornice(tile: WallTile, w: number) {
    const n = Math.round(w / 5);
    for (let i = 0; i < n; i++) {
        const x = i * w / n;
        for (const [y, h, color, depth] of [
            [0, .75, '#222c1d', .7], [.75, .24, '#4c6234', 1.42], [.99, .22, '#273520', .55],
            [1.21, 3.47, '#475837', .93], [4.68, .16, '#607146', 1.74], [4.84, .16, '#28371d', .97],
        ] as const) tile(rectangle(x, y, w / n, h), color, depth);
    }
    for (const side of [-1, 1]) {
        const part: WallTile = (shape, color, level) =>
            tile(shape.map(([x, y]) => [side < 0 ? x : w - x, y]), color, level);
        part(rectangle(4.08, 1.33, 2.14, 3.14), '#26331c', 1.14);
        part(rectangle(4.26, 1.43, 1.78, 2.96), '#425533', 1.48);
        part([[5.16, 1.49], [5.86, 2.19], [5.51, 2.32], [5.21, 3.72], [5.06, 3.72],
            [4.8, 2.32], [4.47, 2.19]], '#718352', 1.88);
        rosette((shape, color) => part(shape, color === 'rim' ? '#60753d' : '#8c9854', 2.04), 5.12, 3.66, .51, 6);
        for (const x of [8.32, w / 2]) {
            if (x === w / 2 && side > 0) continue;
            part(rectangle(x - 1.01, 1.41, 2.02, 3.04), '#364228', 1);
            part([[x - .75, 2.47], [x + .75, 2.47], [x + .15, 3.95], [x - .15, 3.95]], '#6c8046', 1.49);
            for (let i = -2; i <= 2; i++) {
                const u = x + i * .27;
                part([[u - .09, 2.61], [u + .1, 2.61], [x + .08 * i, 3.87]], '#445435', 1.73);
            }
            part(rectangle(x - .86, 2.29, 1.72, .23), '#819355', 1.95);
            part(rectangle(x - .32, 3.86, .64, .21), '#758753', 1.93);
            rosette((shape, color) => part(shape, color === 'rim' ? '#6d8047' : '#344026', 1.86), x, 1.99, .45, 5);
        }
        const count = Math.max(2, Math.round((w / 2 - 11.6) / 4.4));
        const step = (w / 2 - 11.16) / count;
        for (let i = 0; i < count; i++) {
            const x = 9.91 + (i + .5) * step;
            const shape: PlaceTile = (points, color) => part(points, color === 'rim' ? '#657947' : '#28391e', 1.91);
            const flip = i % 2 ? -1 : 1;
            scroll(shape, x, 2.89, 1.51, flip * Math.PI / 2, flip);
            rosette(shape, x, 2.89, .43, 5);
            const leaf = (points: Polygon) =>
                part(points.map(([u, v]) => [x + u * step, 2.89 + flip * v]), '#657448', 1.73);
            leaf([[0, 1.45], [.2, 1.28], [.33, .72], [.43, -.22], [.52, -.17], [.44, .32],
                [.34, .93], [.22, 1.41], [.08, 1.48]]);
            leaf([[.5, -.18], [.55, -.51], [.65, -.96], [.73, -1.31], [.8, -1.39], [.73, -1.09],
                [.64, -.53], [.55, .21], [.43, .38]]);
            leaf([[.12, 1.43], [.29, 1.09], [.33, .75], [.4, .59], [.57, .56], [.62, .92],
                [.56, 1.18], [.55, .86], [.43, 1.12], [.45, 1.35], [.36, 1.24], [.29, 1.47]]);
            leaf([[-.48, -.14], [-.48, -1.21], [-.39, -1.4], [-.31, -1.29], [-.13, -1.54],
                [-.21, -1.08], [-.28, -.92], [-.26, -.59], [-.38, -.89], [-.34, -1.13], [-.43, -.87]]);
            rosette(shape, x - step * .4, 2.9 - .24 * flip, .37, 6);
        }
    }
}

function ceiling(context: WallContext, top: number, p: number) {
    const { tile, crop, sign } = context;
    ceilingPanels(context, top, '#c2b08d', .38, (x, width) => {
        tile(rectangle(x, top - .53 * p, width, .53 * p + jointOverlap), '#534532', .6, 'plaster');
        tile(rectangle(x, top - .77 * p, width, .43 * p), '#e5d5ac', .93, 'plaster');
    });
    const start = sign.x + sign.width / 2;
    for (let i = Math.floor((crop.x - start) / p); start + i * p < crop.x + crop.width; i++) {
        const a = start + i * p;
        tile([[a, top - .77 * p], [a + p * .51, top - 1.16 * p], [a + p, top - .77 * p]], '#e3cfa7', .82);
    }
}

function brickBase(context: WallContext, top: number, p: number) {
    const { sign, tile, crop } = context;
    const center = sign.x + sign.width / 2;
    const width = 10 * p;
    brickwork(context, { x: center, y: top, width, height: p }, { color: '#b9a790', elevation: .54, rows: 2 });
    for (let i = Math.floor((crop.x - center) / width); center + i * width < crop.x + crop.width; i++) {
        tile(rectangle(center + i * width, top, width, .32 * p), '#d3c6ae', .83);
    }
    brickwork(context, { x: center, y: top + 2 * p, width: 4.18 * p, height: p }, { color: '#855130', elevation: .54 });
}
