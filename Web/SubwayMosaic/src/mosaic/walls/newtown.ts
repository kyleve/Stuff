import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import { fittedMarker } from '../ind-marker.ts';
import { firedNumber } from './eighth-marker.ts';
import { conduit } from './track-pipe.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';
import { ceilingPanels } from './ceiling.ts';

// This arrow sits beside a rectangular trace on the white tile.
// Scrapes cut diagonally across its top, below the blue surround.
// https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg
export function newtownTraces({ sign, stencil }: WallContext) {
    const center = sign.x + sign.width / 2;
    const foot = sign.y + sign.height;
    const roll = random(5412);
    const point = (x: number, y: number): Point => [center + x * pitch, foot + y * pitch];
    const panel = (x: number, y: number, width: number, height: number, color: string) =>
        stencil(rectangle(...point(x, y), width * pitch, height * pitch), color);
    panel(-13, 1, 8, 3.97, '#d7d3cf');
    // Most of the residue clings to the joints. Let broader,
    // lighter streaks extend down the centers of the tiles.
    for (let i = 0; i < 460; i++) {
        const x = -13 + 7.89 * roll(), y = 1 + 3.43 * roll();
        const w = .029 + .102 * roll(), h = .08 + .53 * roll();
        stencil([point(x, y), point(x + w, y - .02), point(x + w * .7, y + h), point(x - w * .36, y + .69 * h)],
            i % 5 ? '#d6d2cd' : '#cabaaa');
    }
    for (let i = 0; i < 9; i++) {
        panel(-13.085 + i, 1, .17, 3.97, '#d2c6bb');
        panel(-13.029 + i, 1, .058, 3.97, '#ae9276');
    }
    for (let i = 0; i < 4; i++) panel(-13, .953 + i, 8, .094, '#c2ad99');
    for (const [u, v, r] of [[.29, .77, .28], [-.87, .24, .12], [-4.28, .39, .076], [8.28, .74, .059], [3.21, 2.44, .11]]) {
        const chip = [point(u, v), point(u + .8 * r, v + .22 * r), point(u + 1.33 * r, v),
            point(u + 1.22 * r, v + .56 * r), point(u + .57 * r, v + .69 * r), point(u - .45 * r, v + .36 * r)];
        stencil(chip, '#544940');
    }
    stencil([point(-7.55, .04), point(-7.52, .02), point(-6.8, 1.04), point(-6.36, 2.08), point(-6.84, 1.07)], '#978275');
    stencil([point(-1.36, .08), point(-1.24, .11), point(-.07, .65), point(-.54, .49)], '#a39283');
    for (let i = 0; i < 14; i++) {
        const x = 3.18 + roll() * 1.17;
        const end = x - .07 + .17 * roll();
        stencil([point(x, 0), point(x + .05, 0), point(end, .98), point(end + .02, 1.16 + 2.63 * roll()),
            point(end - .022, .94)], '#d5cec9');
    }
}

// The ragged strip crosses the D and T in both photographs. The
// hole above it sits just to the left of the center of the tablet.
// https://commons.wikimedia.org/wiki/File:Grand_Avenue_Newtown_Mosaic_Tile.jpg
// https://commons.wikimedia.org/wiki/File:Grand_Avenue_Newtown_Mosaic_Tile_001.jpg
export function newtownPatch({ sign, stencil }: WallContext) {
    const x = sign.x + sign.width / 2 + .07 * pitch;
    const y = sign.y;
    const height = sign.height / pitch;
    const roll = random(5402);
    const point = (u: number, v: number): Point => [x + u * pitch, y + v * pitch];
    const wash = (u: number, v: number, w: number, h: number, color: string, deposit: number) =>
        stencil(rectangle(...point(u, v), w * pitch, h * pitch), color, { deposit });
    // The strip stays put when a replacement name uses fewer courses.
    const edge = (u: number) => Array.from({ length: 64 }, (_, i) =>
        point(u + .12 * (roll() - .5) + .045 * Math.sin(i / 2), -.94 + (height + .9) * i / 63));
    stencil([...edge(-.79), ...edge(.73).reverse()], '#685d4f', { deposit: .52 });
    wash(-.6, .32, 1.07, Math.max(.1, height - .71), '#866449', .21);
    for (let i = 0; i < 19; i++) {
        const left = roll() * 1.53 - .79, top = -.91 + roll() * height;
        wash(left, top, .026 + .118 * roll(), Math.min(.15 + 1.69 * roll(), height - top), '#493931', .25);
    }
    for (let i = 0; i < 135; i++) {
        const u = 1.64 * roll() - .84;
        const v = -.88 + roll() * (height + .24);
        const r = .009 + .055 * roll();
        stencil([point(u - r, v), point(u + .9 * r, v - r), point(u + r, v), point(u, v + 2.43 * r)],
            i % 3 ? '#978b80' : '#352b20', { deposit: .58 });
    }
    // The oxidized ring spreads unevenly outside the fixing hole.
    for (const [radius, color, deposit] of [[.355, '#ac8256', .56], [.24, '#d6baa1', .72],
        [.147, '#906042', .67], [.124, '#c5b3a6', .76], [.082, '#271c20', .94]] as const) {
        const ring = Array.from({ length: 21 }, (_, i) => {
            const t = i * 2 * Math.PI / 21;
            const r = radius * (.81 + .32 * roll());
            return point(-.39 + r * Math.cos(t), -.48 + r * Math.sin(t));
        });
        stencil(ring, color, { deposit });
    }
    for (let i = 0; i < 66; i++) {
        const u = roll() * 1.59 - .82;
        const v = height * (.63 + .24 * roll());
        wash(u, v, .04 + .09 * roll(), .05 + .32 * roll(), '#897d70', .38);
    }
    for (const u of [-.51, -.03, .39, .52]) {
        const v = height - .73;
        stencil([point(u, v), point(u + .09, v), point(u + .04, v + .37 + .33 * roll()),
            point(u, v + .33)], '#897b6c', { deposit: .74 });
    }
}

