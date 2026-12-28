import { rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import { fossil } from './fossils.ts';
import { wallTile, type WallContext, type WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { indWalls, type IndWall } from './ind-catalog.ts';

function stoneTop({ sign, bounds }: WallSubject, pitch: number) {
    const bottom = Math.max(sign.y + sign.height + 8 * pitch, bounds.y + bounds.height + 2 * pitch);
    return sign.y + Math.ceil((bottom - sign.y) / pitch) * pitch;
}

export function indArea(id: IndWall, subject: WallSubject): View {
    const { sign, bounds } = subject;
    const { rows, gap, grid, pitch } = indWalls[id];
    const margin = (id === 'museum' ? 10 : id === 'penn' || id === 'seventh' ? 6 : 1) * pitch;
    const courses = id === 'museum' || id === 'penn' ? 1 : rows + 1;
    const spacing = gap * wallTile({ grid, pitch: 1 }).height;
    const y = sign.y - (spacing + courses) * pitch;
    const wallEnd = bounds.x + bounds.width;
    const floor = bounds.y + bounds.height;
    const bottom = id === 'museum' ? stoneTop(subject, pitch) + 2 * pitch :
        (id === 'elmhurstHospital' ? Math.max(floor, sign.y + 3 * pitch) : floor) + pitch;
    const limit = id === 'seventh' ? Math.max(bottom, sign.y + sign.height + 4 * pitch) : bottom;
    const right = id === 'elmhurstHospital' ? hospitalEdge(subject) + 15 * pitch : wallEnd;
    return { x: bounds.x - margin, y, width: right - bounds.x + margin * 2, height: limit - y };
}

export function indWall(id: IndWall, context: WallContext) {
    const { sign, area, crop, tile } = context;
    const { rows, edge, fill, pitch } = indWalls[id];
    // At Penn the band meets the black frame on either side of the name.
    // https://commons.wikimedia.org/wiki/File:34_Street_IND_wall_vc.jpg
    const y = id === 'penn' ? sign.y + 1.5 * pitch : area.y;
    // At Seventh Avenue all eight courses, including the edges, are half-squares.
    const h = id === 'museum' || id === 'seventh' ? pitch / 2 : pitch;
    const count = id === 'seventh' ? 2 * rows : rows;
    function course(top: number, height: number, color: string, start = sign.x) {
        const step = id === 'seventh' ? h : pitch;
        const first = Math.floor((crop.x - start) / step);
        for (let i = first; start + i * step < crop.x + crop.width; i++) {
            tile(rectangle(start + i * step, top, step, height), color);
        }
    }
    const edgeHeight = id === 'museum' ? pitch / 4 : pitch / 2;
    course(y, edgeHeight, edge);
    course(y + edgeHeight + count * h, edgeHeight, edge);
    // The lower platform's blue tiles are offset by half a tile from the hairline borders.
    // https://commons.wikimedia.org/wiki/File:81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg
    const start = id === 'museum' ? sign.x + pitch / 2 : sign.x;
    for (let row = 0; row < count; row++) course(y + edgeHeight + row * h, h, fill, start);
    if (id === 'seventh') {
        // The lower wall opens up three white courses below the plaque.
        const x = sign.x + sign.width / 2 - 4 * pitch;
        const top = sign.y + sign.height + 3 * pitch;
        const bottom = stoneTop(context, pitch);
        tile(rectangle(x, top, 8 * pitch, bottom - top), '#161518', -1);
        tile(rectangle(x, top, 8 * pitch, .3 * pitch), '#08080a');
    }
    if (id === 'museum') {
        // Flank the entire composition. A long arrow strip can extend
        // well beyond both ends of a short tablet.
        fossil('left', area.x + 5 * pitch, sign.y + sign.height - pitch, 8.5 * pitch, tile);
        fossil('right', area.x + area.width - 5 * pitch, sign.y + 3.5 * pitch, 8.5 * pitch, tile);
    }
    if (id === 'elmhurstHospital') hospital(context);
    stoneBase(context, pitch);
}

// The wall ends on a stone curb. Tall wallpaper crops can also reveal
// the larger square paving slabs below it.
function stoneBase(context: WallContext, pitch: number) {
    const { crop, sign, tile } = context;
    const top = stoneTop(context, pitch);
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
