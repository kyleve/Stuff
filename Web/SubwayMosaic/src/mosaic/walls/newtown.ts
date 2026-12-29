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
