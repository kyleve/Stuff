import { random, type Point } from '../../rendering/geometry.ts';
import { indSquare as pitch, type Wall, type WallContext, type WallSubject } from './geometry.ts';
import { stoneBase, stoneTop } from './stone.ts';

export function chelseaWall(subject: WallSubject): Wall {
    const ground = stoneTop(subject, pitch, 11);
    return { area: subject.bounds, grid: 'square', pitch, draw(context) {
        traces(context, ground);
        stoneBase(context, pitch, ground, { height: 1.5, granite: '#272223' });
    } };
}

// Pale tide marks follow the bottom of the gold border. Below the
// arrow there are many tiny chips, particularly close to the floor.
// https://commons.wikimedia.org/wiki/File:IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg
// https://commons.wikimedia.org/wiki/File:Mosaic_at_23rd_Street_station_(8th_Ave),_June_12_2026.jpg
function traces({ sign, stencil }: WallContext, ground: number) {
    const roll = random(2308);
    const foot = sign.y + sign.height;
    const center = sign.x + sign.width / 2;
    const point = (u: number, v: number): Point => [center + u * pitch, foot + v * pitch];
    for (const [x, y, width] of [[-8.62, -2.88, .38], [-6.02, .1, .72], [-4.45, .05, .66], [-3, .19, .95],
        [-3.67, 1.57, .36], [-.35, 2.98, .47], [1.66, .9, .48], [3.38, 1.49, .19], [9.14, -3.43, .74]]) {
        const rim = Array.from({ length: 20 }, (_, i) => {
            const t = Math.PI * i / 19;
            return point(x + width * Math.cos(t), y + width * (.1 * Math.sin(3 * t) + .19 * Math.sin(t) + .16 * roll()));
        });
        const inner = rim.map(([a, b]): Point => [a, b - (.047 + .071 * roll()) * pitch]);
        stencil([...rim, ...inner.reverse()], '#e1cdbc');
    }
    const depth = Math.min(10, (ground - foot) / pitch - .12);
    for (let i = 0; i < 218; i++) {
        const x = roll() * 42 - 21;
        const y = .21 + (depth - .21) * roll() ** .62;
        const r = .009 + .04 * roll() ** 5;
        stencil([point(x - r, y), point(x - r, y - r), point(x + .83 * r, y - .61 * r),
            point(x + 1.15 * r, y + r), point(x, y + 1.49 * r)], i % 4 ? '#999290' : '#5c4330');
    }
}
