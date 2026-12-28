import type { Point } from '../../rendering/geometry.ts';
import type { WallContext } from './geometry.ts';
import type { Projection } from './perspective.ts';
import { pavingSlabs } from './stone.ts';

export const edge = 30.6;
export const platformHeight = 10.5;
const offset = 3;
const depth = 5.5;
const width = 2 * depth;
const step = width / 20;

// The yellow panels run lengthwise. Each has ten staggered rows
// of truncated domes between the painted lip and the paving.
// https://commons.wikimedia.org/wiki/File:W4_wall_corrosion.jpg
export function platformEdge(view: Projection, finish?: 'painted') {
    const { project, middle, distance, pitch } = view;
    const lip = project(0, platformHeight, edge)[1];
    return {
        lip,
        draw(context: WallContext) {
            const { crop, tile } = context;
            const end = crop.y + crop.height;
            if (lip > end) return;
            const scale = pitch * distance / (distance - edge);
            const origin = middle + scale * offset;
            const first = Math.floor((crop.x - origin) / (scale * width));
            for (let i = first; origin + i * scale * width < crop.x + crop.width; i++) {
                const at = (u: number, z: number) => project(i * width + offset + u, platformHeight, edge + z);
                tile([at(0, 0), at(width, 0), at(width, .32), at(0, .32)], '#ffcb3a', .67, 'plaster');
                if (finish === 'painted') continue;
                tile([at(0, .32), at(width, .32), at(width, depth), at(0, depth)], '#f2b444', .7, 'paving');
                for (let row = 0; row < 10; row++) {
                    const z = edge + .55 + row * .515;
                    if (project(0, platformHeight + .06, z - .15)[1] > end) break;
                    for (let j = 0; j < 20; j++) {
                        const u = i * width + offset + step * (j + (row % 2 ? .75 : .25));
                        if (project(u + .15, platformHeight, z - .15)[0] < crop.x ||
                            project(u - .15, platformHeight, z - .15)[0] > crop.x + crop.width) continue;
                        stud(context, view, u, z);
                    }
                }
            }
            // In December 1971 only a narrow band of yellow paint
            // separated the station paving from the drop.
            // https://www.nycsubway.org/perl/show?5675
            pavingSlabs(context, view, edge + (finish === 'painted' ? .32 : depth), platformHeight);
        },
    };
}

function stud({ tile }: WallContext, { project }: Projection, x: number, z: number) {
    const cap = (radius: number, y: number) => Array.from({ length: 10 }, (_, i): Point => {
        const a = i * Math.PI / 5;
        return project(x + radius * Math.cos(a), platformHeight + y, z + radius * Math.sin(a));
    });
    tile(cap(.146, 0), '#ad6d22', .73, 'plaster');
    tile(cap(.109, .031), '#ffec97', .94, 'plaster');
}
