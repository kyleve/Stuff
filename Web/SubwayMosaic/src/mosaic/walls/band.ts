import type { ChurchPassage } from './church-catalog.ts';
import type { Partition } from './canal-partition.ts';
import type { TrackBays } from './trackside.ts';
import type { PlatformView } from './perspective.ts';
import type { PlatformStone } from './stone.ts';
import type { Directory } from './directory.ts';
import type { Underpass } from './underpass.ts';
import type { Bench } from './bench.ts';
import type { Vault } from './vault.ts';
import type { CaptionBays } from './caption-bays.ts';
import { indSquare, type BandLight, type Column, type PlatformLight, type UpperBond, type WallFinish, type WallLighting } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';
const black = '#17171a';

type Platform = {
    kind: 'platform';
    courses: number;
    // Keep the usual crop on the caption or the foot of the wall
    // until the full platform is selected.
    frame?: 'caption' | 'wall';
    stone?: PlatformStone;
    directory?: Directory;
    church?: ChurchPassage;
} & (
    | { bench?: Bench; view?: PlatformView; stairs?: never }
    | { stairs: Underpass; view: PlatformView; bench?: never }
);

export const polishedBand = { bandSurface: 'glazed', tubeHeight: 3.35 } as const;

export type Step = Column & {
    direction: 'up' | 'down';
    stagger: number;
};

// A repair can run on to the end of the wall, as at Classon, or
// replace just a few pieces in a single course. Count from the top.
type Repair = Column & (
    | { edge: string; fill: string }
    | { course: number | 'top' | 'bottom' | 'full'; count: number; color: string }
);

type Border = {
    edge?: string | null;
    step?: Step;
    repairs?: readonly Repair[];
} & (
    | { gap?: number; beside?: never; endGap?: never; stop?: Column }
    | { beside: number; gap?: never; endGap?: number; stop?: never }
);

// Jay Street has two half courses along each side of the blue
// band. The outer one is black. Both run parallel to the platform.
type DoubleBorder = {
    edge: readonly [outer: string, inner: string];
    gap?: number;
    step?: never; repairs?: never; beside?: never; endGap?: never; stop?: never;
};

// Count the solid courses separately from the half-height edges.
// Photographs show the glaze as installed, including later replacements.
// https://www.nycsubway.org/wiki/IND_Station_Tile_Colors
export function band(title: string, file: string, fill: string, palette: number, options: {
    rows?: number; pitch?: number; grid?: 'square' | 'halfRow' | 'halfColumn' | 'longBrick' | 'concourseBrick';
    sides?: number | { left: number; right: number }; above?: number; below?: number; halfTiles?: boolean; repeat?: CaptionBays;
    vault?: Vault; aboveBand?: { bond: UpperBond; gap?: number };
    base?: Platform | TrackBays | Partition;
    reflection?: BandLight | PlatformLight; illumination?: WallLighting;
    glaze?: string; tubeHeight?: number; surface?: WallFinish<'track' | 'satin' | 'streaked'>; bandSurface?: WallFinish<'glazed' | 'satin' | 'streaked'>;
} & (Border | DoubleBorder) = {}) {
    const photo = file.startsWith('https:') ? file : commons + file;
    const { edge = black, ...details } = options;
    const edges = edge === null ? [] : typeof edge === 'string' ? [edge] : edge;
    return {
        title, photo, fill, palette, rows: 2, sides: 1, below: 0,
        pitch: indSquare, grid: 'square' as const, ...details,
        edges, edgeHeight: edges.length / 2,
    };
}
