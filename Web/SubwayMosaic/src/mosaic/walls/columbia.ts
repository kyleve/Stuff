import { rectangle, type PlaceTile } from '../../rendering/geometry.ts';
import { rosette, scroll } from '../bleecker.ts';
import { universityPlaque } from './university-seal.ts';
import { paintedWall, type Wall, type WallContext, type WallSubject, type WallTile } from './geometry.ts';
import { stoneTop } from './stone.ts';
import { tubeRail } from './tubes.ts';

const pitch = 4.5;
const blue = '#396594';

// Each of the two walls has a blue band running out from the tablet.
// By the exit it runs to the edge of the wall, while between the
// reliefs it steps down twice to frame the bed of white subway tile.
// https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_IRT_002.JPG
// https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_Mosaic_Tile.jpg
export function columbiaWall(id: 'columbia' | 'columbiaExit', subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const center = sign.x + sign.width / 2;
    const half = Math.max(center - bounds.x, bounds.x + bounds.width - center);
    const radius = pitch * (.5 + Math.ceil((half + 48) / pitch));
    const exit = id === 'columbiaExit';
    const sill = stoneTop(subject, pitch, exit ? 4 : 14, 1);
    const ceiling = sign.y - (exit ? 1 : 6) * pitch;
    const top = sign.y - pitch;
    const bottom = bounds.y + bounds.height;
    return {
        area: { x: bounds.x - 9, y: top, width: bounds.width + 18, height: bottom - top + (exit ? 4.5 : 12) },
        platform: exit ? undefined : {
            x: center - radius - 45, width: 2 * radius + 90,
            y: ceiling - 24, height: sill - ceiling + 54,
        },
        pitch, grid: 'brick',
        draw(context) {
            const { crop, tile } = context;
            if (crop.y < ceiling) {
                tile(rectangle(crop.x - 1, crop.y - 1, crop.width + 2, ceiling - crop.y + 1),
                    exit ? '#b4a17d' : '#766e5a', .43, paintedWall);
            }
            const end = crop.x + crop.width;
            if (exit) {
                for (let i = Math.floor((crop.x - sign.x) / pitch); sign.x + i * pitch < end; i++) {
                    tile(rectangle(sign.x + i * pitch, sign.y, pitch, pitch), blue, 0, 'satin');
                }
            } else {
                const start = center - radius;
                for (let i = Math.floor((crop.x - start) / (2 * radius)); start + 2 * i * radius < end; i++) {
                    bay(context, start + 2 * i * radius, 2 * radius, ceiling, sill);
                }
                for (let i = Math.floor((crop.x - start + radius) / (2 * radius)); center + 2 * (i - 1) * radius < end; i++) {
                    const x = start + 2 * i * radius;
                    if (x + 10 * pitch > crop.x && x - 10 * pitch < end) plaque(context, x, ceiling, i % 2 === 0);
                }
                tubeRail(context, pitch, false);
            }
            wainscot(context, exit ? sill : sill + 2 * pitch);
        },
    };
}

// The blue squares are the height of a running-bond course.
function bay({ crop, sign, tile }: WallContext, x: number, width: number, top: number, bottom: number) {
    const count = Math.round(width / pitch), rows = Math.round((bottom - sign.y) / pitch);
    function blueTile(i: number, j: number) {
        const left = x + i * pitch;
        if (left > crop.x + crop.width || left + pitch < crop.x) return;
        tile(rectangle(left, sign.y + j * pitch, pitch, pitch), blue, 0, 'satin');
    }
    for (let i = 0; i < count; i++) {
        if (i >= 9 && i < count - 9) blueTile(i, 0);
        blueTile(i, rows);
    }
    for (const mirror of [false, true]) {
        const col = (i: number) => mirror ? count - 1 - i : i;
        for (const [i, j] of [[9, 1], [9, 2], [9, 3], [8, 3], [7, 3]]) blueTile(col(i), j);
        for (let i = 0; i < 6; i++) blueTile(col(i), 6);
        for (let j = 4; j < rows; j++) {
            blueTile(col(7), j);
            if (j > 6) blueTile(col(5), j);
        }
    }
    if (crop.y > sign.y - pitch) return;
    for (let i = 0; i < count; i += 2) {
        const left = x + i * pitch;
        if (left > crop.x + crop.width || left + 2 * pitch < crop.x) continue;
        const span = Math.min(2, count - i) * pitch;
        tile(rectangle(left, top, span, 5 * pitch), '#5b6b66', .8);
        key((shape, color, d) => tile(shape.map(([a, b]) => [left + a * pitch, top + b * pitch]), color, d), span / pitch);
    }
}

