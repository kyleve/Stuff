import { canarsieWalls, trackWalls } from './canarsie-catalog.ts';
import { eighthWalls } from './eighth-catalog.ts';
import { midtownWalls } from './midtown-catalog.ts';
import { museumWalls } from './museum-catalog.ts';
import type { BandLight, MountedFixture, PlatformLight, TubeRail, WallFinish, WallLighting } from './geometry.ts';
import type { Vault } from './vault.ts';
import { landingWalls } from './landing-catalog.ts';
import { indWalls } from './ind-catalog.ts';
import { vintageWalls } from './vintage-catalog.ts';
import { lostWalls } from './lost-catalog.ts';
import { platformWalls } from './platform-catalog.ts';
import { originalWalls } from './original-catalog.ts';
import type { Design, HistoricTablet, MosaicLook } from '../design.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';
const subway = 'https://www.nycsubway.org/perl/show?';

const expressWalls = {
    columbusCircle: { title: 'Columbus Circle · Inlaid band', photo: commons + '59th_Street_NYC_subway_tilework.jpg', glaze: '#f2e1c5' },
    portAuthority: { title: '42 St · Inlaid band', photo: subway + '67546', glaze: '#e4dfd5' },
};
export type ExpressWall = keyof typeof expressWalls;

export function isExpressWall(id: string): id is ExpressWall {
    return Object.hasOwn(expressWalls, id);
}

const prince = {
    badge: 'P', pairedInitials: true,
    base: {
        kind: 'platform', frame: 'caption',
        view: { distance: 57, paving: '#807963', eyeHeight: 18.4, light: 'diffuse' },
    },
    // The tubes break up on the white course between the pendants,
    // above the miter. A warmer bounce reaches the lettering below.
    // https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG
    reflection: {
        target: 'platform', tint: [.97, .99, 1.06], nearTubeSeparation: .21,
        main: { course: -1.42, heightScale: 1.34, power: 6.8, slope: -.018, span: { center: .12, radius: 3.5 } },
        second: { course: -1.42, heightScale: 1.35, power: 3, slope: -.003, span: { center: -.31, separation: 13.9, radius: 1.93 } },
    },
    illumination: {
        ambient: .235,
        key: { x: -2.9, y: -3.7, spreadX: 7.45, spreadY: 2.73, color: [.51, .58, .66] },
        fill: { x: -2.9, y: 6.6, spreadX: 23.5, spreadY: 3.1, color: [.8, .86, 1] },
        bounce: { x: 1.1, y: .16, spreadX: 10.4, spreadY: 1.79, color: [.28, .19, .064] },
    },
} as const;

