import { passagePitch as pitch } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';

const ramp = {
    glaze: '#d6d4d3', tubeHeight: .3, grid: 'halfRow',
    reflection: { course: .86, falloff: 1.15, slope: .043 },
} as const;

export const landingWalls = {
    courtAvenue: {
        title: 'Court Sq · 45 Av', photo: commons + 'Court_Sq_Subway_td_(2019-04-11)_29_-_IND_Crosstown_Mezzanine.jpg',
        glaze: '#ece6dc', tubeHeight: .91, above: 1.87, below: 1.22, grid: 'halfRow',
    },
    courtRoad: {
        title: 'Court Sq · 45 Rd exit', photo: commons + 'Court_Sq_Subway_td_(2019-04-16)_16_-_IND_Crosstown_Mezzanine.jpg',
        glaze: '#eae1d4', tubeHeight: 1.1, above: 2.45, below: 1.22, grid: 'halfRow',
    },
    courtRoadRight: {
        ...ramp, title: 'Court Sq · 45 Rd on the ramp', above: 1.25, below: 1.2,
        photo: commons + 'Court_Sq_Subway_td_(2019-04-16)_20_-_IND_Crosstown_Mezzanine.jpg',
    },
    courtRamp: {
        ...ramp, title: 'Court Sq · Ramp to the 7', above: 3.6, below: 13.45, sides: 13.3, followArtwork: true,
        photo: commons + 'Court_Sq_Subway_td_(2019-04-16)_22_-_IND_Crosstown_Mezzanine.jpg',
    },
    vanAlstLanding: {
        title: '21 St · Landing', photo: commons + '21st_St–Van_Alst_IND_td_(2019-04-16)_04.jpg',
        glaze: '#ece3db', tubeHeight: .29, above: 2.64, below: .75,
    },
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
        glaze: '#dfd4c1', tubeHeight: 1.17, above: 2.45, below: 2.14, followArtwork: true, grid: 'halfRow',
    },
    greenpointLanding: {
        title: 'Greenpoint Av · Crossover', photo: commons + 'Greenpoint_Av_mezzanine_vc.jpg',
        glaze: '#f2d9bd', tubeHeight: .58, above: 2.55, below: 1,
        fixture: {
            kind: 'tubes', height: 1.86 * pitch, period: 11 * pitch, gap: 2.06 * pitch,
            radius: .114 * pitch, separation: .29 * pitch, offset: 3.54 * pitch,
        },
        reflection: { course: .06, falloff: 2.6 },
    },
} as const;

export type LandingWall = keyof typeof landingWalls;

export function isLandingWall(key: string): key is LandingWall {
    return Object.hasOwn(landingWalls, key);
}
