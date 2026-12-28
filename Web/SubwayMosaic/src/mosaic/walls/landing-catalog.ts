import { passagePitch as pitch } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';

export const landingWalls = {
    sixtyFifthLanding: {
        title: '65 St · Stairs', photo: commons + 'Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-1.jpg',
        glaze: '#e5ded4', tubeHeight: 1.6, above: .25, below: .25,
    },
    nassauLanding: {
        title: 'Nassau Av · Conduit', photo: commons + 'Brooklyn_Directional_Tile.JPG',
        glaze: '#e4dbc6', tubeHeight: .37, above: 2, below: .85,
    },
    woodhavenLanding: {
        title: 'Woodhaven Blvd · Under the stairs', photo: commons + '60th_Avenue_92nd_Street_Directional_Mosaic.jpg',
        glaze: '#dfd4c1', tubeHeight: 1.17, above: 2.45, below: 2.14,
    },
    greenpointLanding: {
        title: 'Greenpoint Av · Crossover', photo: commons + 'Greenpoint_Av_mezzanine_vc.jpg',
        glaze: '#f2d9bd', tubeHeight: .58, above: 2.55, below: 1,
        fixture: {
            kind: 'tubes', height: 1.86 * pitch, period: 11 * pitch, gap: 2.06 * pitch,
            radius: .114 * pitch, separation: .29 * pitch, offset: 3.54 * pitch,
            reflection: { course: .06, falloff: 2.6 },
        },
    },
} as const;

export type LandingWall = keyof typeof landingWalls;

export function isLandingWall(key: string): key is LandingWall {
    return Object.hasOwn(landingWalls, key);
}
