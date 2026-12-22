import { rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import { fossil } from './fossils.ts';
import type { WallContext, WallSubject } from './geometry.ts';

const pitch = 5.8;
const black = '#17171a';

// Count the colored rows separately from the two half-height borders.
// https://www.nycsubway.org/wiki/IND_Station_Tile_Colors
const bands = {
    lostEly: { fill: '#98492b', edge: black, rows: 2, gap: 1 },
    lostVan: { fill: '#dbab49', edge: black, rows: 2, gap: 1 },
    lostRowan: { fill: '#6a4f74', edge: black, rows: 2, gap: 1 },
    purple: { fill: '#443d66', edge: black, rows: 2, gap: 1 },
    green: { fill: '#20532c', edge: '#0f341d', rows: 2, gap: 1 },
    blue: { fill: '#427fb0', edge: black, rows: 2, gap: 1 },
    woodhaven: { fill: '#89acc4', edge: black, rows: 2, gap: 2 },
    claret: { fill: '#822533', edge: black, rows: 2, gap: 1 },
    maize: { fill: '#d99220', edge: '#743a23', rows: 3, gap: 1 },
    museum: { fill: '#221f4b', edge: black, rows: 1, gap: 3 },
    penn: { fill: '#78282c', edge: black, rows: 2, gap: 0 },
};
type IndWall = keyof typeof bands;

function stoneTop({ sign, bounds }: WallSubject) {
    const bottom = Math.max(sign.y + sign.height + 8 * pitch, bounds.y + bounds.height + 2 * pitch);
    return sign.y + Math.ceil((bottom - sign.y) / pitch) * pitch;
}

export function indArea(id: IndWall, subject: WallSubject): View {
    const { sign, bounds } = subject;
    const { rows, gap } = bands[id];
    const margin = (id === 'museum' ? 10 : id === 'penn' ? 6 : 1) * pitch;
    const courses = id === 'museum' || id === 'penn' ? 1 : rows + 1;
    const y = sign.y - (gap + courses) * pitch;
    const bottom = id === 'museum' ? stoneTop(subject) + 2 * pitch : bounds.y + bounds.height + pitch;
    return { x: bounds.x - margin, y, width: bounds.width + margin * 2, height: bottom - y };
}

export function indWall(id: IndWall, context: WallContext) {
    const { sign, area, crop, tile } = context;
    const { rows, edge, fill } = bands[id];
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
