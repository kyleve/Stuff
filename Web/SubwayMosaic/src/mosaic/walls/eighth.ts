import { recess } from './arches.ts';
import type { EighthWall } from './eighth-catalog.ts';
import { marker } from './eighth-marker.ts';
import { indSquare as pitch, type Wall, type WallSubject } from './geometry.ts';
import { stoneBase } from './stone.ts';

// These side platforms have no colored stripe. The only trim is
// the black frame around each tablet, five wall squares high.
export function localPlatform({ bounds }: WallSubject): Wall {
    return { area: bounds, grid: 'square', pitch, draw: context => stoneBase(context, pitch) };
}

export function eighthWall(id: EighthWall, subject: WallSubject): Wall {
    if (id === 'overlookArch' || id === 'fortWashington' || id === 'heightsExit') return recess(subject, id);
    const { bounds, sign } = subject;
    const space = id === 'dyckman' ? 5 : 7;
    return {
        area: {
            x: bounds.x - space * pitch, y: bounds.y - 2 * pitch,
            width: bounds.width + 2 * space * pitch, height: bounds.height + 4 * pitch,
        },
        grid: 'square', pitch, draw(context) {
            const x = sign.x - (id === 'dyckman' ? 2.5 : 4.5) * pitch;
            marker(context, id, x, sign.y);
            marker(context, id, sign.x + sign.width + (sign.x - x), sign.y);
            stoneBase(context, pitch);
        },
    };
}
