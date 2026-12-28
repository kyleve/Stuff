import type { Point, Polygon } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';

// All cuts share the tablet's coordinate system. The wall can extend beyond
// the visible crop, but moving that crop must never shift the tile courses.
export type WallTile = (shape: Polygon, color: string, elevation?: number) => void;

export interface Wall {
    area: View;
    pitch: number;
    grid: 'square' | 'brick' | 'upright';
    draw?: (context: WallContext) => void;
}

// The pitch is the short edge. Export margins measure whole rows,
// including the tall, narrow tiles in the 179 St passages.
export function wallTile({ grid, pitch }: Pick<Wall, 'grid' | 'pitch'>) {
    return { width: grid === 'brick' ? 2 * pitch : pitch, height: grid === 'upright' ? 1.5 * pitch : pitch };
}

export interface WallSubject {
    sign: View;
    bounds: View;
    text: string;
    line2?: string;
    badge?: string;
}

export interface WallContext extends WallSubject {
    area: View;
    crop: View;
    tile: WallTile;
    // Painted remnants continue over grout without a bevel of their own.
    stencil: (shape: Polygon, color: string) => void;
    white: string;
}

export function disc(x: number, y: number, r: number) {
    const steps = r > 5 ? 40 : 10;
    return Array.from({ length: steps }, (_, i): Point =>
        [x + r * Math.cos(2 * Math.PI * i / steps), y + r * Math.sin(2 * Math.PI * i / steps)]);
}
