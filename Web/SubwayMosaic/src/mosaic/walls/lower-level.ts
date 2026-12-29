import { rectangle } from '../../rendering/geometry.ts';
import { indSquare as pitch, wallTile, type Wall, type WallSubject } from './geometry.ts';
import { stoneBase } from './stone.ts';

// Across the tracks a single course separates the small 42 from the
// band. On the platform the much larger glass panel touches it.
// https://www.nycsubway.org/perl/show?26345
// https://www.nycsubway.org/perl/show?95451
export function lowerLevel(id: 'lower42' | 'lowerTrack42', { sign, bounds }: WallSubject): Wall {
    const track = id === 'lowerTrack42';
    const grid = 'upright';
    const { height } = wallTile({ grid, pitch });
    const y = sign.y - (track ? 3 : 2) * height;
    const margin = (track ? 6 : 3) * pitch;
    const bottom = bounds.y + bounds.height + height;
    return {
        grid, pitch,
        area: { x: bounds.x - margin, y, width: bounds.width + margin * 2, height: bottom - y },
        draw(context) {
            const { crop, tile } = context;
            const top = y + .5 * height;
            const first = Math.floor((crop.x - sign.x) / pitch);
            for (let i = first; sign.x + i * pitch < crop.x + crop.width; i++) {
                const x = sign.x + i * pitch;
                tile(rectangle(x, top + .25 * height, pitch, height), track ? '#2c2942' : '#573553');
            }
            // The black coping is laid horizontally, with two pieces
            // spanning three of the purple uprights.
            for (const edge of [top, top + 1.25 * height]) {
                const start = Math.floor((crop.x - sign.x) / height);
                for (let j = start; sign.x + j * height < crop.x + crop.width; j++) {
                    tile(rectangle(sign.x + j * height, edge, height, .25 * height), '#151318');
                }
            }
            stoneBase(context, pitch);
        },
    };
}
