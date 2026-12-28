import { band } from './band.ts';

export const springWalls = {
    springSouth: band('Spring St · South end', 'Spring_Street_Station_Mosaic_Tile_002.jpg', '#153477', 1, {
        edge: '#0e1123', bandSurface: 'glazed', glaze: '#e9dfd3', sides: 3, below: 3,
        tubeHeight: 4.1, reflection: {
            target: 'platform', tint: [.95, .96, 1.08], nearTubeSeparation: .183,
            main: { course: 2.5, power: 2.5, slope: -.021, span: { center: .31, radius: 8.22, separation: 13.92 } },
        },
    }),
    springNorth: band('Spring St · North end', 'Spring_Street_Station_Mosaic_Tile_006.jpg', '#263568', 1, {
        edge: '#11132d', bandSurface: 'glazed', glaze: '#ede3d6', sides: 3, below: 3,
        tubeHeight: 3.5, reflection: {
            target: 'platform', polishedLetters: true, main: { course: 1.096, power: 3.08, slope: -.01 },
            second: { course: 4.207, power: 1.32, span: { center: -5, radius: 7 } },
        },
    }),
};
