import { highLandings } from './high-landing-catalog.ts';
import { passagePitch as pitch } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';

// Installed frame widths count toward the tightest wall crop.
export const courtRim = .155;
export const woodhavenRim = .5;

const ramp = {
    glaze: '#d6d4d3', tubeHeight: .3, grid: 'halfRow',
    surface: 'satin',
} as const;

const opposite = {
    ...ramp, glaze: '#e7dcd6',
    reflection: { target: 'rail', course: .79, falloff: 1.21, slope: -.054 },
    illumination: {
        ambient: .14,
        key: { x: 4.2, y: 3, spreadX: 15, spreadY: 14, color: [.75, .69, .65] },
        fill: { x: -22, y: 1.5, spreadX: 12, spreadY: 16, color: [.39, .47, .65] },
    },
} as const;

const jamaica = {
    photo: 'https://www.nycsubway.org/perl/show?130080',
    glaze: '#efdfc4', surface: 'satin', tubeHeight: 2.5, above: 2.8, below: 1, sides: 1,
    reflection: {
        target: 'platform', tint: [1.08, .97, .77],
        main: { course: -.94, power: .84, slope: -.208, span: { center: -2.2, radius: 6.1 } },
    },
    illumination: {
        ambient: .046,
        key: { x: 6.3, y: 4.45, spreadX: 8.4, spreadY: 3.26, color: [.85, .87, .78] },
        fill: { x: 4.3, y: 13.5, spreadX: 20, spreadY: 5.95, color: [1.037, 1.125, 1.194] },
        // The floor is darkest where it meets the wall. A second
        // pool of light catches the yellow paint at the first post.
        bounce: { x: 1, y: 24.7, spreadX: 12.7, spreadY: 3.66, color: [2.03, 2.16, 2.21] },
    },
} as const;

export const landingWalls = {
    courtAvenue: {
        title: 'Court Sq · 45 Av', photo: commons + 'Court_Sq_Subway_td_(2019-04-11)_29_-_IND_Crosstown_Mezzanine.jpg',
        glaze: '#ece6dc', tubeHeight: .91, above: 1.87, below: 1.22, sides: courtRim, grid: 'halfRow',
    },
    courtRoad: {
        title: 'Court Sq · 45 Rd exit', photo: commons + 'Court_Sq_Subway_td_(2019-04-16)_16_-_IND_Crosstown_Mezzanine.jpg',
        glaze: '#eae1d4', tubeHeight: 1.1, above: 2.45, below: 1.22, sides: courtRim, grid: 'halfRow',
    },
    courtRoadRight: {
        ...opposite, title: 'Court Sq · 45 Rd on the ramp', above: 1.25, below: 1.2, sides: courtRim,
        photo: commons + 'Court_Sq_Subway_td_(2019-04-16)_20_-_IND_Crosstown_Mezzanine.jpg',
    },
    courtRamp: {
        ...ramp, title: 'Court Sq · Ramp to the 7', above: 3.6, below: 13.45, sides: 13.3, followArtwork: true,
        reflection: { target: 'rail', course: .86, falloff: 1.15, slope: .043 },
        // On the white courses a warm pool peaks to the left of the
        // tablet. Cooler light enters from the stairs to the 7.
        illumination: {
            ambient: .06,
            key: { x: -5.4, y: 2, spreadX: 9.1, spreadY: 7.6, color: [.85, .79, .72] },
            fill: { x: 16.5, y: -4, spreadX: 14.3, spreadY: 13.5, color: [.60, .67, .76] },
        },
        photo: commons + 'Court_Sq_Subway_td_(2019-04-16)_22_-_IND_Crosstown_Mezzanine.jpg',
    },
    courtRampAcross: {
        ...opposite, title: 'Court Sq · Across the ramp', above: 3.6, below: 13.45, sides: 16.5, followArtwork: true,
        photo: commons + 'Court_Sq_Subway_td_(2019-04-16)_23_-_IND_Crosstown_Mezzanine,_IRT_Transfer.jpg',
    },
    vanAlstLanding: {
        title: '21 St · Landing', photo: commons + '21st_St–Van_Alst_IND_td_(2019-04-16)_04.jpg',
        glaze: '#ece3db', tubeHeight: .29, above: 2.64, below: .75,
    },
    sixtyFifthLanding: {
        title: '65 St · Stairs', photo: commons + 'Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-1.jpg',
        glaze: '#e5ded4', tubeHeight: 1.6, above: .25, below: .25,
    },
    steinwayManhattan: {
        title: 'Steinway St · Manhattan stairs', photo: 'https://www.nycsubway.org/perl/show?130079',
        glaze: '#ebdcc7', surface: 'satin', tubeHeight: 1.66, above: 2.2, below: 1.2, sides: 1.2,
        reflection: {
            target: 'platform', tint: [1.12, 1, .67],
            spot: { shape: 'strip', center: -3.69, course: 1.73, spreadX: 1.36, spreadY: 1.54, power: 1.55 },
            porcelain: { course: 3.92, slope: -.32, power: .9, span: { center: 6.49, radius: .52 } },
        },
        illumination: {
            ambient: .20,
            key: { x: -1, y: 3.62, spreadX: 13, spreadY: 2.64, color: [.76, .75, .64] },
            fill: { x: 2, y: 7.6, spreadX: 9.2, spreadY: 3.54, color: [.37, .45, .64] },
        },
    },
    steinwayJamaica: { ...jamaica, title: 'Steinway St · Jamaica close-up' },
    steinwayStairwell: { ...jamaica, title: 'Steinway St · Jamaica stairwell' },
    nassauLanding: {
        title: 'Nassau Av · Conduit', photo: commons + 'Brooklyn_Directional_Tile.JPG',
        glaze: '#e4dbc6', tubeHeight: .37, above: 2, below: .85,
    },
    woodhavenLanding: {
        title: 'Woodhaven Blvd · Under the stairs', photo: commons + '60th_Avenue_92nd_Street_Directional_Mosaic.jpg',
        glaze: '#dfd4c1', tubeHeight: 1.17, above: 2.45, below: 2.14, sides: woodhavenRim, followArtwork: true, grid: 'halfRow',
    },
    greenpointLanding: {
        title: 'Greenpoint Av · Crossover', photo: commons + 'Greenpoint_Av_mezzanine_vc.jpg',
        glaze: '#f2d9bd', tubeHeight: .58, above: 2.55, below: 1,
        fixture: {
            kind: 'tubes', height: 1.86 * pitch, period: 11 * pitch, gap: 2.06 * pitch,
            radius: .114 * pitch, separation: .29 * pitch, offset: 3.54 * pitch,
        },
        reflection: { target: 'rail', course: .06, falloff: 2.6 },
    },
    ...highLandings,
} as const;

export type LandingWall = keyof typeof landingWalls;

export function isLandingWall(key: string): key is LandingWall {
    return Object.hasOwn(landingWalls, key);
}
