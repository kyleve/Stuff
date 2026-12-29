import { indSquare } from './geometry.ts';
import { band, polishedBand } from './band.ts';
import { fultonWalls } from './fulton-catalog.ts';
import { jayStreetWalls } from './jay-street-catalog.ts';
import { highStreetWalls } from './high-street-catalog.ts';
import { churchWalls } from './church-catalog.ts';
import { hudsonWalls } from './hudson-catalog.ts';
import { chambersWalls } from './chambers-catalog.ts';
import { canalWalls } from './canal-catalog.ts';
import { springWalls } from './spring-catalog.ts';
import { westFourthWalls } from './west-fourth-catalog.ts';
import { concourseWalls } from './concourse-catalog.ts';
import { queensWalls } from './queens-catalog.ts';
import { crosstownWalls } from './crosstown-catalog.ts';

export const indWalls = {
    penn: band('34 St · Penn', '34_Street_IND_wall_vc.jpg', '#78282c', 3, { beside: 1.5, sides: 6 }),
    pennEarly: band('34 St · Penn in 1999', 'https://www.nycsubway.org/perl/show?692', '#68212c', 3, {
        beside: 0, sides: 6, rows: 3, edge: null, glaze: '#e6e6ea',
    }),
    pennRed: band('34 St · Red band in 1999', 'https://www.nycsubway.org/perl/show?693', '#681a24', 3, {
        rows: 3, edge: null, sides: 14, below: 3, glaze: '#e0e0ea', repeat: { columns: 13 },
    }),
    pennClaret: band('34 St · Claret band in 2007', 'https://www.nycsubway.org/perl/show?67548', '#511924', 3, {
        ...polishedBand, sides: 15, below: 3, edge: '#120f11', glaze: '#e7e2d8', repeat: { columns: 14 },
    }),
    pennLights: {
        ...band('34 St · Across the tracks', '34_Street_IND_wall_vc.jpg', '#53171e', 3, {
            beside: 1.5, sides: 12, below: 3, grid: 'halfRow', edge: '#151215', glaze: '#f0e7df', tubeHeight: .65,
        }),
        badge: '34', badgeRow: 5.5,
        fixture: {
            kind: 'tubes' as const, height: 2.1 * indSquare, period: 23 * indSquare,
            gap: 1.2 * indSquare, radius: .22 * indSquare,
        },
        reflection: { target: 'rail' as const, course: .8, falloff: .33 },
    },
    pennPassage: band('34 St · Garden passage', '34_Street_IND_MSG_vc.jpg', '#572024', 3, {
        ...polishedBand, edge: '#100e0d', sides: 3, glaze: '#ece5da',
    }),
    green: band('Carroll St', 'IND_Carroll_Street_Mosaic.jpg', '#20532c', 2, { edge: '#0f341d' }),
    maize: band('Nostrand Av', 'IND_Fulton_Nostrand_Avenue_Mosaic_Name_Tablet.jpg', '#d99220', 4, { edge: '#743a23', rows: 3 }),

    // Eighth Avenue
    inwoodBand: band('207 St · 1999', '207_Street_vc.jpg', '#6c2c29', 3, { edge: '#c8c7c2', halfTiles: true, sides: 15, below: 3 }),
    heights168: band('168 St · Broadway', 'IND_Eighth_168th_Street_Tile_Caption.jpg', '#793b47', 3, {
        ...polishedBand, edge: '#111e26', glaze: '#eceadf',
    }),
    upper145: band('145 St · Upper level', '145th_Street_Station_001.jpg', '#8c5b2f', 4, {
        ...polishedBand, sides: 11, edge: '#313236', glaze: '#b3b0a8', surface: 'track',
        step: { direction: 'down', after: 4, stagger: 3 },
    }),
    harlem125: band('125 St · St Nicholas Av', '125th_Street_Station_001.jpg', '#303b2a', 2, {
        ...polishedBand, edge: '#232522', glaze: '#dbceb9', surface: 'track',
    }),
    circle59: band('59 St · Original blue', 'https://www.nycsubway.org/perl/show?709', '#172053', 1, { sides: 14, below: 4 }),
    orchid42: band('42 St · Original orchid', 'https://www.nycsubway.org/perl/show?784', '#462856', 0, { sides: 14, below: 4 }),

    ...westFourthWalls,
    ...springWalls,
    ...canalWalls,
    ...chambersWalls,
    ...hudsonWalls,
    ...churchWalls,
    ...fultonWalls,
    ...highStreetWalls,
    ...jayStreetWalls,
    ...concourseWalls,
    ...crosstownWalls,

    ...queensWalls,
};

export type IndWall = keyof typeof indWalls;
