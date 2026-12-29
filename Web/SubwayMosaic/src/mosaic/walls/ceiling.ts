import { rectangle } from '../../rendering/geometry.ts';
import { paintedWall, type WallContext } from './geometry.ts';

// Cutting a pipe at the edge of the picture changes its center,
// finish and the slope of its uneven edges. Lay complete lengths
// from the sign outwards. The crop only determines how many we need.
export function ceilingPanels(
    { crop, sign, tile }: WallContext, bottom: number, color: string, elevation: number,
    fittings?: (x: number, width: number) => void,
) {
    const width = 108;
    const origin = sign.x + (sign.width - width) / 2;
    const first = Math.floor((crop.x - origin) / width);
    for (let i = first; origin + i * width < crop.x + crop.width; i++) {
        const x = origin + i * width;
        for (let y = bottom; y > crop.y; y -= width) {
            tile(rectangle(x, y - width, width, width), color, elevation, paintedWall);
        }
        fittings?.(x, width);
    }
}