// The steel crosses the wall just above the conduit. Look for a
// gray pair of parallel marks inside the yellow loop to the right.
// https://commons.wikimedia.org/wiki/File:Grand_Av_Newtown_td_(2019-11-02)_01.jpg
export function steppedBand(context: WallContext) {
    const { crop, sign, stencil, tile } = context;
    const middle = sign.x + sign.width / 2;
    const point = (u: number, v: number): Point => [middle + u * pitch, sign.y + v * pitch];
    const left = (crop.x - middle) / pitch, right = left + crop.width / pitch;
    if (crop.y < sign.y - 6.2 * pitch) {
        // Continue the underside of the beams toward the viewer.
        // The outer faces splay more than the pair over the name.
        const slab = (x: number, v: number, width: number, elevation: number, color: string) => {
            const far = -6.63;
            const beam = (offset: number, row: number): Point => point(offset * (1 + (far - row) / 19), row);
            tile([beam(x, far), beam(x + width, far), beam(x + width, v), beam(x, v)], color, elevation, 'plaster');
        };
        // Portrait wallpapers also show the ceiling beyond the beam.
        const ceiling = sign.y - 9.36 * pitch;
        ceilingPanels(context, ceiling, '#423531', 0);
        const first = Math.floor(left / 14.32) - 1;
        const last = Math.ceil(right / 14.32);
        for (let i = first; i < last; i++) {
            const x = 14.32 * (i + .5);
            slab(x - 1.58, -9.4, 3.16, .28, '#3d2d24');
            slab(x - 1.43, -9.41, 2.86, .41, '#826744');
            slab(x - 1.42, -7.07, 2.83, .42, '#604d35');
            slab(x - 1.41, -6.82, 2.82, .44, '#312723');
        }
        for (let i = first; i < last; i++) {
            for (const [v, height, color, depth] of [
                [-6.67, .45, '#372330', .5], [-6.72, .35, '#120f1b', .63], [-6.65, .07, '#372c2c', .72],
            ] as const) {
                tile(rectangle(...point(14.32 * i, v), 14.32 * pitch, height * pitch), color, depth, 'steel');
            }
        }
    }
    const run = random(5423);
    const end = sign.width / (2 * pitch);
    const foot = sign.height / pitch;
    stencil(disc(...point(-3.35, foot + 1.5), .066 * pitch), '#45312a');
    for (let i = 0; i < 137; i++) {
        const u = end * (run() * 2 - 1), v = foot + run() * 7;
        const s = .008 + .033 * run();
        stencil([point(u, v), point(u + s, v - s), point(u + 2 * s, v + .61 * s)], i % 3 ? '#b5aea0' : '#674c41');
    }
    const trace = (u: number, v: number) => point(end + u, foot + v);
    for (const y of [-2.41, -.51]) {
        stencil([trace(5.02, y - .16), trace(5.87, y - .46), trace(5.98, y + .02), trace(5.02, y + .41)], '#d2d0cc');
    }
    stencil(Array.from({ length: 20 }, (_, i) => trace(5.44 + .38 * Math.cos(i * Math.PI / 10),
        -1.68 + .18 * Math.sin(i * Math.PI / 10))), '#cec5b7');
    for (let i = 0; i < 156; i++) {
        const a = i * Math.PI / 78;
        if (run() < .18 + .45 * Math.cos(4 * a + .49)) continue;
        const r = 3.59 + .23 * run();
        const p = (d: number, t: number) => trace(5.51 + d * Math.cos(t), 1.29 + d * Math.sin(t));
        const size = .02 + .076 * run();
        stencil([p(r, a), p(r + size, a), p(r + size, a + .087), p(r + .016, a + .049)], i % 4 ? '#e1deb9' : '#e3e1d2');
    }
    for (const [u, v] of [[.39, -.68], [.58, -.86], [.95, -1.06], [2.49, -1.34], [3.51, -1.72], [4.12, -1.37]]) {
        stencil([trace(u, v), trace(u + .038, v - .08), trace(u + .07, v + .08), trace(u + .21, v + .24),
            trace(u + .027, v + .14)], '#6e6259');
    }
}

