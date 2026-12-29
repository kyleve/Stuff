import { rectangle } from '../../rendering/geometry.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// Spring Street and Chelsea use the same iron screen. The passage,
// hinges' stains and lock hardware belong to the individual doorway.
export function ironGate({ sign, tile, overhang }: WallContext, right: number, bottom: number) {
    const panel = (u: number, v: number, w: number, h: number) =>
        rectangle(right + u * pitch, sign.y + v * pitch, w * pitch, h * pitch);
    const metal = (u: number, v: number, w: number, h: number, color: string, z: number) =>
        tile(panel(u, v, w, h), color, z, 'plaster');

    for (let i = 1; i <= 9; i++) {
        const u = -9.27 + .9 * i;
        metal(u, -.57, .185, bottom + .45, '#080b10', .71);
        metal(u + .02, -.57, .031, bottom + .45, '#343739', .83);
    }
    for (const v of [-.61, 5.64, 12.53, bottom - .51]) {
        metal(-9.69, v, 9.53, .215, '#171619', .91);
        metal(-9.69, v, 9.53, .037, '#514f42', .97);
    }
    for (const u of [-9.92, -.64]) {
        overhang(panel(u, -.99, .79, bottom + .98), '#0d0d10', 1.04, { kind: 'upright', reach: .63 * pitch });
        metal(u + .05, -.98, .48, bottom + .95, '#141516', 1.21);
        metal(u + .1, -.98, .072, bottom + .95, '#29282a', 1.3);
        metal(u - .11, -.98, .97, .4, '#151518', 1.41);
        metal(u - .14, bottom - .71, 1.06, .72, '#141215', 1.42);
        for (const v of [1.65, 10.58]) {
            metal(u - .14, v, 1.67, .57, '#151417', 1.49);
            metal(u - .14, v + .05, 1.67, .064, '#323033', 1.6);
            tile(disc(right + (u + 1.31) * pitch, sign.y + (v + .31) * pitch, .096 * pitch), '#484341', 1.71, 'plaster');
        }
    }
}
