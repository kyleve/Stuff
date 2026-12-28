import { rectangle } from '../../rendering/geometry.ts';
import { indSquare as pitch } from '../ind-tablet.ts';
import type { View } from '../layout.ts';
import { fossil } from './fossils.ts';
import type { WallContext, WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { indWalls, type IndWall } from './ind-catalog.ts';

function stoneTop({ sign, bounds }: WallSubject) {
    const bottom = Math.max(sign.y + sign.height + 8 * pitch, bounds.y + bounds.height + 2 * pitch);
    return sign.y + Math.ceil((bottom - sign.y) / pitch) * pitch;
}

export function indArea(id: IndWall, subject: WallSubject): View {
    const { sign, bounds } = subject;
    const { rows, gap } = indWalls[id];
    const margin = (id === 'museum' ? 10 : id === 'penn' ? 6 : 1) * pitch;
    const courses = id === 'museum' || id === 'penn' ? 1 : rows + 1;
    const y = sign.y - (gap + courses) * pitch;
    const wallEnd = bounds.x + bounds.width;
    const floor = bounds.y + bounds.height;
    const bottom = id === 'museum' ? stoneTop(subject) + 2 * pitch :
        (id === 'elmhurstHospital' ? Math.max(floor, sign.y + 3 * pitch) : floor) + pitch;
    const right = id === 'elmhurstHospital' ? hospitalEdge(subject) + 15 * pitch : wallEnd;
    return { x: bounds.x - margin, y, width: right - bounds.x + margin * 2, height: bottom - y };
}

export function indWall(id: IndWall, context: WallContext) {
    const { sign, area, crop, tile } = context;
    const { rows, edge, fill } = indWalls[id];
    // At Penn the band meets the black frame on either side of the name.
    // https://commons.wikimedia.org/wiki/File:34_Street_IND_wall_vc.jpg
    const y = id === 'penn' ? sign.y + 1.5 * pitch : area.y;
    const h = id === 'museum' ? pitch / 2 : pitch;
    function course(top: number, height: number, color: string, start = sign.x) {
        const first = Math.floor((crop.x - start) / pitch);
        for (let i = first; start + i * pitch < crop.x + crop.width; i++) {
            tile(rectangle(start + i * pitch, top, pitch, height), color);
        }
    }
    course(y, h / 2, edge);
    course(y + (rows + .5) * h, h / 2, edge);
    // The lower platform's blue tiles are offset by half a tile from the hairline borders.
    // https://commons.wikimedia.org/wiki/File:81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg
    const start = id === 'museum' ? sign.x + pitch / 2 : sign.x;
    for (let row = 0; row < rows; row++) course(y + (row + .5) * h, h, fill, start);
    if (id === 'museum') {
        // Flank the entire composition. A long arrow strip can extend
        // well beyond both ends of a short tablet.
        fossil('left', area.x + 5 * pitch, sign.y + sign.height - pitch, 8.5 * pitch, tile);
        fossil('right', area.x + area.width - 5 * pitch, sign.y + 3.5 * pitch, 8.5 * pitch, tile);
    }
    if (id === 'elmhurstHospital') hospital(context);
    stoneBase(context);
}

// The wall ends on a stone curb. Tall wallpaper crops can also reveal
// the larger square paving slabs below it.
function stoneBase(context: WallContext) {
    const { crop, sign, tile } = context;
    const top = stoneTop(context);
    const floor = crop.y + crop.height;
    if (top >= floor) return;
    const width = 6 * pitch;
    const first = Math.floor((crop.x - sign.x) / width);
    for (let i = first; sign.x + i * width < crop.x + crop.width; i++) {
        const x = sign.x + i * width;
        tile(rectangle(x, top, width, 2 * pitch), '#897f71', 1);
        for (let y = top + 2 * pitch; y < floor; y += width) {
            tile(rectangle(x, y, width, width), '#71665a', .5);
        }
    }
}
