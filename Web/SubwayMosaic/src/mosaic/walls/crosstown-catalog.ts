import { band, polishedBand } from './band.ts';

const court = { ...polishedBand, glaze: '#d0ccb9', edge: '#131316', surface: 'track' } as const;
const alst = { ...court, glaze: '#e6e3e1', edge: '#151e25' };

export const crosstownWalls = {
    courtTrack: {
        ...band('Court Sq · Track wall', 'Court_Square_NYC_Subway_IND_Crosstown_Line_Tiles.jpg', '#354c3e', 2, {
            ...court, repeat: 22, sides: 2, tubeHeight: 2.83,
            reflection: { target: 'band', center: -.65, spread: 7.8, slope: -.015 },
        }),
        illumination: {
            ambient: .68,
            key: { x: -2, y: -.6, spreadX: 13, spreadY: 3, color: [.31, .31, .34] },
            fill: { x: 6, y: -3.6, spreadX: 5, spreadY: 2.7, color: [.14, .16, .16] },
        } as const,
    },
    vanAlst: band('21 St · Stepped tile', 'IND_Crosstown_21st_Street-Van_Alst_Tile_Caption.jpg', '#235049', 2, {
        ...alst, tubeHeight: 3.08,
        reflection: { target: 'band', center: 3.15, spread: 1.98, slope: -.55 },
        step: { direction: 'up', after: -2, stagger: 2 },
    }),
    vanAlstTrack: band('21 St · Across the tracks', 'https://www.nycsubway.org/perl/show?933', '#143a32', 2, {
        ...alst, sides: 18, below: 4, repeat: 14, tubeHeight: 3.46,
        reflection: { target: 'band', center: 7, spread: 16, slope: -.022 },
    }),
};