export const backgrounds = {
    plain: { title: 'Plain tile', photo: '' },
    broadway: {
        title: '72 St · Broadway', photo: commons + '72nd_Street_IRT_Broadway_001.JPG',
        glaze: '#f1f2f1', tubeHeight: 4.14, base: { kind: 'platform', frame: 'caption' },
        reflection: {
            target: 'platform', nearTubeSeparation: .26,
            main: { course: 3.91, power: 1.99, slope: -.02, heightScale: .55,
                span: { center: .17, separation: 40.53, radius: 8.61 } },
        },
        illumination: {
            ambient: .273,
            key: { x: -7.12, y: 1.16, spreadX: 4.01, spreadY: 6.72, color: [.433, .47, .492] },
            fill: { x: 7.38, y: 1.11, spreadX: 4.03, spreadY: 6.68, color: [.447, .463, .486] },
            bounce: { x: .23, y: 4.7, spreadX: 18.4, spreadY: 2.06, color: [.218, .214, .207] },
            shade: { y: -3.58, radius: .62, transmission: [.403, .391, .373] },
        },
    },
    astor: { title: 'Astor Place', photo: commons + 'Astor_Place_IRT_009.JPG' },
    bleecker: { title: 'Bleecker St', glaze: '#ece9dd', photo: commons + 'IRT_Lexington_Bleecker_Street.jpg' },
    wallGreen: {
        title: 'Wall St · Green band', photo: commons + 'Wall_Street_Mosaic_Tile_002.jpg',
        glaze: '#fcf5e9', surface: 'satin', base: { kind: 'platform', frame: 'caption' },
        reflection: {
            target: 'platform', tint: [.97, 1, 1.05], nearTubeSeparation: .14,
            main: { course: 7.15, power: 3.23, slope: -.012, span: { center: -.64, separation: 17.76, radius: 3.32 } },
            second: { course: 6.67, power: 1.69, slope: -.008, span: { center: .15, separation: 9.81, radius: 1.43 } },
        },
        illumination: {
            ambient: .285,
            key: { x: 6.47, y: 2.7, spreadX: 5.87, spreadY: 5.5, color: [.87, .93, 1.08] },
            fill: { x: -7.85, y: 2.5, spreadX: 5.51, spreadY: 5.47, color: [.81, .79, .83] },
            bounce: { x: -.12, y: -4.6, spreadX: 6.49, spreadY: 2.58, color: [.31, .21, .12] },
        },
    },
    stockade: {
        title: 'Wall St · Stockade', photo: commons + 'Wall_Street_IRT_003.JPG',
        glaze: '#faf5ee', surface: 'satin', base: { kind: 'platform', frame: 'caption' },
        reflection: {
            target: 'platform', tint: [1, .99, 1.06], nearTubeSeparation: .22,
            main: { course: 6.72, power: 2.36, slope: .015, span: { center: -.27, separation: 10.76, radius: 3.2 } },
            second: { course: 6.37, power: 3.28, slope: .011, span: { center: -.12, separation: 20.74, radius: 3.67 } },
        },
        illumination: {
            ambient: .237,
            key: { x: -2.35, y: -5.83, spreadX: 3.81, spreadY: 5.76, color: [1.04, .89, .78] },
            fill: { x: 6.24, y: 2.76, spreadX: 6.63, spreadY: 4.83, color: [.6, .64, .8] },
            bounce: { x: -8.44, y: 1.27, spreadX: 5.25, spreadY: 6.45, color: [.62, .64, .73] },
        },
    },
    city: { title: 'Old City Hall', glaze: '#b47b56', photo: commons + 'City_Hall_subway_NYC_3109146936_a4c41446bc.jpg' },
    prince: {
        ...prince, title: 'Prince St', photo: commons + 'Prince_Street_BMT_002.JPG',
        defaultLook: 'illustration',
    },
    princeBench: {
        ...prince, title: 'Prince St · Bench', photo: commons + 'NYC_Subway_-_Prince_Street_Station_-_Sign_2.jpg',
        defaultLook: 'realistic',
        base: {
            ...prince.base,
            bench: { offset: 2.6, finish: 'flaked', timber: 'fourSeats' },
        },
    },
    canal: {
        title: 'Canal St', photo: commons + 'NYC,_Canal_St.jpg', glaze: '#f3eee5',
        reflection: {
            target: 'platform', tint: [.99, .97, 1.04], nearTubeSeparation: .214,
            main: { course: 1.32, heightScale: 1.23, power: 1.08, slope: -.036, span: { center: 7.7, radius: 8.7 } },
            second: { course: 1.84, heightScale: .92, power: .95, slope: -.02, span: { center: -8.7, radius: 3.13 } },
        },
        illumination: {
            ambient: .225,
            key: { x: 7.81, y: 1.44, spreadX: 6.14, spreadY: 2.35, color: [.64, .65, .72] },
            fill: { x: -.78, y: 4.47, spreadX: 12.5, spreadY: 3.45, color: [.55, .53, .48] },
            bounce: { x: -7.43, y: 3.2, spreadX: 3.6, spreadY: 2.3, color: [.25, .27, .31] },
        },
    },
    canalBridge: {
        title: 'Canal St · Manhattan Bridge', photo: subway + '1662', glaze: '#f7e9db',
        reflection: {
            target: 'platform', tint: [1.07, .99, .87], nearTubeSeparation: .218,
            main: { course: -1.21, heightScale: 1.27, power: 4.23, slope: .023, span: { center: 1.7, radius: 9.72 } },
        },
        illumination: {
            ambient: .34,
            key: { x: 3.34, y: -1.41, spreadX: 11.2, spreadY: 4.56, color: [.75, .64, .58] },
            fill: { x: -7.83, y: 3.55, spreadX: 11.34, spreadY: 5.04, color: [.44, .47, .57] },
        },
    },
    ...trackWalls,
    ...canarsieWalls,
    bushwickPier: { title: 'Bushwick · Pillar', blur: { below: .8, radius: .92 }, photo: commons + 'Bushwick_Avenue_Aberdeen_Street_Mosaic_Pillar.jpg' },
    cypress: { title: 'Cypress Av', photo: subway + '88860' },
    ...museumWalls,
    inwood: { title: '207 St · Before renovation', photo: subway + '115475', glaze: '#d5d3cc' },
    bridge175: { title: '175 St · Track wall', surface: 'track', photo: commons + 'IND_175th_Street_Platform.jpg', glaze: '#dfd8cb' },
    heightsGrilles: { title: '155–163 St · Ventilation grilles', photo: commons + '163rd_Street_Amsterdam_Avenue_Mosaic_Tile.jpg', glaze: '#e0d5c7' },
    sugarHill: { title: 'St Nicholas Av · White tile', photo: commons + 'IND_135th_Street_Mosaic_Name_Tablet.jpg', glaze: '#e0dad1' },
    uptownBrick: { title: '155 St · Brick stairwell', photo: subway + '70273', glaze: '#d0d4c5' },
    parkWest: { title: 'Central Park West', photo: commons + '103rd_Street_IND_8th_Avenue_Line_Mosaic_Name_Tablet.jpg', glaze: '#e9e3d8' },
    ...eighthWalls,
    ...expressWalls,
    lower42: { title: '42 St · Lower platform', photo: subway + '95451', glaze: '#d9c7aa' },
    lowerTrack42: { title: '42 St · Lower track wall', photo: subway + '26345', glaze: '#e1dcd2' },
    ...midtownWalls,
    ...indWalls,
    ...landingWalls,
    stairHall: { title: 'IND · White stairwell', glaze: '#e7ddcc', alias: 'Grand Concourse', photo: commons + 'Bedford_Pk_Blvd_IND_td_(2019-03-29)_04.jpg' },
    fifthLower: { title: 'Fifth Avenue · White tile', glaze: '#e6ddcf', photo: commons + '53rd_Street_(New_York,_New_York)_(46397989991).jpg' },
    fifthUpper: { title: 'Fifth Avenue · Red tile', glaze: '#a6291f', photo: commons + '5_Av_53_St_camera_vc.jpg' },
    jamaicaPlatform: { title: '179 St · Platform', glaze: '#d1c2a7', tubeHeight: 3.4, photo: 'https://forgotten-ny.com/wp-content/gallery/179/P1310425.jpg' },
    jamaicaPassage: { title: '179 St · Concourse', glaze: '#d6c6b9', photo: 'https://forgotten-ny.com/wp-content/uploads/2025/07/monastery1.jpg' },
    columbiaExit: {
        title: '116 St · Columbia exit', photo: commons + '116th_Street_Columbia_University_Mosaic_Tile.jpg',
        glaze: '#fff5e8', surface: 'satin',
        reflection: {
            target: 'platform', tint: [1.05, 1, .95], nearTubeSeparation: .128, polishedLetters: true,
            main: { course: 6.19, power: 3.29, heightScale: .76, slope: -.016 },
            second: { course: 5.95, power: .86, slope: -.008, span: { center: 1.3, radius: 6.3 } },
        },
        illumination: {
            ambient: .246,
            key: { x: 5.53, y: 3.12, spreadX: 4.5, spreadY: 4.42, color: [1, .92, .83] },
            fill: { x: -7.78, y: 2.11, spreadX: 5.85, spreadY: 4.8, color: [.81, .73, .68] },
            bounce: { x: 1.32, y: .31, spreadX: 8.83, spreadY: 1.92, color: [.37, .36, .34] },
        },
    },
    columbia: {
        title: '116 St · University seal', badge: '116', photo: commons + '116th_Street_Columbia_University_IRT_002.JPG',
        glaze: '#f5f0e8', surface: 'satin', base: { kind: 'platform', frame: 'caption' },
        fixture: { height: 39.5, period: 190, gap: 8.4, radius: 1.92, offset: -47 },
        reflection: {
            target: 'platform', tint: [.95, .97, 1.09], nearTubeSeparation: .147,
            main: { course: 3.75, power: 3.22, heightScale: 1.12, slope: -.022, span: { center: 0, radius: 2.73 } },
            second: { course: 4.14, power: .89, slope: -.022, span: { center: .42, radius: 2.02 } },
        },
        illumination: {
            ambient: .365,
            key: { x: 2.85, y: -2.32, spreadX: 6.4, spreadY: 4.76, color: [.64, .7, .83] },
            fill: { x: -8.15, y: .92, spreadX: 4.89, spreadY: 6.21, color: [.64, .69, .79] },
            bounce: { x: 2.37, y: 6.93, spreadX: 12.87, spreadY: 2.92, color: [.52, .49, .52] },
        },
    },
    caravels: {
        title: 'Columbus · Ships', photo: 'https://www.nycsubway.org/perl/show?7871',
        glaze: '#fff8e6', surface: 'satin', base: { kind: 'platform', frame: 'caption' },
        reflection: {
            target: 'platform', tint: [1, .93, .84], nearTubeSeparation: .09,
            main: { course: 1.68, power: 3.13, slope: -.012, span: { center: .43, separation: 11.86, radius: 2.9 } },
        },
        illumination: {
            ambient: .433,
            key: { x: -7.3, y: 2.01, spreadX: 5.42, spreadY: 5.12, color: [.58, .55, .53] },
            fill: { x: 7.12, y: 3.17, spreadX: 4.26, spreadY: 4.61, color: [.64, .68, .77] },
            bounce: { x: 4.23, y: -6.34, spreadX: 7.29, spreadY: 3.15, color: [.51, .46, .44] },
        },
    },
    columbus: {
        title: 'Columbus Circle · Number pier', badge: '59', photo: commons + 'Columbus_Circle_IRT_004.JPG',
        glaze: '#ecebeb', surface: 'satin', base: { kind: 'platform', frame: 'caption' },
        reflection: {
            target: 'platform', tint: [.95, .97, 1], nearTubeSeparation: .18,
            main: { course: 3.62, power: 1.1, slope: -.017, span: { center: -.08, radius: 16.1 } },
            second: { course: 4.09, power: .684, slope: -.012, span: { center: -2.98, radius: 14.4 } },
        },
        illumination: {
            ambient: .315,
            key: { x: -6.19, y: 1.8, spreadX: 12.41, spreadY: 6.3, color: [.257, .257, .272] },
            fill: { x: 6.87, y: 2.67, spreadX: 9.34, spreadY: 6.2, color: [.249, .244, .251] },
            bounce: { x: -1.21, y: 9.42, spreadX: 14.51, spreadY: 7.49, color: [.236, .23, .215] },
        },
    },
    circleBeam: {
        title: 'Columbus Circle', glaze: '#fff5eb', surface: 'satin', base: { kind: 'platform', frame: 'caption' },
        photo: commons + '2026-11-18_10_57_06_The_tile_sign_next_to_the_platform_of_the_59th_Street_-_Columbus_Circle_stop_on_the_IRT_Broadway_-_Seventh_Avenue_Line_in_Manhattan,_New_York_City,_New_York.jpg',
        reflection: {
            target: 'platform', tint: [1.04, .98, .91], nearTubeSeparation: .165,
            main: { course: 3.46, power: .89, slope: .023, span: { center: 1.03, radius: 3.83 } },
            second: { course: 4.24, power: .54, slope: .029, span: { center: 1.42, radius: 3.14 } },
        },
        illumination: {
            ambient: .225,
            key: { x: -7.6, y: -2.4, spreadX: 4.1, spreadY: 5.16, color: [.88, .93, 1.06] },
            fill: { x: -.31, y: 7.16, spreadX: 11.94, spreadY: 3.92, color: [.54, .49, .46] },
            bounce: { x: 10.13, y: 1.61, spreadX: 3.37, spreadY: 4.87, color: [.74, .62, .51] },
        },
    },
    spring1904: {
        title: 'Spring St · Lafayette St', badge: 'S', photo: commons + 'Spring_Street_IRT_001.JPG',
        glaze: '#f3eee4', surface: 'satin',
        base: {
            kind: 'platform', frame: 'caption',
            view: { distance: 65, paving: '#6a5a56', eyeHeight: 14.1, light: 'diffuse' },
            bench: { offset: -1.1, finish: 'mahogany', timber: 'divided' },
        },
        fixture: { height: 30.5, period: 127, gap: 8, radius: 1.87 },
        reflection: {
            target: 'platform', tint: [1, .99, 1.046], nearTubeSeparation: .22,
            main: { course: 3.39, power: 1.63, slope: -.016, heightScale: 1.24, span: { center: 0, separation: 22.6, radius: 4.2 } },
            second: { course: 4.03, power: 1.2, slope: .004, span: { center: -.51, separation: 8.4, radius: 4.37 } },
        },
        illumination: {
            ambient: .31,
            key: { x: -5.88, y: -2.6, spreadX: 6.35, spreadY: 6.45, color: [.64, .69, .84] },
            fill: { x: 6.4, y: 1.65, spreadX: 5.84, spreadY: 6.13, color: [.79, .77, .81] },
            bounce: { x: 1.62, y: -4.55, spreadX: 5.12, spreadY: 3.46, color: [.58, .48, .41] },
        },
    },
    springExit: {
        title: 'Spring St · Exit arrow', photo: commons + 'SpringmosaicDWN.JPG', glaze: '#f2e1ce', surface: 'satin',
        reflection: {
            target: 'platform', tint: [1.07, 1, .92], nearTubeSeparation: .24, polishedLetters: true,
            main: { course: -1.14, power: 2.67, heightScale: 1.43, slope: .017, span: { center: 2.86, radius: 7.66 } },
            second: { course: .91, power: 1.52, heightScale: 1.23, slope: .013, span: { center: 1.84, radius: 4.84 } },
        },
        illumination: {
            ambient: .28,
            key: { x: 4.66, y: -3.3, spreadX: 5.63, spreadY: 6.19, color: [.88, .77, .89] },
            fill: { x: -3.91, y: -2.07, spreadX: 6.92, spreadY: 4.99, color: [.72, .75, .78] },
            bounce: { x: .81, y: 7.29, spreadX: 7.63, spreadY: 4.71, color: [.4, .35, .29] },
        },
    },
    ...originalWalls,
    sheridan: {
        title: 'Christopher St', photo: commons + 'Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg', glaze: '#f2eae2',
        surface: 'satin',
        base: {
            kind: 'platform', frame: 'caption',
            view: { distance: 48, paving: '#70594a', eyeHeight: 14.2, light: 'diffuse' },
            bench: { offset: -1.9, finish: 'mahogany', timber: 'fullBack' },
        },
        reflection: {
            target: 'platform', tint: [1.04, 1, .91], nearTubeSeparation: .18,
            main: { course: .39, heightScale: 1.79, power: 1.64, slope: -.015, span: { center: 5.4, radius: 5.27 } },
            second: { course: -2.28, heightScale: 3.14, power: 4.68, slope: -.014, span: { center: -.45, radius: 5.6 } },
        },
        illumination: {
            ambient: .225,
            key: { x: -.31, y: -2.32, spreadX: 4.5, spreadY: 2.65, color: [.47, .46, .39] },
            fill: { x: 5.13, y: 5.13, spreadX: 11.25, spreadY: 6.1, color: [.48, .45, .44] },
            bounce: { x: -7.84, y: 12.1, spreadX: 11.13, spreadY: 8.12, color: [.62, .56, .53] },
        },
    },
    ...platformWalls,
    ...lostWalls,
    ...vintageWalls,
    viaduct: {
        title: '125 St · Viaduct', glaze: '#d4d9d5', tubeHeight: false,
        illumination: {
            ambient: .52,
            key: { x: -7, y: -4, spreadX: 14, spreadY: 7, color: [.38, .44, .5] },
            fill: { x: 3, y: 6, spreadX: 18, spreadY: 5, color: [.29, .24, .18] },
        },
        photo: commons + '125TH_STREET_ELEVATED_TRAIN_PLATFORM_-_NARA_-_548254.jpg',
    },
} as const;

