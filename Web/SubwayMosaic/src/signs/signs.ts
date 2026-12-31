import type { StreetArtwork } from '../streets/corner.ts';
import type { Lighting } from '../rendering/lighting.ts';
import type { BaySign } from './bay/bay-art.ts';
import type { Design } from '../mosaic/design.ts';

export const families = {
    mosaic: 'Mosaic', station: 'Station', wayfinding: 'Wayfinding', lirr: 'LIRR', north: 'Metro-North',
};
export type Family = keyof typeof families;

export const placements = { entrance: 'Entrance', platform: 'Platform', column: 'Column' };
export const bearings = { '←': 'Left', '↖': 'Up left', '↑': 'Up', '↗': 'Up right', '→': 'Right', '↘': 'Down right', '↓': 'Down', '↙': 'Down left', '': 'No arrow' };
export const rowTypes = { trains: 'Trains', exit: 'Exit', transfer: 'Transfer', text: 'Text' };

export interface StationSign {
    kind: 'station';
    placement: keyof typeof placements;
    name: string;
    detail: string;
    routes: string;
    accessible: boolean;
    elevator: string;
    wear: number;
    lighting?: Lighting;
}

export interface WayRow {
    arrow: keyof typeof bearings;
    type: keyof typeof rowTypes;
    routes: string;
    text: string;
    accessible: boolean;
}
export interface Wayfinding {
    kind: 'wayfinding';
    rows: WayRow[];
    wear: number;
    lighting?: Lighting;
}
export interface RailSign {
    kind: 'lirr' | 'north';
    name: string;
    band: string;
    italic: boolean;
    left: string;
    right: string;
    wear: number;
    lighting?: Lighting;
}

export type TransitSign = (StationSign | Wayfinding | RailSign) & { view?: 'model'; flat?: true };
export type Artwork = Design | TransitSign | BaySign | StreetArtwork;

export interface ArtworkExample<T = Artwork> {
    name: string;
    design: T;
    source?: string;
    photoUrl?: string;
    stop?: string;
    note?: string;
    attribution?: { era: string; designer: string };
}

export function isFlat(design: Artwork) {
    return 'flat' in design && design.flat === true;
}

// The same trunk colors apply to route discs on entrances and transfers.
// https://data.ny.gov/Transportation/MTA-Colors/3uhz-sej2
export const routeGroups = [
    ['123', '#d82233'], ['456', '#009952'], ['7', '#9a38a1'], ['ACE', '#0062cf'],
    ['BDFM', '#eb6800'], ['G', '#799534'], ['JZ', '#8e5c33'], ['LS', '#7c858c'],
    ['NQRW', '#f6bc26'], ['T', '#008eb7'],
];

export function routeColor(route: string) {
    return routeGroups.find(([group]) => group.includes(route))?.[1] ?? '#7c858c';
}
