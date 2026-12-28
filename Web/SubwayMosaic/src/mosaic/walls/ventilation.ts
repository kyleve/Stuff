import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { paintedWall, indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { stoneBase } from './stone.ts';

// An arched grille spans eleven white squares. Center the nearest
// opening on the tablet, leaving one uninterrupted course below it.
// https://www.nycsubway.org/perl/show?95086
// https://commons.wikimedia.org/wiki/File:163rd_Street_Amsterdam_Avenue_Mosaic_Tile.jpg
export function ventilation({ sign, bounds }: WallSubject): Wall {
    const y = sign.y - 5.5 * pitch;
    const area = {
        x: bounds.x - pitch, y, width: bounds.width + 2 * pitch,
        height: bounds.y + bounds.height - y + pitch,
    };
    return {
        area, pitch, grid: 'square', draw(context) {
            const center = sign.x + (Math.floor(sign.width / pitch / 2) + .5) * pitch;
            const { crop, tile } = context;
            const ceiling = sign.y - 11 * pitch;
            // Keep the lower edge of the plaster aligned with the
            // grilles, even when the crop reveals more of the vault.
            const bay = 14 * pitch;
            const first = Math.floor((crop.x - center) / bay + .5);
            for (let i = first; center + (i - .5) * bay < crop.x + crop.width; i++) {
                const x = center + i * bay;
                for (let v = ceiling; v > crop.y; v -= bay) {
                    tile(rectangle(x - bay / 2, v - bay, bay, bay), '#847970', .6, paintedWall);
                }
                grille(context, x);
            }
            stoneBase(context, pitch);
        },
    };
}

function grille({ tile, sign, crop }: WallContext, center: number) {
    if (center + 5.5 * pitch < crop.x || center - 5.5 * pitch > crop.x + crop.width) return;
    // Set the fretwork out on a rectangular bench, then lift the top
    // toward the crown of the vault. The bottom rail stays horizontal.
    function point(x: number, y: number): Point {
        const rise = 1.38 * (1 - (x / 5.5) ** 2) * y / 10;
        return [center + x * pitch, sign.y - (y + 1 + rise) * pitch];
    }
    function iron(shape: Polygon, color: string, depth: number) {
        const points = shape.map(([x, y]) => point(x, y));
        if (points.every(([, y]) => y < crop.y)) return;
        tile(points, color, depth, 'bronze');
    }
    function frame(w: number, bottom: number, top: number, color: string, depth: number) {
        const crown = Array.from({ length: 25 }, (_, i): Point => [w - w * i / 12, top]);
        iron([[-w, bottom], [w, bottom], ...crown], color, depth);
    }
    frame(5.5, 0, 10, '#151416', .1);
    frame(5.36, .13, 9.88, '#07070a', .22);
    frame(5.02, .54, 9.56, '#393637', .45);
    frame(4.9, .68, 9.43, '#0a090c', .46);
    function bar(x: number, y: number, u: number, v: number, w = .09) {
        const scale = .5 * w / Math.hypot(u - x, v - y);
        const sx = (v - y) * scale, sy = (x - u) * scale;
        iron([[x + sx, y + sy], [x - sx, y - sy], [u - sx, v - sy], [u + sx, v + sy]], '#2a292b', .69);
    }
    // The triangles return along the top, below the arch. Pairs of
    // verticals descend through small square links to the center plate.
    for (const side of [-1, 1]) {
        for (const y of [.67, 8.9]) {
            for (let i = 0; i < 6; i++) {
                const x = side * i * .82;
                bar(x, y, x + side * .41, y + .53);
                bar(x + side * .41, y + .53, x + side * .82, y);
                bar(x, y + (y < 1 ? .53 : 0), x + side * .82, y + (y < 1 ? .53 : 0), .115);
            }
        }
        for (let i = 0; i < 5; i++) {
            const x = side * (i + .5);
            bar(x, 1.21, x, 8.91);
            bar(x + .34 * side, 1.21, x + .34 * side, 8.91);
            for (let j = 0; j < 5; j++) {
                const y = 1.3 + j * 1.52 + i % 2 * .7;
                bar(x, y, x + .34 * side, y);
                bar(x, y + .38, x + .34 * side, y + .38);
                bar(x, y, x + .34 * side, y + .38, .06);
                if (i < 4) bar(x + .34 * side, y + .19, x + side, y + (i % 2 ? -.51 : .89));
                else bar(x + .34 * side, y + .19, side * 4.96, y + .19);
            }
        }
        for (let j = 0; j < 4; j++) {
            const y = 2.06 + j * 1.66;
            bar(0, y, 0, y + .98);
            bar(0, y + .98, side * .5, y + 1.48);
        }
    }
    iron(rectangle(-.52, .59, 1.04, 1.54), '#363335', .76);
    iron(rectangle(-.38, .63, .76, 1.34), '#151416', .82);
}
