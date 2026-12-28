import { rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import { stoneBase, stoneTop } from './stone.ts';
import { wallTile, type WallContext, type WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { trackOpening } from './trackside.ts';
import { indWalls, type IndWall } from './ind-catalog.ts';

export function indArea(id: IndWall, subject: WallSubject): View {
    const { sign, bounds } = subject;
    const { rows, gap, grid, pitch } = indWalls[id];
    const track = id === 'circle59' || id === 'orchid42';
    const margin = (track ? 14 : id === 'inwoodBand' ? 15 : id === 'upper145' ? 11 : id === 'penn' || id === 'seventh' ? 6 : 1) * pitch;
    const courses = id === 'penn' ? 1 : rows + 1;
    const spacing = gap * wallTile({ grid, pitch: 1 }).height;
    const y = sign.y - (spacing + courses) * pitch;
    const wallEnd = bounds.x + bounds.width;
    const floor = bounds.y + bounds.height;
    const bottom = (id === 'elmhurstHospital' ? Math.max(floor, sign.y + 3 * pitch) : floor) + pitch;
    const below = track ? 4 : id === 'seventh' ? 4 : id === 'inwoodBand' ? 3 : 0;
    const limit = Math.max(bottom, sign.y + sign.height + below * pitch);
    const right = id === 'elmhurstHospital' ? hospitalEdge(subject) + 15 * pitch : wallEnd;
    return { x: bounds.x - margin, y, width: right - bounds.x + margin * 2, height: limit - y };
}

function band(id: IndWall, context: WallContext) {
    const { sign, area, crop, tile } = context;
    const { rows, edge, fill, bandSurface, pitch } = indWalls[id];
    // At Penn the band meets the black frame on either side of the name.
    // https://commons.wikimedia.org/wiki/File:34_Street_IND_wall_vc.jpg
    const y = id === 'penn' ? sign.y + 1.5 * pitch : area.y;
    // At Seventh Avenue and the renovated Inwood terminal, the field
    // and the edges are all cut from half-squares.
    const small = id === 'seventh' || id === 'inwoodBand';
    const h = small ? pitch / 2 : pitch;
    const count = small ? 2 * rows : rows;
    function course(top: number, height: number, color: string) {
        const start = sign.x;
        const first = Math.floor((crop.x - start) / h);
        for (let i = first; start + i * h < crop.x + crop.width; i++) {
            tile(rectangle(start + i * h, top, h, height), color, 0, bandSurface);
        }
    }
    const edgeHeight = pitch / 2;
    course(y, edgeHeight, edge);
    course(y + edgeHeight + count * h, edgeHeight, edge);
    for (let row = 0; row < count; row++) course(y + edgeHeight + row * h, h, fill);
}

// The two borders step down independently on the upper level at 145 St.
// Between the steps the yellow field briefly grows to three courses.
// https://commons.wikimedia.org/wiki/File:145th_Street_Station_001.jpg
function steppedBand({ sign, area, crop, tile }: WallContext) {
    const { pitch, edge, fill, bandSurface } = indWalls.upper145;
    const first = Math.floor((crop.x - sign.x) / pitch);
    const corner = Math.round(sign.width / pitch) + 4;
    for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
        const x = sign.x + i * pitch;
        const upper = i < corner + 3 ? 0 : 1;
        const lower = i < corner ? 2 : 3;
        const put = (y: number, h: number, color: string) => tile(rectangle(x, area.y + y * pitch, pitch, h * pitch), color, 0, bandSurface);
        put(upper, .5, edge);
        put(lower + .5, .5, edge);
        for (let row = upper; row < lower; row++) put(row + .5, 1, fill);
    }
    for (const [x, y] of [[corner, 2.5], [corner + 3, 0]]) {
        tile(rectangle(sign.x + x * pitch, area.y + y * pitch, pitch / 2, pitch), edge, 0, bandSurface);
    }
}

export function indWall(id: IndWall, context: WallContext) {
    const { sign, tile } = context;
    const { pitch } = indWalls[id];
    if (id === 'upper145') steppedBand(context);
    else band(id, context);
    if (id === 'seventh') {
        // The lower wall opens up three white courses below the plaque.
        const x = sign.x + sign.width / 2 - 4 * pitch;
        const top = sign.y + sign.height + 3 * pitch;
        const bottom = stoneTop(context, pitch);
        tile(rectangle(x, top, 8 * pitch, bottom - top), '#161518', -1);
        tile(rectangle(x, top, 8 * pitch, .3 * pitch), '#08080a');
    }
    if (id === 'inwoodBand') trackOpening(context, false);
    if (id === 'circle59' || id === 'orchid42') trackOpening(context, true);
    if (id === 'elmhurstHospital') hospital(context);
    stoneBase(context, pitch);
}
