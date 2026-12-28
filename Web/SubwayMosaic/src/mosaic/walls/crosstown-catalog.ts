import { band, polishedBand } from './band.ts';

const court = { ...polishedBand, glaze: '#d0ccb9', edge: '#131316', surface: 'track' } as const;
const alst = { ...court, glaze: '#e6e3e1', edge: '#151e25' };

const hunter = { tubeHeight: 4.1, edge: '#121419', glaze: '#f5f1ec', surface: 'track' } as const;
const nassau = { ...hunter, glaze: '#d4cdbf', tubeHeight: 4.5 };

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
    greenpointPlatform: {
        ...band('Greenpoint Av · North end', 'IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg', '#28612a', 2, hunter),
        reflection: {
            target: 'platform' as const, main: { course: 2.97, power: .82, slope: -.012 },
            second: { course: .94, power: .57, span: { center: .8, radius: 5.6 } },
        },
        illumination: {
            ambient: .151,
            key: { x: -3, y: -4.6, spreadX: 26, spreadY: 4.37, color: [.227, .165, .092] },
            fill: { x: 1, y: 3.45, spreadX: 18, spreadY: 2.16, color: [.79, .98, 1.32] },
        } as const,
    },
    greenpointExit: {
        ...band('Greenpoint Av · Platform exits', 'Greenpoint_Avenue_-_Queens_Bound_Platform.jpg', '#194431', 2, {
            ...hunter, sides: 2, tubeHeight: 4.2, glaze: '#e5ded6',
        }),
        reflection: { target: 'platform' as const, main: { course: 1.47, power: .97, slope: .014 } },
    },
    nassauPlatform: {
        ...band('Nassau Av · Name tablet', 'Nassau_Avenue_Station_Mosaic_Tile.jpg', '#2c4c35', 2, { ...nassau, glaze: '#e8dcca' }),
        reflection: { target: 'platform' as const, main: { course: 1.25, power: 1.08, slope: -.012 } },
    },
    nassauStep: {
        ...band('Nassau Av · Stepped tile', 'https://www.nycsubway.org/perl/show?161613', '#172e19', 2, {
            ...nassau, sides: 6, gap: 2, step: { before: 3, direction: 'down', stagger: 2 },
        }),
        reflection: {
            target: 'platform' as const, main: { course: 1, power: 1.68, slope: .014 },
            second: { course: 3.43, power: .57 },
        },
    },
};
