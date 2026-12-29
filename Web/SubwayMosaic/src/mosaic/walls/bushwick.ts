import { rectangle, type Point } from '../../rendering/geometry.ts';
import { pierLine } from '../pier-letters.ts';
import type { Wall, WallContext, WallSubject, WallTile } from './geometry.ts';

// Between the tracks and the platform wall. In the photograph the near
// pier is four porcelain squares wide. Everything behind it is measured
// from its edges, so even a very wide crop keeps the same vanishing point.
// https://commons.wikimedia.org/wiki/File:Bushwick-Aberdeen_Mosaic_Pillar-3.JPG
function platform(side: number, extent: number, top: number, bottom: number, tile: WallTile, text: string, line2?: string) {
    const block = (x: number, y: number, w: number, h: number, color: string) => tile(rectangle(x, y, w, h), color);
    for (let i = 0; i < extent; i++) {
        for (let j = top; j < bottom; j += 1) {
            const ceiling = j < 0;
            const color = side < 0 ? ceiling ? '#211d17' : '#0e0c0c' : ceiling ? '#645337' : '#574532';
            block(i, j, 1, 1, color);
        }
    }
    if (side < 0) {
        for (let x = 0; x < extent; x += 2.6) {
            // Opposite platform, fluorescent fittings and stair landing.
            block(x, .41, 2.6, 1.38, '#ad9266');
            block(x, 1.66, 2.6, .1, '#d49624');
            block(x, .36, 2.6, .1, '#080904');
            block(x + .08, .41, 1.3, .063, '#fffee6');
            block(x + .45, .62, .92, .89, '#43301d');
            for (let i = 0; i < 6; i++) block(x + .45, .97 + i * .09, .92, .03, '#bd9f6e');
            for (const y of [-1.48, -.84, -.23, .23, 2.45, 2.8]) {
                block(x, y, 2.6, .13, '#0e0a07');
                block(x, y + .13, 2.6, .03, '#84745d');
            }
            for (const u of [x + .55, x + 1.9]) {
                block(u, -.12, .38, 3.3, '#110f0e');
                block(u, -.12, .08, 3.3, '#312b23');
                block(u - .06, -.16, .5, .15, '#080904');
            }
        }
        return;
    }

    // The lines on the platform side converge along the track. Each bay
    // reveals a little more tile, frieze and dark skirting near the camera.
    const scale = (x: number) => .28 + x * .55;
    const project = ([x, y]: Point): Point => [x, .9 + (y - .6) * scale(x)];
    const strip = (x: number, end: number, y: number, h: number, color: string) =>
        tile(rectangle(x, y, end - x, h).map(project), color);
    for (let x = 0; x < extent; ) {
        const end = x + scale(x) * .21;
        for (let row = 0; row < 14; row++) strip(x, end, -.84 + .188 * row, .188, '#d5c5a1');
        strip(x, end, 1.73, .17, '#835a2a');
        strip(x, end, 1.9, .27, '#3b3129');
        strip(x, end, -.88, .27, '#503727');
        strip(x, end, -.82, .16, '#b48650');
        strip(x, end, -.51, .045, '#fffdcf');
        x = end;
    }
    for (let x = .65; x < extent; x = x * 1.7 + .7) {
        const w = scale(x);
        strip(x, x + w, -2.66, 1.68, '#3a3022');
        strip(x, x + w * .94, -2.66, 1.58, '#685137');
    }
    if (extent > .84) {
        // The name repeats across the platform at a much smaller scale.
        strip(.84, 2.47, -.18, .7, '#926739');
        strip(.91, 2.4, -.13, .6, '#553527');
        const lines = [text, line2].filter(Boolean).map(name => pierLine(name!));
        const step = Math.min(.048, 1.26 / Math.max(...lines.map(line => line.width)));
        lines.forEach((line, i) => line.draw(1.655, .17 + .14 * (2 * i + 1 - lines.length) - 2.5 * step, step,
            shape => tile(shape.map(project), '#f1d6a4')));
    }
}

// White return along one edge, galvanized angle along the other.
export function pierWall({ bounds, sign }: WallSubject): Wall {
    const columns = Math.max(4, Math.round(sign.width / 20));
    const pitch = sign.width / columns;
    const margin = pitch * .66;
    return {
        grid: 'square', pitch,
        area: { x: bounds.x - margin, y: bounds.y - margin, width: bounds.width + 2 * margin, height: bounds.height + 2 * margin },
        draw({ crop, tile, white, text, line2 }: WallContext) {
            const mid = sign.y + sign.height / 2;
            const top = Math.floor((crop.y - mid) / pitch), bottom = Math.ceil((crop.y + crop.height - mid) / pitch);
            for (const side of [-1, 1]) {
                const edge = side < 0 ? sign.x : sign.x + sign.width;
                const end = side < 0 ? crop.x : crop.x + crop.width;
                const point = ([x, y]: Point): Point => [edge + side * x * pitch, mid + y * pitch];
                platform(side, Math.abs(end - edge) / pitch, top, bottom, (shape, color) => tile(shape.map(point), color), text, line2);
            }
            const right = sign.x + sign.width;
            // Fixed lengths keep the steel's grain independent of the crop.
            for (let row = Math.floor(top / 12); row * 12 < bottom; row++) {
                for (const [x, width, color] of [[0, .67, '#657473'], [.03, .46, '#88948f'],
                    [.07, .043, '#c8ccbe'], [.55, .08, '#525e5c']] as const) {
                    tile(rectangle(right + x * pitch, mid + row * 12 * pitch, width * pitch, 12 * pitch), color, 1.15);
                }
            }
            for (let row = top; row < bottom; row++) {
                tile(rectangle(sign.x - .29 * pitch, mid + row * pitch, .29 * pitch, pitch), white, 1);
            }
            for (const side of [-1, 1]) {
                const lip = side < 0 ? sign.y : sign.y + sign.height;
                const limit = side < 0 ? crop.y : crop.y + crop.height;
                for (let y = lip; side * (limit - y) > 0; y += side * pitch) {
                    for (let col = 0; col < columns; col++) {
                        tile(rectangle(sign.x + pitch * col, y, pitch, side * pitch), white, 1);
                    }
                }
            }
        },
    };
}
