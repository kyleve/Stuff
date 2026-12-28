import { rectangle } from '../../rendering/geometry.ts';
import { indSquare as pitch, type WallContext } from './geometry.ts';

// The heavy joint stands just left of the step. Two much thinner
// seams run down either side of the next opening.
// https://www.nycsubway.org/perl/show?742
export function canalPosts({ sign, crop, tile }: WallContext, bottom: number) {
    const period = 42 * pitch;
    const start = sign.x - 4.5 * pitch;
    const first = Math.floor((crop.x - start) / period);
    const top = sign.y - 10.2 * pitch;
    for (let i = first; start + i * period < crop.x + crop.width; i++) {
        const x = start + i * period;
        const strip = (offset: number, w: number, color: string) =>
            tile(rectangle(x + offset * pitch, top, w * pitch, bottom - top), color, .12, 'plaster');
        strip(-.274, .546, '#242034');
        strip(-.207, .31, '#504566');
        strip(.173, .048, '#7c7491');
        strip(13.47, .055, '#76616a');
        strip(28.47, .055, '#6b5659');
    }
}
