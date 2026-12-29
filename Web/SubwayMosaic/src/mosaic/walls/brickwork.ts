import { brick } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';
import { jointOverlap, type WallContext, type WallSurface } from './geometry.ts';

// Locate the first brick on the wall, then follow the bond out to
// both edges of the crop. The midpoint of the long edge meets the
// end of the brick above it, even after the firing distortions.
export function brickwork(
    { crop, tile }: WallContext, first: View,
    { color, elevation, surface, rows = Infinity }: {
        color: string; elevation: number; surface?: WallSurface; rows?: number;
    },
) {
    const { x, y, width, height } = first;
    for (let row = 0; row < rows && y + row * height < crop.y + crop.height; row++) {
        const start = x + (row % 2) * width / 2;
        // The cap above and curb below have their own joint spacing.
        const rise = row ? 0 : jointOverlap;
        const depth = height + rise + (row + 1 === rows ? jointOverlap : 0);
        for (let i = Math.floor((crop.x - start) / width); start + i * width < crop.x + crop.width; i++) {
            tile(brick(start + i * width, y + row * height - rise, width, depth), color, elevation, surface);
        }
    }
}
