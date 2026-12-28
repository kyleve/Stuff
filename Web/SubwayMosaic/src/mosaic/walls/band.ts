import type { TrackBays } from './trackside.ts';
import type { PlatformStone } from './stone.ts';
import type { Directory } from './directory.ts';
import type { Bench } from './bench.ts';
import type { Vault } from './vault.ts';
import type { CaptionBays } from './caption-bays.ts';
import { indSquare, type BandLight, type PlatformLight, type WallLighting } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';
const black = '#17171a';
export const polishedBand = { bandSurface: 'glazed', tubeHeight: 3.35 } as const;

// Count from the nearer end of the name. As the user edits it, a
// turn before the first letter stays put and one after the last follows it.
export type Column = { before: number } | { after: number };

export type Step = Column & {
    direction: 'up' | 'down';
    stagger: number;
};

// A repair can run on to the end of the wall, as at Classon, or
// replace just a few pieces in a single course. Count from the top.
type Repair = Column & (
    | { edge: string; fill: string }
    | { course: number | 'top' | 'bottom'; count: number; color: string }
);

// Count the solid courses separately from the two half-height edges.
// Photographs show the glaze as installed, including later replacements.
// https://www.nycsubway.org/wiki/IND_Station_Tile_Colors
export function band(title: string, file: string, fill: string, palette: number, options: {
    rows?: number; edge?: string | null; pitch?: number; grid?: 'square' | 'halfRow' | 'longBrick' | 'concourseBrick';
    sides?: number | { left: number; right: number }; above?: number; below?: number; halfTiles?: boolean; repeat?: CaptionBays;
    vault?: Vault;
    base?: { kind: 'platform'; courses: number; bench?: Bench; stone?: PlatformStone; directory?: Directory } | TrackBays;
    step?: Step; reflection?: BandLight | PlatformLight; illumination?: WallLighting;
    repairs?: readonly Repair[];
    glaze?: string; tubeHeight?: number; surface?: 'track'; bandSurface?: 'glazed';
} & (
    | { gap?: number; beside?: never; endGap?: never; stop?: Column }
    | { beside: number; gap?: never; endGap?: number; stop?: never }
) = {}) {
    const photo = file.startsWith('https:') ? file : commons + file;
    const { edge = black, ...details } = options;
    return {
        title, photo, fill, palette, rows: 2, sides: 1, below: 0,
        pitch: indSquare, grid: 'square' as const, ...details,
        edge: edge ?? black, edgeHeight: edge === null ? 0 : .5,
    };
}
