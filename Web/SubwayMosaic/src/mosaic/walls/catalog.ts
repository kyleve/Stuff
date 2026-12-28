import { canarsieWalls, trackWalls } from './canarsie-catalog.ts';
import { indWalls } from './ind-catalog.ts';
import { vintageWalls } from './vintage-catalog.ts';
import { lostWalls } from './lost-catalog.ts';
import { platformWalls } from './platform-catalog.ts';
import { originalWalls } from './original-catalog.ts';
import type { Design, HistoricTablet } from '../design.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';
const subway = 'https://www.nycsubway.org/perl/show?';

export const backgrounds = {
    plain: { title: 'Plain tile', photo: '' },
    broadway: { title: '72 St · Broadway', photo: commons + '72nd_Street_IRT_Broadway_001.JPG' },
    astor: { title: 'Astor Place', photo: commons + 'Astor_Place_IRT_009.JPG' },
    bleecker: { title: 'Bleecker St', photo: commons + 'IRT_Lexington_Bleecker_Street.jpg' },
    stockade: { title: 'Wall St', photo: commons + 'Wall_Street_IRT_003.JPG' },
    city: { title: 'Old City Hall', photo: commons + 'City_Hall_subway_NYC_3109146936_a4c41446bc.jpg' },
    prince: { title: 'Prince St', photo: commons + 'NYC_Subway_-_Prince_Street_Station_-_Sign.jpg' },
    canal: { title: 'Canal St', photo: subway + '1662' },
    ...trackWalls,
    ...canarsieWalls,
    bushwickPier: { title: 'Bushwick · Pillar', photo: commons + 'Bushwick_Avenue_Aberdeen_Street_Mosaic_Pillar.jpg' },
    cypress: { title: 'Cypress Av', photo: subway + '88860' },
    museum: { title: '81 St · Museum', photo: commons + '81_Street_wall_vc.jpg' },
    museumKiwi: { title: '81 St · Kiwi', photo: commons + 'For_Want_of_a_Nail_134.jpg' },
    museumSalamanders: { title: '81 St · Salamanders', photo: commons + 'For_Want_of_a_Nail_040.jpg' },
    museumQuail: { title: '81 St · Quail', photo: commons + 'For_Want_of_a_Nail_074.jpg' },
    museumLizard: { title: '81 St · Lizard', photo: commons + 'For_Want_of_a_Nail_098.jpg' },
    museumCast: { title: '81 St · Coelophysis', photo: 'https://www.amnh.org/explore/news-blogs/coelophysis-subway-display' },
    museumBand: { title: '81 St · Blue band', photo: commons + '81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg' },
    ...indWalls,
    stairHall: { title: 'Grand Concourse · Stairwell', photo: commons + 'Bedford_Pk_Blvd_IND_td_(2019-03-29)_04.jpg' },
    fifthLower: { title: 'Fifth Avenue · White tile', photo: commons + '53rd_Street_(New_York,_New_York)_(46397989991).jpg' },
    fifthUpper: { title: 'Fifth Avenue · Red tile', photo: commons + '5_Av_53_St_camera_vc.jpg' },
    jamaicaPlatform: { title: '179 St · Platform', photo: 'https://forgotten-ny.com/wp-content/gallery/179/P1310425.jpg' },
    jamaicaPassage: { title: '179 St · Concourse', photo: 'https://forgotten-ny.com/wp-content/uploads/2025/07/monastery1.jpg' },
    ...originalWalls,
    caravels: { title: 'Columbus · Ships', photo: 'https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg' },
    ...platformWalls,
    ...lostWalls,
    ...vintageWalls,
    viaduct: {
        title: '125 St · Viaduct',
        photo: commons + '125TH_STREET_ELEVATED_TRAIN_PLATFORM_-_NARA_-_548254.jpg',
    },
};

export type Background = keyof typeof backgrounds;

// The original frame picker selects a matching wall. Adding another
// photograph of an earlier station must not silently change that default.
export const historicWalls: Record<HistoricTablet, Background> = {
    panel: 'broadway', broadway: 'broadway', astor: 'astor', bleecker: 'bleecker', union: 'union1904',
    city: 'city', stepped: 'irt28', mott: 'lostMott', inlaidArrow: 'lostCentral', inlaidSerif: 'lostVernon',
    serifEnamel: 'westEnd', enamel: 'bergen', pillar: 'continental', stencil: 'lexington59', painted: 'pier23',
    caravel: 'caravels', viaduct: 'viaduct',
};

export function plaqueText(id: Background) {
    const wall = backgrounds[id];
    return 'badge' in wall ? wall.badge : undefined;
}

// Early shared links predate the picker. Only the unlettered panel
// originally extended its courses into the surrounding wall.
export function backgroundFor(design: Design): Background {
    return design.background ?? (design.tablet === 'panel' ? 'broadway' : 'plain');
}