export type Background = keyof typeof backgrounds;

export interface WallInfo {
    title: string;
    photo: string;
    glaze?: string;
    surface?: WallFinish<'track' | 'satin' | 'streaked' | 'glazed'>;
    defaultLook?: MosaicLook;
    illumination?: WallLighting;
    // Blur the wall below this elevation. The radius in drawing
    // units determines how much of the scene a crop must retain.
    blur?: { below: number; radius: number };
    fixture?: TubeRail;
    vault?: Vault;
    // The reflection is measured on the wall, in tile courses. The
    // source itself may sit behind a cover or outside the picture.
    reflection?: BandLight | PlatformLight | { target: 'rail'; course: number; falloff: number; slope?: number };
    // Wall tile widths above the tablet. Outdoor and distant walls can opt out.
    tubeHeight?: number | false;
}

// The lettering adaptation sits between two decorative panels.
// Move the light to that new center and keep the reflected tubes
// just above the lettering, even when the name grows to two lines.
const broadwayLettering: WallInfo = {
    ...backgrounds.broadway,
    reflection: {
        target: 'platform', nearTubeSeparation: .26,
        main: { course: -.76, power: 1.76, slope: -.015, heightScale: .82, span: { center: .43, radius: 46 } },
    },
    illumination: {
        ambient: .43,
        key: { x: -6.4, y: -3.1, spreadX: 7.2, spreadY: 7.36, color: [.38, .385, .377] },
        fill: { x: 6.9, y: .29, spreadX: 7.1, spreadY: 7.87, color: [.43, .432, .428] },
        shade: { y: -6.21, radius: 2.1, transmission: [.5, .48, .425] },
    },
};

