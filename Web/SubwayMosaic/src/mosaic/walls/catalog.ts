import { canarsieWalls, trackWalls } from './canarsie-catalog.ts';
import { eighthWalls } from './eighth-catalog.ts';
import { midtownWalls } from './midtown-catalog.ts';
import { museumWalls } from './museum-catalog.ts';
import type { BandLight, Fixture, MountedFixture, PlatformLight, WallFinish, WallLighting } from './geometry.ts';
import type { Vault } from './vault.ts';
import { landingWalls } from './landing-catalog.ts';
import { indWalls } from './ind-catalog.ts';
import { vintageWalls } from './vintage-catalog.ts';
import { lostWalls } from './lost-catalog.ts';
import { platformWalls } from './platform-catalog.ts';
import { originalWalls } from './original-catalog.ts';
import type { Design, HistoricTablet } from '../design.ts';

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

export const backgrounds = {
    plain: { title: 'Plain tile', photo: '' },
    broadway: { title: '72 St · Broadway', photo: commons + '72nd_Street_IRT_Broadway_001.JPG' },
    astor: { title: 'Astor Place', photo: commons + 'Astor_Place_IRT_009.JPG' },
    bleecker: { title: 'Bleecker St', glaze: '#ece9dd', photo: commons + 'IRT_Lexington_Bleecker_Street.jpg' },
    stockade: { title: 'Wall St', photo: commons + 'Wall_Street_IRT_003.JPG' },
    city: { title: 'Old City Hall', glaze: '#b47b56', photo: commons + 'City_Hall_subway_NYC_3109146936_a4c41446bc.jpg' },
    prince: { title: 'Prince St', photo: commons + 'NYC_Subway_-_Prince_Street_Station_-_Sign.jpg' },
    canal: { title: 'Canal St', photo: subway + '1662' },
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
    ...originalWalls,
    caravels: { title: 'Columbus · Ships', photo: 'https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg' },
    ...platformWalls,
    ...lostWalls,
    ...vintageWalls,
    viaduct: {
        title: '125 St · Viaduct', glaze: '#d4d9d5', tubeHeight: false,
        photo: commons + '125TH_STREET_ELEVATED_TRAIN_PLATFORM_-_NARA_-_548254.jpg',
    },
} as const;

export type Background = keyof typeof backgrounds;

export interface WallInfo {
    title: string;
    photo: string;
    glaze?: string;
    surface?: WallFinish<'track' | 'satin' | 'streaked' | 'glazed'>;
    illumination?: WallLighting;
    // Blur the wall below this elevation. The radius in drawing
    // units determines how much of the scene a crop must retain.
    blur?: { below: number; radius: number };
    fixture?: Fixture;
    vault?: Vault;
    // The reflection is measured on the wall, in tile courses. The
    // source itself may sit behind a cover or outside the picture.
    reflection?: BandLight | PlatformLight | { target: 'rail'; course: number; falloff: number; slope?: number };
    // Wall tile widths above the tablet. Outdoor and distant walls can opt out.
    tubeHeight?: number | false;
}

export function wallInfo(design: Design): WallInfo {
    return backgrounds[backgroundFor(design)];
}

// Resolve the socket against the installed tablet once. Both the
// housing and the WebGL lights need the same origin after cropping.
export function mountFixture(design: Design, center: number, mask?: MountedFixture['mask']): MountedFixture | undefined {
    const { fixture } = wallInfo(design);
    if (!fixture) return;
    const offset = fixture.kind === 'tubes' ? fixture.offset ?? 0 : 0;
    return { ...fixture, center: center + offset, mask };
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
