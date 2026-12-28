import { random, type Polygon } from '../../rendering/geometry.ts';
import { conductorBoard } from './conductor-board.ts';
import { disc, indSquare as pitch, type WallContext, type WallSubject } from './geometry.ts';

// The two arrows at 34 Av have different marks below them. Anchor
// these to the wall joints so edits to the exit leave them in place.
// https://commons.wikimedia.org/wiki/File:Steinway_Street_Station_Mosaic_Tile_001.jpg
export function steinwayExit(subject: WallSubject, id: 'steinwayLeft' | 'steinwayRight') {
    const { sign } = subject;
    const columns = Math.round(sign.width / pitch);
    const rows = Math.round(sign.height / pitch);
    const right = sign.x + columns * pitch, bottom = sign.y + rows * pitch;
    if (id === 'steinwayLeft') return {
        bounds: subject.bounds,
        draw: (context: WallContext) => heartTrace(context, right - 8 * pitch, bottom + 2 * pitch),
    };

    const board = conductorBoard(subject);
    const stock = { color: '#dfdcdc', surface: 'satin' } as const;
    // The cool patch begins one course below the arrow. Each #
    // replaces a single square in the original six-column section.
    const patch = ['.####.', '######', '######', '#####.', '.####.'];
    return {
        bounds: board.bounds,
        replacement: (column: number, row: number) =>
            patch[row - rows - 2]?.[column - columns + 7] === '#' ? stock : undefined,
        draw(context: WallContext) {
            board.draw(context);
            exitScuffs(context, right, bottom);
        },
    };
}

function exitScuffs({ stencil, sign }: WallContext, right: number, bottom: number) {
    const scrape: Polygon = [[.24, .45], [.68, .36], [1.36, .35], [1.42, .48], [.51, .47]];
    stencil(scrape.map(([x, y]) => [sign.x + (5 + x) * pitch, bottom + y * pitch]), '#b7b2ac');
    stencil(disc(right - 3.94 * pitch, bottom + 4.42 * pitch, .05 * pitch), '#514b49');
    stencil(disc(right - 1.12 * pitch, bottom + 4.68 * pitch, .116 * pitch), '#68615e');
    stencil(disc(0, 0, .2).map(([x, y]) => [right + (x - 4.16) * pitch, bottom + (4.95 + .3 * y) * pitch]), '#473f3f');
}

// A broken outline remains across four tiles below the other arrow.
// Keep the two arcs light and the darker flecks near the point.
// https://commons.wikimedia.org/wiki/File:Steinway_Street_Station_Mosaic_Tile_002.jpg
function heartTrace({ stencil }: WallContext, left: number, top: number) {
    const roll = random(167);
    const flake: Polygon = [[-1, 0], [-.3, -.73], [.61, -.87], [1, .24], [.3, 1], [-.54, .42]];
    function fragments(points: Polygon, color: string, size: number) {
        for (let j = 1; j < points.length; j++) {
            const [x, y] = points[j - 1], dx = points[j][0] - x, dy = points[j][1] - y;
            const count = Math.ceil(Math.hypot(dx, dy) * 28);
            for (let i = 0; i < count; i++) {
                if (roll() < .21) continue;
                const u = x + dx * i / count + .08 * (roll() - .5);
                const v = y + dy * i / count + .08 * (roll() - .5);
                const width = size * (.2 + roll());
                stencil(flake.map(([a, b]) => [left + (u + a * width) * pitch, top + (v + b * width) * pitch]), color);
            }
        }
    }
    fragments([[.35, .46], [.48, .26], [.74, .34], [.96, .45]], '#cecac1', .05);
    fragments([[1.08, .5], [1.31, .32], [1.51, .31], [1.83, .51], [1.9, .91]], '#cbc7bb', .071);
    fragments([[.07, .71], [.15, .88], [.41, 1.04], [.48, 1.23], [.89, 1.62]], '#9b8d73', .049);
    fragments([[1.06, 1.65], [1.29, 1.42]], '#746451', .061);
    fragments([[1.56, 1.23], [1.84, .88]], '#8d8070', .024);
}
