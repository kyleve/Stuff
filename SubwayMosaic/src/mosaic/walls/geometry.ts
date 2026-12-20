import type { Polygon } from '../../rendering/geometry.ts';
import type { View } from '../layout.ts';

// All cuts share the tablet's coordinate system. The wall can extend beyond
// the visible crop, but moving that crop must never shift the tile courses.
export type WallTile = (shape: Polygon, color: string, elevation?: number) => void;

export interface WallSubject {
    sign: View;
    bounds: View;
    text: string;
    badge?: string;
}

export interface WallContext extends WallSubject {
    area: View;
    crop: View;
    tile: WallTile;
    white: string;
}
