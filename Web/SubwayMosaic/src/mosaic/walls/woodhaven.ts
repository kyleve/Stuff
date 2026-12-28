import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { passagePitch as pitch, type WallContext } from './geometry.ts';

// Half a white course frames the opening. At each corner a diagonal
// joint joins the horizontal strip to the cut edge of a vertical one.
// https://commons.wikimedia.org/wiki/File:60th_Avenue_92nd_Street_Directional_Mosaic.jpg
function surround({ sign, white, tile }: WallContext) {
    const { x, y, width, height } = sign;
    const rim = pitch / 2;
    const cols = Math.max(1, Math.round(width / pitch));
    for (const side of [-1, 1]) {
        const v = y + (side === 1 ? height : 0);
        const u = x + (side === 1 ? width : 0);
        for (let i = 0; i < cols; i++) {
            const a = x + i * width / cols, b = x + (i + 1) * width / cols;
            tile([[a, v], [b, v], [b + (i === cols - 1 ? rim : 0), v + side * rim],
                [a - (i ? 0 : rim), v + side * rim]], white);
        }
        const rows = Math.max(1, Math.round(height / pitch));
        for (let i = 0; i < rows; i++) {
            const a = y + i * height / rows, b = y + (i + 1) * height / rows;
            tile([[u, a], [u, b], [u + side * rim, b + (i === rows - 1 ? rim : 0)],
                [u + side * rim, a - (i ? 0 : rim)]], white);
        }
    }
}

// The covered patch appears in all three views. Keep it on the wall
// and below the lowest exit even if the user adds a direction strip.
// https://forgotten-ny.com/2024/03/ind-directional-sign/
// https://www.flickr.com/photos/paul_lowry/54163796303/
function patch({ sign, bounds, tile }: WallContext) {
    const left = sign.x + .696 * sign.width - 1.38 * pitch;
    const top = bounds.y + bounds.height + .22 * pitch;
    const cover = (points: Polygon, color: string, depth: number) =>
        tile(points.map(([x, y]) => [left + x * pitch, top + y * pitch]), color, depth, 'plaster');
    cover(rectangle(.08, .05, 2.57, 1.35), '#2b2928', .27);
    cover([[.85, 0], [1.29, -.04], [1.27, 1.68], [.85, 1.69]], '#494846', .35);
    cover([[1.48, .01], [1.83, -.02], [1.93, 1.63], [1.49, 1.71]], '#383736', .4);
    const strips = ['#55524e', '#44403f', '#514e49', '#56534f', '#53504f'];
    for (const [i, color] of strips.entries()) {
        const y = .26 * i + .05;
        const x = .08 - .05 * (i % 3), end = 2.8 - .045 * ((i + 1) % 3);
        const depth = .45 + .09 * i;
        cover([[x, y], [end, y + .04], [end + .025, y + .22], [end, y + .46],
            [1.8, y + .42], [.9, y + .48], [x - .03, y + .41]], color, depth);
        cover([[x, y + .03], [end, y + .04], [end, y + .07], [1, y + .075]], '#423e3e', depth + .05);
    }
    cover([[.1, 1.33], [1.03, 1.09], [1.72, 1.06], [2.44, 1.34], [1.68, 1.19], [1, 1.21]], '#3f3d3c', .94);
    cover([[.18, 1.27], [.96, 1.04], [1.78, 1.07], [1.06, 1.095]], '#75716d', .99);
}

export function woodhaven(context: WallContext) {
    const { sign, crop, overhang } = context;
    surround(context);
    patch(context);
    const points = (shape: Point[], color: string, depth: number) =>
        overhang(shape.map(([x, y]) => [sign.x + x * pitch, sign.y + y * pitch]), color, depth, 3.9 * pitch);
    // The staircase rises toward the center of the landing. Run each
    // flat section to the next beam joint when a crop reveals more wall.
    const first = Math.floor((crop.x - sign.x) / (10 * pitch));
    const stop = Math.ceil((crop.x + crop.width - sign.x) / (10 * pitch));
    for (let i = first; i < stop; i++) {
        for (let row = 0; row === 0 || sign.y - (4.86 + 4 * row) * pitch > crop.y; row++) {
            points(rectangle(i * 10, -8.86 - 4 * row, 10, 4), '#806e54', -.13);
        }
        if (i < 0) points(rectangle(i * 10, -5, 10, 4.63), '#92826a', .67);
    }
    points([[4.5, -4.98], [11.62, -4.98], [11.48, -2.16], [9.27, -2.13], [4.5, -3.34]], '#8f7d61', .32);
    points([[4.5, -4.98], [11.49, -4.98], [11.44, -2.36], [4.5, -3.65]], '#a49375', .48);
    points([[0, -5], [12.2, -5], [1.31, -.34], [0, -.34]], '#746249', .53);
    points([[0, -5], [11.83, -5], [1.04, -.43], [0, -.43]], '#aa9b82', .7);
    points([[-8, -5], [8.1, -5], [-2, -.76], [-8, -.76]], '#97876e', .85);
    points([[-8, -5], [6.76, -5], [-3.32, -.76], [-8, -.76]], '#685840', 1.07);
}