function wainscot({ sign, tile, crop }: WallContext, top: number) {
    for (let row = 0; top + row * pitch < crop.y + crop.height; row++) {
        const w = row < 2 ? 45 : 17.6;
        const start = sign.x + (row % 2) * w / 2;
        for (let i = Math.floor((crop.x - start) / w); start + i * w < crop.x + crop.width; i++) {
            tile(rectangle(start + i * w, top + row * pitch, w, pitch), '#b9874e', .57);
        }
    }
}

function plaque({ tile, badge }: WallContext, x: number, top: number, number: boolean) {
    const cut: WallTile = (shape, color, level) =>
        tile(shape.map(([u, v]) => [x + u * pitch, top + v * pitch]), color, level);
    cut(rectangle(-6, 0, 12, 12), '#70817f', 1);
    universityPlaque(cut, number ? badge || '116' : undefined);
    for (const side of [-1, 1]) {
        const part: WallTile = (shape, color, level) => cut(shape.map(([a, b]) => [a * side, b]), color, level);
        part(rectangle(4, .04, 2, 1.98), '#758382', 1.18);
        for (const y of [1, 8.42]) {
            rosette((shape, color) => part(shape, color === 'rim' ? '#506465' : '#a2906b', 1.7), 5, y, .87, 8);
        }
        for (let i = 0; i < 2; i++) {
            key((shape, color, d) => part(shape.map(([u, v]) => [4 + v, 2 + i * 2.69 + u]), color, d), 2.69);
        }
        key((shape, color, d) => part(shape.map(([u, v]) => [u, 7.4 + v]), color, d), 4);
        part(rectangle(0, 9.53, 5.9, 2.43), '#465968', 1);
        for (const [u, turn] of [[2.59, -1], [5.12, 1]]) {
            const leaf: PlaceTile = shape => part(shape, '#e1b658', 1.82);
            scroll(leaf, u, 10.42, .86, turn * 1.52, turn);
            part([[u - .75 * turn, 10.3], [u - .19 * turn, 10.78], [3.94, 11.75], [3.89, 11.02]],
                '#c89840', 1.72);
        }
        part(rectangle(6, 2, 2.07, 5.47), '#667575', 1);
        part(rectangle(6.27, 2.36, 1.53, 4.76), '#282e2b', 1.17);
        for (const y of [3.51, 4.42, 5.31, 6.18]) {
            part([[6.31, y - .21], [7.05, y], [7.75, y - .21], [7.42, y + .37], [6.7, y + .37]], '#63747a', 1.85);
        }
        part(rectangle(6.85, 3.18, .39, 3.75), '#456079', 1.99);
        part(rectangle(6.43, 2.61, 1.24, .43), '#c09941', 2);
        rosette((shape, color) => part(shape, color === 'rim' ? '#b59955' : '#e5c278', 1.86), 10, 3.56, .79, 8);
    }
    cut(rectangle(-1.24, 9.44, 2.48, 2.56), '#8c8a72', 1.61);
    cut(rectangle(-1.04, 9.62, 2.08, 2.17), '#7a8281', 1.74);
}

// Each turn in the Greek key encloses a blue four-petal rosette.
function key(tile: WallTile, width: number) {
    tile(rectangle(0, 0, width, 2), '#617576', 1.06);
    const path = [[0, 1.42], [.17, 1.42], [.17, .08], [.89, .08], [.89, 1.42], [1, 1.42],
        [1, 1.76], [.76, 1.76], [.76, .43], [.29, .43], [.29, 1.79], [0, 1.79]];
    tile(path.map(([a, b]) => [a * width, b]), '#93a09b', 1.56);
    rosette((shape, color) => tile(shape, color === 'rim' ? '#30465c' : '#587798', 1.73), .53 * width, 1.09, .52, 4);
}