// The Manhattan wall has a small scar under the left third of the
// name. Across the station the strongest scuffs are over the glass.
// https://commons.wikimedia.org/wiki/File:Grand_Avenue-Newtown_-_Manhattan_Bound_Platform.jpg
// https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Grand_Avenue-Newton_Northbound_Platform.jpg
export function broadwayExits(context: WallContext, wall: 'grandBench' | 'grandBroadway') {
    const { sign, crop, stencil } = context;
    const center = sign.x + sign.width / 2;
    const roll = random(5426);
    if (wall === 'grandBench') {
        conduit(context, sign.y, ['silver', 5.84, 6.15, 14.17]);
        const x = sign.x + sign.width + 20.5 * pitch;
        if (x - 2.5 * pitch < crop.x + crop.width) firedNumber(context, 'GRAND', x, sign.y, 'indCrosstownCaption');
        for (let i = 0; i < 42; i++) {
            const u = center + (-6.36 + .63 * roll()) * pitch;
            const v = sign.y - (.41 + .58 * roll()) * pitch;
            stencil(disc(u, v, (.036 + .087 * roll()) * pitch), '#d5cfc8');
        }
        return;
    }
    const foot = sign.y + sign.height;
    for (let i = 0; i < 112; i++) {
        const x = center + (-13.56 + roll() * 12.94) * pitch;
        const y = foot + (2.27 + roll() * 4.58) * pitch;
        stencil(disc(x, y, (.012 + .027 * roll()) * pitch), i % 5 ? '#bbb2a5' : '#645a51');
    }
    for (let i = 0; i < 15; i++) {
        const x = center - (4.45 + .11 * roll()) * pitch;
        const y = foot + (.39 + .21 * roll()) * pitch;
        stencil(disc(x, y, (.016 + .035 * roll()) * pitch), '#937e71');
    }
}

// A narrow dark pair and four smaller patches of color are visible
// under GRAND. Retain the title, paper colors and narrow center seam.
// https://commons.wikimedia.org/wiki/File:Grand_Avenue-Newtown_-_Manhattan_Bound_Platform.jpg
export function newtownSheets(
    { fired, tile, crop }: WallContext, x: number, y: number, cols: number, rows: number, offset: number,
) {
    const count = offset ? 2 : 4;
    const width = (cols - .22) / count;
    const paper = offset < 0 ? ['#28252d', '#19161e']
        : offset > 0 ? ['#c6bfba', '#363139'] : ['#ddd7cd', '#33262b', '#221f26', '#d8d8d3'];
    for (let i = 0; i < count; i++) {
        const left = x + (.13 + width * i) * pitch;
        if (left > crop.x + crop.width || left + width * pitch < crop.x) continue;
        const sheet = rectangle(left, y + .105 * pitch, (width - .038) * pitch, (rows - .21) * pitch);
        // Glancing light catches two narrow folds in the paper.
        const dark = offset ? offset < 0 || i === 1 : i === 1 || i === 2;
        const ink = [
            { color: dark ? '#37303a' : '#96948d',
                marks: [rectangle(.603, 0, .019, 1), rectangle(.781, 0, .006, 1)] },
        ];
        if (offset < 0 && i === 0) {
            ink.push({ color: '#adaea5', marks: fittedMarker('SINISTER', .177, .352, .646, .068) });
            ink.push({ color: '#514c49', marks: [rectangle(.12, .662, .75, .013), rectangle(.28, .727, .44, .014)] });
        } else if (offset > 0) {
            const color = i ? '#464042' : '#5c5350';
            ink.push({ color, marks: [rectangle(.04, .43, .92, .018), rectangle(.04, .476, .92, .015),
                rectangle(.324, .52, .17, .38), rectangle(.61, .24, .18, .66)] });
            ink.push({ color: i ? '#6e635f' : '#a79b86', marks: [rectangle(.13, .131, .67, .023)] });
        } else if (!offset && i === 3) {
            ink.push({ color: '#1e1e28', marks: fittedMarker('1,2', .08, .146, .52, .284) });
            ink.push({ color: '#7a8f5d', marks: [disc(.75, .26, .106)] });
        }
        fired(sheet, paper[i], ink, .53);
        tile(rectangle(left + .1 * pitch, y + (rows + .08) * pitch, .41 * pitch, .18 * pitch), '#514435', .42, 'steel');
    }
    tile(rectangle(x, y + (rows - .064) * pitch, cols * pitch, .064 * pitch), '#8c877d', .56, 'plaster');
}
