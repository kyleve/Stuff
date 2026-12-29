import { rectangle } from '../../rendering/geometry.ts';
import type { Step } from './band.ts';
import type { indWalls, IndWall } from './ind-catalog.ts';
import { column, columnOrigin, wallTile, type WallContext, type WallSubject } from './geometry.ts';

type Band = (typeof indWalls)[IndWall];

// At 145 St the foot drops before the top. At 21 St the top
// rises first. In both cases the gap briefly holds an extra course.
function corners(step: Step, columns: number) {
    const start = column(step, columns);
    const up = step.direction === 'up';
    const change = up ? -1 : 1;
    const head = start + (up ? 0 : step.stagger);
    const foot = start + (up ? step.stagger : 0);
    return {
        up, head, foot,
        upper: (column: number) => column < head ? 0 : change,
        lower: (column: number) => column < foot ? 0 : change,
    };
}

// Measure once from the sign. A change of crop must not shift the
// band, or the small captions that follow its lower edge.
export function stripeLayout(band: Band, sign: WallSubject['sign']) {
    const { rows, edgeHeight, grid, gap = 1, beside, pitch, step } = band;
    const origin = columnOrigin(sign.x, band);
    const courses = rows + 2 * edgeHeight;
    const spacing = gap * wallTile({ grid, pitch: 1 }).height;
    const offset = beside ?? -(spacing + courses);
    const top = sign.y + offset * pitch;
    const bottom = sign.y + (offset + courses) * pitch;
    const turn = step && corners(step, Math.round(sign.width / pitch));
    return {
        top, highest: turn?.up ? top - pitch : top, lowest: turn && !turn.up ? bottom + pitch : bottom,
        foot: (x: number) => turn ? bottom + turn.lower((x - origin) / pitch) * pitch : bottom,
        draw(context: WallContext) {
            if (turn || band.endGap !== undefined || band.stop || band.repairs) borderedBand(band, context, top, turn);
            else levelBand(band, context, top);
        },
    };
}

function levelBand(band: Band, { sign, crop, tile }: WallContext, y: number) {
    const { rows, edges, edgeHeight, fill, bandSurface, pitch, halfTiles } = band;
    const h = halfTiles ? pitch / 2 : pitch;
    const count = halfTiles ? 2 * rows : rows;
    function course(top: number, height: number, color: string) {
        const start = columnOrigin(sign.x, band);
        const first = Math.floor((crop.x - start) / h);
        for (let i = first; start + i * h < crop.x + crop.width; i++) {
            tile(rectangle(start + i * h, top, h, height), color, 0, bandSurface);
        }
    }
    const border = edgeHeight * pitch;
    edges.forEach((color, i) => {
        course(y + i * pitch / 2, pitch / 2, color);
        course(y + border + count * h + (edges.length - i - 1) * pitch / 2, pitch / 2, color);
    });
    for (let row = 0; row < count; row++) course(y + border + row * h, h, fill);
}

// The dark edges turn vertically one full wall square short of
// the tablet at Myrtle–Willoughby. Keep the exposed wall tile
// intact even when the edited inscription is only one row tall.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Myrtle-Willoughby_Avenues_Mosaic.jpg
function borderedBand(band: Band, { sign, crop, tile }: WallContext, top: number, turn?: ReturnType<typeof corners>) {
    const { pitch, bandSurface, rows, endGap, stop, repairs } = band;
    const columns = Math.ceil(sign.width / pitch - 1e-6);
    // At the stairs the same vertical trim closes the band for good.
    // At Myrtle it resumes on the other side of the name.
    const left = endGap !== undefined ? -endGap : stop ? column(stop, columns) : Infinity;
    const right = endGap === undefined ? Infinity : columns + endGap;
    // Change the color on the cut itself. A second tile on top of
    // the original would give the patch its own bevel and shadow.
    function replacement(x: number, course: 'top' | 'bottom' | 'full' | number) {
        let stock: string | undefined;
        for (const repair of repairs ?? []) {
            const dx = x - column(repair, columns);
            if (dx < 0) continue;
            if ('course' in repair) {
                if (repair.course === course && dx < repair.count) return repair.color;
            } else if (course !== 'full') stock = typeof course === 'number' ? repair.fill : repair.edge;
        }
        return stock;
    }
    function color(x: number, course: 'top' | 'bottom' | number) {
        return replacement(x, course) ?? (typeof course === 'number' ? band.fill : band.edges[0]);
    }
    const origin = columnOrigin(sign.x, band);
    const first = Math.floor((crop.x - origin) / pitch);
    for (let i = first; origin + i * pitch < crop.x + crop.width; i++) {
        if (i >= left && i < right) continue;
        const x = origin + i * pitch;
        const upper = turn?.upper(i) ?? 0;
        const lower = rows + (turn?.lower(i) ?? 0);
        const put = (y: number, h: number, color: string, start = 0, width = 1) =>
            tile(rectangle(x + start * pitch, top + y * pitch, width * pitch, h * pitch), color, 0, bandSurface);
        // In the 1999 Steinway repair three whole squares replace two
        // courses and both half edges. Use the wider wall joints.
        // https://www.nycsubway.org/perl/show?1058
        const full = replacement(i, 'full');
        if (full) {
            for (let row = upper; row <= lower; row++) {
                tile(rectangle(x, top + row * pitch, pitch, pitch), full);
            }
            continue;
        }
        put(upper, .5, color(i, 'top'));
        put(lower + .5, .5, color(i, 'bottom'));
        for (let row = upper; row < lower; row++) {
            const fill = color(i, row - upper);
            if (i === left - 1 || i === right) {
                const edge = color(i, 'bottom');
                put(row + .5, 1, i === right ? edge : fill, 0, .5);
                put(row + .5, 1, i === right ? fill : edge, .5, .5);
            } else put(row + .5, 1, fill);
        }
    }
    if (!turn) return;
    const { foot, head, up } = turn;
    const ends = up ? [[foot, rows], [head - .5, -1]] : [[foot, rows + .5], [head, 0]];
    for (const [x, y] of ends) {
        if (x >= left && x < right) continue;
        tile(rectangle(origin + x * pitch, top + y * pitch, pitch / 2, pitch), color(x, x === foot ? 'bottom' : 'top'), 0, bandSurface);
    }
}
