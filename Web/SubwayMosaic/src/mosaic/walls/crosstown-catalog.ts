import { band, polishedBand } from './band.ts';

const court = { ...polishedBand, glaze: '#d8cebb', edge: '#0c0d10', surface: 'track' } as const;
const alst = { ...court, glaze: '#e9e0d1', edge: '#0d121b' };

export const crosstownWalls = {
    courtTrack: band('Court Sq · Track wall', 'Court_Square_NYC_Subway_IND_Crosstown_Line_Tiles.jpg', '#30432b', 2, {
        ...court, repeat: 22, sides: 2,
    }),
    vanAlst: band('21 St · Stepped tile', 'IND_Crosstown_21st_Street-Van_Alst_Tile_Caption.jpg', '#0f443a', 2, {
        ...alst, step: { direction: 'up', after: -2, stagger: 2 },
    }),
    vanAlstTrack: band('21 St · Across the tracks', 'https://www.nycsubway.org/perl/show?933', '#143a32', 2, {
        ...alst, sides: 18, below: 4, repeat: 14,
    }),
};
