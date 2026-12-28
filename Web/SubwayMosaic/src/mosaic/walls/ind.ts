import { rectangle } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import { stoneBase, stoneTop } from './stone.ts';
import { wallTile, type WallContext, type WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { trackOpening } from './trackside.ts';
import { pennConduit, pennNumbers, tubeRail } from './penn.ts';
import { repeatCaption } from './eighth-marker.ts';
import { indWalls, type IndWall } from './ind-catalog.ts';

export function indArea(id: IndWall, subject: WallSubject): View {
    const { sign, bounds } = subject;
    const wall = indWalls[id];
    const { rows, gap = 1, beside, grid, pitch, sides, below, edgeHeight } = wall;
    const margin = sides * pitch;
    // Most bands sit above the sign. At Penn Station the stripe meets
    // the name on both sides, with one white course above the tablet.
    const spacing = gap * wallTile({ grid, pitch: 1 }).height;
    const courses = beside === undefined ? spacing + (rows + 2 * edgeHeight) : 1;
    const headroom = 'fixture' in wall ? wall.fixture.height + pitch : courses * pitch;
    const y = sign.y - headroom;
    const wallEnd = bounds.x + bounds.width;
    // Zero-margin exports must include the stripe and wall numbers
    // even when a single short caption replaces the name tablet.
    const stripe = beside === undefined ? 0 : beside + rows + 2 * edgeHeight;
    const minimum = 'badgeRow' in wall ? wall.badgeRow + 1 : id === 'elmhurstHospital' ? 3 : 0;
    const bottom = Math.max(bounds.y + bounds.height, sign.y + Math.max(stripe, minimum) * pitch) + pitch;
    const limit = Math.max(bottom, sign.y + sign.height + below * pitch);
    const right = id === 'elmhurstHospital' ? hospitalEdge(subject) + 15 * pitch : wallEnd;
    return { x: bounds.x - margin, y, width: right - bounds.x + margin * 2, height: limit - y };
}

function band(id: IndWall, context: WallContext) {
    const { sign, area, crop, tile } = context;
    const { rows, edge, edgeHeight, fill, bandSurface, pitch, beside, halfTiles } = indWalls[id];
    const y = beside === undefined ? area.y : sign.y + beside * pitch;
    const h = halfTiles ? pitch / 2 : pitch;
    const count = halfTiles ? 2 * rows : rows;
    function course(top: number, height: number, color: string) {
        const start = sign.x;
        const first = Math.floor((crop.x - start) / h);
        for (let i = first; start + i * h < crop.x + crop.width; i++) {
            tile(rectangle(start + i * h, top, h, height), color, 0, bandSurface);
        }
    }
    const border = edgeHeight * pitch;
    if (border) {
        course(y, border, edge);
        course(y + border + count * h, border, edge);
    }
    for (let row = 0; row < count; row++) course(y + border + row * h, h, fill);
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
    const wall = indWalls[id];
    const { pitch, repeat } = wall;
    if (id === 'upper145') steppedBand(context);
    else band(id, context);
    if (repeat) repeatCaption(context, repeat);
    if (id === 'pennRed') pennConduit(context);
    if ('fixture' in wall) tubeRail(context, pitch, wall.fixture);
    if ('badge' in wall) pennNumbers(context, wall.badge, wall.badgeRow);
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
