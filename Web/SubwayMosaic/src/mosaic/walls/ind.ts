import { rectangle } from '../../rendering/geometry.ts';
import { stoneBase, stoneTop } from './stone.ts';
import { wallTile, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { hospital, hospitalEdge } from './hospital.ts';
import { trackOpening } from './trackside.ts';
import { pennConduit, pennNumbers, tubeRail } from './penn.ts';
import { broadwayPipe } from './broadway-pipe.ts';
import { panels, repeatCaption } from './caption-bays.ts';
import { benchFrame, woodenBench } from './bench.ts';
import { firedNumber } from './eighth-marker.ts';
import type { Step } from './band.ts';
import { indWalls, type IndWall } from './ind-catalog.ts';

// A rail can extend the crop above the stripe. Measure the colored
// courses from the sign so adding that headroom cannot move the band.
function bandBounds(id: IndWall, signY: number) {
    const { rows, edgeHeight, grid, gap = 1, beside, pitch } = indWalls[id];
    const courses = rows + 2 * edgeHeight;
    const spacing = gap * wallTile({ grid, pitch: 1 }).height;
    const offset = beside ?? -(spacing + courses);
    return { top: signY + offset * pitch, bottom: signY + (offset + courses) * pitch };
}

export function indWall(id: IndWall, subject: WallSubject): Wall {
    const { sign, bounds } = subject;
    const wall = indWalls[id];
    const { pitch, sides, below, grid, platform } = wall;
    // Neighboring plates can be longer than the edited name.
    // Leave space for their last square in a zero-margin export.
    const pair = wall.repeat;
    const adjacent = pair?.neighbor ? (pair.columns + pair.neighbor.text.length + 1) * pitch - sign.width : 0;
    const margin = Math.max(sides * pitch, adjacent);
    const stripe = bandBounds(id, sign.y);
    const rail = 'fixture' in wall ? wall.fixture.height : 0;
    const rise = wall.step?.direction === 'up' ? pitch : 0;
    const y = Math.min(stripe.top - rise, sign.y - (rail + pitch));
    const wallEnd = bounds.x + bounds.width;
    // Zero-margin exports must include the stripe and wall numbers
    // even when a single short caption replaces the name tablet.
    const minimum = 'badgeRow' in wall ? wall.badgeRow + 1 : id === 'elmhurstHospital' ? 3 : 0;
    const drop = wall.step?.direction === 'down' ? pitch : 0;
    const bottom = Math.max(bounds.y + bounds.height, stripe.bottom + drop, sign.y + minimum * pitch) + pitch;
    const boards = panels(subject, wall.repeat);
    const limit = Math.max(bottom, sign.y + sign.height + below * pitch, boards?.preview ?? bottom);
    const right = id === 'elmhurstHospital' ? hospitalEdge(subject) + 15 * pitch : wallEnd;
    // The bench has a fixed size even when a different name fills
    // the tablet. Leave a complete white course below any exit or motif.
    const offset = platform?.benchOffset;
    const curb = boards?.curb ?? stoneTop(subject, pitch, platform?.courses, offset === undefined ? 2 : 6);
    const bench = offset === undefined ? undefined : benchFrame(sign.x + sign.width / 2 + offset * pitch, curb, pitch);
    const x = bench ? Math.min(bounds.x - margin, bench.x - pitch) : bounds.x - margin;
    const width = bench ? Math.max(right + margin, bench.x + bench.width + pitch) - x : right - bounds.x + 2 * margin;
    const floor = platform ? Math.max(limit, curb + 3 * pitch) : limit;
    return {
        pitch, grid, area: { x, y, width, height: floor - y },
        draw(context) {
            drawWall(id, context, stripe.top);
            boards?.draw(context);
            stoneBase(context, pitch, curb);
            if (bench) woodenBench(context, bench);
        },
    };
}

function band(id: IndWall, { sign, crop, tile }: WallContext, y: number) {
    const { rows, edge, edgeHeight, fill, bandSurface, pitch, halfTiles } = indWalls[id];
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

// At 145 St the foot drops before the top. At 21 St the top
// rises first. In both cases the gap briefly holds an extra course.
function steppedBand(id: IndWall, { sign, crop, tile }: WallContext, top: number, step: Step) {
    const { pitch, edge, fill, bandSurface, rows } = indWalls[id];
    const first = Math.floor((crop.x - sign.x) / pitch);
    const corner = 'before' in step ? -step.before : Math.round(sign.width / pitch) + step.after;
    const up = step.direction === 'up';
    const change = up ? -1 : 1;
    const head = corner + (up ? 0 : step.stagger);
    const foot = corner + (up ? step.stagger : 0);
    for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
        const x = sign.x + i * pitch;
        const upper = i < head ? 0 : change;
        const lower = rows + (i < foot ? 0 : change);
        const put = (y: number, h: number, color: string) => tile(rectangle(x, top + y * pitch, pitch, h * pitch), color, 0, bandSurface);
        put(upper, .5, edge);
        put(lower + .5, .5, edge);
        for (let row = upper; row < lower; row++) put(row + .5, 1, fill);
    }
    const ends = up ? [[foot, rows], [head - .5, -1]] : [[foot, rows + .5], [head, 0]];
    for (const [x, y] of ends) {
        tile(rectangle(sign.x + x * pitch, top + y * pitch, pitch / 2, pitch), edge, 0, bandSurface);
    }
}

function drawWall(id: IndWall, context: WallContext, top: number) {
    const { sign, tile } = context;
    const wall = indWalls[id];
    const { pitch, repeat } = wall;
    if (wall.step) steppedBand(id, context, top, wall.step);
    else band(id, context, top);
    if (repeat) repeatCaption(context, repeat);
    if (id === 'broadwayPipe' || id === 'broadwayFrames') broadwayPipe(context, top);
    if (id === 'pennRed') pennConduit(context, top);
    if ('fixture' in wall) tubeRail(context, pitch);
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
    if (id === 'greenpointBench' || id === 'greenpointPair') {
        // In the bench bay, the left caption sits on the high
        // side of the step. Both sit flush against the black edge.
        const y = sign.y - pitch;
        firedNumber(context, 'GREENPT', sign.x - 4.5 * pitch, wall.step ? y - pitch : y, 'indCrosstownCaption');
        firedNumber(context, 'GREENPT', sign.x + sign.width + 4.5 * pitch, y, 'indCrosstownCaption');
    }
}
