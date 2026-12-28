import { canarsieWalls, trackWalls } from './canarsie-catalog.ts';
import { vintageWalls } from './vintage-catalog.ts';
import { lostWalls } from './lost-catalog.ts';
import { platformWalls } from './platform-catalog.ts';
import { originalWalls } from './original-catalog.ts';
import type { Design } from '../design.ts';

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
    penn: { title: '34 St · Penn', photo: commons + '34_Street_IND_wall_vc.jpg' },
    purple: { title: '46 St · Steinway St', photo: commons + 'IND_Queens_Boulevard_46th_Street_Mosaic.jpg' },
    green: { title: 'Carroll St', photo: commons + 'IND_Carroll_Street_Mosaic.jpg' },
    blue: { title: 'Grand Av', photo: commons + 'Grand_Av_wall_vc.jpg' },
    woodhaven: { title: 'Woodhaven Blvd', photo: commons + 'Wood_haven_Blvd_Station_Mosaic_Tile.jpg' },
    claret: { title: '182–183 Sts', photo: commons + 'IND_Concourse_182nd-183rd_Streets_Mosaic_Name_Tablet.jpg' },
    maize: { title: 'Nostrand Av', photo: commons + 'IND_Fulton_Nostrand_Avenue_Mosaic_Name_Tablet.jpg' },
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

export function plaqueText(id: Background) {
    const wall = backgrounds[id];
    return 'badge' in wall ? wall.badge : undefined;
}

// Early shared links predate the picker. Only the unlettered panel
// originally extended its courses into the surrounding wall.
export function backgroundFor(design: Design): Background {
    return design.background ?? (design.tablet === 'panel' ? 'broadway' : 'plain');
}
