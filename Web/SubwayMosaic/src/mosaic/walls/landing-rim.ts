import { passagePitch as pitch, type WallContext } from './geometry.ts';

// A diagonal joint joins the horizontal and vertical strips at each corner.
// https://commons.wikimedia.org/wiki/File:60th_Avenue_92nd_Street_Directional_Mosaic.jpg
export function miteredRim({ sign, tile }: WallContext, rim: number, color: string) {
    const { x, y, width, height } = sign;
    const cols = Math.max(1, Math.round(width / pitch));
    for (const side of [-1, 1]) {
        const v = y + (side === 1 ? height : 0);
        const u = x + (side === 1 ? width : 0);
        for (let i = 0; i < cols; i++) {
            const a = x + i * width / cols, b = x + (i + 1) * width / cols;
            tile([[a, v], [b, v], [b + (i === cols - 1 ? rim : 0), v + side * rim],
                [a - (i ? 0 : rim), v + side * rim]], color);
        }
        const rows = Math.max(1, Math.round(height / pitch));
        for (let i = 0; i < rows; i++) {
            const a = y + i * height / rows, b = y + (i + 1) * height / rows;
            tile([[u, a], [u, b], [u + side * rim, b + (i === rows - 1 ? rim : 0)],
                [u + side * rim, a - (i ? 0 : rim)]], color);
        }
    }
}
