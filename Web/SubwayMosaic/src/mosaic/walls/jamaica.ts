import { rectangle, type Point } from '../../rendering/geometry.ts';
import { indSquare as pitch } from '../ind-tablet.ts';
import { wallTile, type Wall, type WallContext, type WallSubject } from './geometry.ts';

const grid = { grid: 'upright', pitch } as const;
const row = wallTile(grid).height;

export function jamaica({ sign, bounds }: WallSubject): Wall {
    const y = sign.y - 4 * row;
    const cx = sign.x + sign.width / 2;
    const x = Math.min(bounds.x, cx - 9 * pitch);
    const right = Math.max(bounds.x + bounds.width, cx + 9 * pitch);
    const area = { x, y, width: right - x, height: bounds.y + bounds.height + row - y };
    return { area, ...grid, draw: ribbons };
}

// Keep the crossing fixed to the plaque as a wallpaper reveals more bays.
// https://forgotten-ny.com/wp-content/gallery/179/P1310424.jpg
function ribbons({ sign, crop, tile }: WallContext) {
    const cx = sign.x + sign.width / 2;
    const span = Math.max(cx - crop.x, crop.x + crop.width - cx) / pitch;
    const top = sign.y + Math.floor((crop.y - sign.y) / row) * row;
    for (const side of [-1, 1]) {
        const offset = Math.max(6, Math.ceil(sign.width / (2 * pitch)) + 2);
        for (let i = offset; i < span + 1; i += 12) {
            const x = cx + (side * i - .8) * pitch;
            for (let y = top; y < crop.y + crop.height; y += row) {
                tile(rectangle(x, y, 1.6 * pitch, row), '#4a5360', .3);
            }
        }
    }
    // Measured from the white courses above and below the sign.
    const rise = 3.5 * row;
    const orange = '#d5500b', blue = '#114c84';
    function panel(color: string, ...points: Point[]) {
        tile(points.map(([x, y]) => [cx + x * pitch, sign.y + y * rise / 3]), color, .6);
    }
    // The buff infill occupies only the space between the two
    // strips. The white grid continues below the higher stretch.
    panel('#c2b083', [-3, -3], [5.5, -3], [5.5, -.3], [2, -.9], [-2, -.9]);
    panel('#c2b083', [5.5, -3], [8, -3], [14, -2.2], [14, 0], [5.5, 0]);
    // The two strips drop by one course. Blue passes behind orange
    // above the plaque, then crosses in front of it in the next bay.
    for (let x = -6; x > -span; x -= 12) {
        panel(orange, [x - 12, -3], [x, -3], [x, -2.1], [x - 12, -2.1]);
        panel(blue, [x - 12, -2.1], [x, -2.1], [x, -.9], [x - 12, -.9]);
    }
    const right = 17.5;
    for (let x = right; x < span; x += 12) {
        panel(orange, [x, -2.2], [x + 12, -2.2], [x + 12, -1.2], [x, -1.2]);
        panel(blue, [x, -1.2], [x + 12, -1.2], [x + 12, 0], [x, 0]);
    }
    panel(blue, [-6, -2.1], [-2, -2.1], [2, -3], [5.5, -3], [5.5, -1.8], [3, -1.8], [-1, -.9], [-6, -.9]);
    panel(orange, [-6, -3], [-2, -3], [4, -1.05], [5.5, -1.05], [5.5, 0], [3.5, 0], [-2.5, -2.1], [-6, -2.1]);
    panel(orange, [5.5, -1.05], [8, -1.05], [14, -2.2], [right, -2.2], [right, -1.2], [15, -1.2], [9, 0], [5.5, 0]);
    panel(blue, [5.5, -3], [8, -3], [13, -1.2], [right, -1.2], [right, 0], [12, 0], [7, -1.8], [5.5, -1.8]);
}
