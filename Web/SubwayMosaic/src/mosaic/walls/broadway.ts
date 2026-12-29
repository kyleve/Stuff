import { glassTile, type PlaceTile } from '../../rendering/geometry.ts';
import { bay, broadwaySize, frieze, ornament, upright, whiteCourses } from '../broadway.ts';
import { broadway, colorsFor, type Design } from '../design.ts';
import type { Wall, WallSubject } from './geometry.ts';

// The historic panel contains the entire center bay and its two
// neighbors. With lettering, two copies of that center bay move
// outwards to leave room for the sign and any artwork below it.
export function broadwayWall({ bounds }: WallSubject, design: Design): Wall {
    const historic = design.tablet === 'panel';
    const height = historic ? broadwaySize.height : Math.max(116, bounds.height + 40);
    const scale = height / broadwaySize.height;
    const left = historic ? 0 : bounds.x - 116 * scale;
    const top = historic ? 0 : bounds.y + (bounds.height - height) / 2 - 3.5 * scale;
    const width = historic ? broadwaySize.width : bounds.width + 2 * (bounds.x - left);
    const area = historic ? bounds : { x: left, y: top, width, height };
    const colors = colorsFor(historic || design.tablet === 'broadway' ? design : broadway);
    const finish = { surface: 'smalti', glass: glassTile(scale, .059) } as const;
    return {
        area, grid: 'uprightBrick', pitch: upright * scale,
        draw({ tile, white, crop }) {
            const place: PlaceTile = (points, material, elevation) => {
                const shape = points.map(([x, y]): [number, number] => [left + x * scale, top + y * scale]);
                if (material === 'porcelain') tile(shape, white);
                else tile(shape, colors[material], elevation, finish);
            };
            const x = Math.floor((crop.x - left) / (scale * upright));
            const end = Math.ceil((crop.x + crop.width - left) / (scale * upright));
            // Carry the outermost vertical bricks past the crop so
            // adding a margin cannot change the length of a visible one.
            const start = Math.min(-1, Math.floor((crop.y - top) / (scale * upright)) - 2);
            const bottom = Math.max(38, Math.ceil((crop.y + crop.height - top) / (scale * upright)) + 2);
            whiteCourses(x, end, start, 1, place);
            whiteCourses(x, end, 37, bottom, place);
            const sides = historic ? [[x, 0], [60, end]] : [[x, end]];
            for (const [first, last] of sides) {
                whiteCourses(first, last, 4, 35, place);
                frieze(Math.floor(first * upright), Math.ceil(last * upright), place);
            }
            if (!historic) {
                ornament(bay / 2, place);
                ornament(width / scale - bay / 2, place);
            }
        },
    };
}