export function wallInfo(design: Design): WallInfo {
    const id = backgroundFor(design);
    if (id === 'broadway' && design.tablet !== 'panel') return broadwayLettering;
    return backgrounds[id];
}

// Resolve the socket against the installed tablet once. Both the
// housing and the WebGL lights need the same origin after cropping.
export function mountFixture(design: Design, center: number, mask?: MountedFixture['mask']): MountedFixture | undefined {
    const { fixture } = wallInfo(design);
    if (!fixture) return;
    return { ...fixture, center: center + (fixture.offset ?? 0), mask };
}

// The original frame picker selects a matching wall. Adding another
// photograph of an earlier station must not silently change that default.
export const historicWalls: Record<HistoricTablet, Background> = {
    panel: 'broadway', broadway: 'broadway', astor: 'astor', bleecker: 'bleecker', union: 'union1904',
    city: 'city', stepped: 'irt28', mott: 'lostMott', inlaidArrow: 'lostCentral', inlaidSerif: 'lostVernon',
    serifEnamel: 'westEnd', enamel: 'bergen', pillar: 'continental', stencil: 'lexington59', painted: 'pier23',
    caravel: 'caravels', viaduct: 'viaduct',
};

// Some walls normally stop at the inscription or the foot of
// the wall, but have a measured platform or tracks beyond it.
export function hasFullPlatform(id: Background) {
    const wall = backgrounds[id];
    return 'base' in wall && typeof wall.base === 'object' && !!wall.base.frame;
}

export function plaqueText(id: Background) {
    const wall = backgrounds[id];
    if ('badge' in wall) return wall.badge;
    if ('base' in wall && typeof wall.base === 'object' && wall.base.kind === 'track') return wall.base.bed?.piers?.badge;
    if ('repeat' in wall && wall.repeat && 'badge' in wall.repeat) return wall.repeat.badge;
}

// Keep the four spaces accepted by early links. In a whole street
// name, each extra letter on the original plaque has its own square.
export function plaqueLimit(id: Background) {
    const name = plaqueText(id);
    return name ? Math.max(4, name.length) : 0;
}

// Early shared links predate the picker. Only the unlettered panel
// originally extended its courses into the surrounding wall.
export function backgroundFor(design: Design): Background {
    return design.background ?? (design.tablet === 'panel' ? 'broadway' : 'plain');
}
