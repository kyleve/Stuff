import { random, rectangle, type Point } from '../../rendering/geometry.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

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
