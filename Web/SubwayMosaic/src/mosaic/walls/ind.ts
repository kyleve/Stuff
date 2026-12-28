import { rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import { stoneBase, stoneTop } from './stone.ts';
import { wallTile, type WallContext, type WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { indWalls, type IndWall } from './ind-catalog.ts';

export function indArea(id: IndWall, subject: WallSubject): View {
    const { sign, bounds } = subject;
    const { rows, gap, grid, pitch } = indWalls[id];
    const margin = (id === 'penn' || id === 'seventh' ? 6 : 1) * pitch;
    const courses = id === 'penn' ? 1 : rows + 1;
    const spacing = gap * wallTile({ grid, pitch: 1 }).height;
    const y = sign.y - (spacing + courses) * pitch;
    const wallEnd = bounds.x + bounds.width;
    const floor = bounds.y + bounds.height;
    const bottom = (id === 'elmhurstHospital' ? Math.max(floor, sign.y + 3 * pitch) : floor) + pitch;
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
    const h = id === 'seventh' ? pitch / 2 : pitch;
    const count = id === 'seventh' ? 2 * rows : rows;
    function course(top: number, height: number, color: string) {
        const start = sign.x;
        const step = id === 'seventh' ? h : pitch;
        const first = Math.floor((crop.x - start) / step);
        for (let i = first; start + i * step < crop.x + crop.width; i++) {
            tile(rectangle(start + i * step, top, step, height), color);
        }
    }
    const edgeHeight = pitch / 2;
    course(y, edgeHeight, edge);
    course(y + edgeHeight + count * h, edgeHeight, edge);
    for (let row = 0; row < count; row++) course(y + edgeHeight + row * h, h, fill);
    if (id === 'seventh') {
        // The lower wall opens up three white courses below the plaque.
        const x = sign.x + sign.width / 2 - 4 * pitch;
        const top = sign.y + sign.height + 3 * pitch;
        const bottom = stoneTop(context, pitch);
        tile(rectangle(x, top, 8 * pitch, bottom - top), '#161518', -1);
        tile(rectangle(x, top, 8 * pitch, .3 * pitch), '#08080a');
    }
    if (id === 'elmhurstHospital') hospital(context);
    stoneBase(context, pitch);
}
