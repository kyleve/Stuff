import { indSquare, type BandLight } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';
const black = '#17171a';
export const polishedBand = { bandSurface: 'glazed', tubeHeight: 3.35 } as const;

// Measure the first turn from the right edge of the name. The
// opposite border follows several full columns later.
export interface Step {
    direction: 'up' | 'down';
    after: number;
    stagger: number;
}

// Count the solid courses separately from the two half-height edges.
// Photographs show the glaze as installed, including later replacements.
// https://www.nycsubway.org/wiki/IND_Station_Tile_Colors
export function band(title: string, file: string, fill: string, palette: number, options: {
    rows?: number; edge?: string | null; pitch?: number; grid?: 'square' | 'halfRow' | 'longBrick';
    sides?: number; below?: number; halfTiles?: boolean; repeat?: number;
    step?: Step; reflection?: BandLight;
    glaze?: string; tubeHeight?: number; surface?: 'track'; bandSurface?: 'glazed';
} & ({ gap?: number; beside?: never } | { beside: number; gap?: never }) = {}) {
    const photo = file.startsWith('https:') ? file : commons + file;
    const { edge = black, ...details } = options;
    return {
        title, photo, fill, palette, rows: 2, sides: 1, below: 0,
        pitch: indSquare, grid: 'square' as const, ...details,
        edge: edge ?? black, edgeHeight: edge === null ? 0 : .5,
    };
}
