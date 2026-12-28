import type { Design } from '../design.ts';
import { study } from '../study.ts';
import { ind } from './ind.ts';

// The tile alphabet here shares the flared feet and curved S of
// the Crosstown. The space between the T and the 4 is a glazed blank.
// https://commons.wikimedia.org/wiki/File:IND_West_4th_Street_Tile_Caption.jpg
const caption: Partial<Design> = {
    tablet: 'indCrosstownCaption', wear: .43, gloss: .51, light: .31,
    colors: { field: '#1b1926', letter: '#d6cec6' }, grout: '#554943',
};

export const upperWestFourth = [
    study('A32', 'West 4 St · Upper level', ['41', 'West_4th_Street_Station_View_006.jpg'], ind('westUpper', 'WEST 4', caption),
        'Six black squares carry the name across the local tracks. The fourth holds a T and the fifth is blank.'),
    study('A32', 'West 4 St · Upper recess', ['85', 'West_4th_Street_Station_View_007.jpg'], ind('westUpperBay', 'WEST 4', {
        ...caption, light: .38, colors: { field: '#201b20', letter: '#ddd1c2' }, grout: '#86726a',
    }), 'The opening below the name is ten squares across. A strip of missing tile cuts through the green and into the white brick above it.'),
];

export const lowerWestFourth = [
    study('D20', 'West 4 St · Lower level', ['ac', 'West_4th_Street_Station_View_012.jpg'], ind('westLower', 'WEST 4', {
        ...caption, wear: .54, light: .23, colors: { field: '#1c1817', letter: '#e3dac7' },
    }), 'The thin green edges are half the height of the three courses between them. The upper edge catches light from the opposite platform.'),
    study('D20', 'West 4 St · Lower step', ['47', 'West_4th_Street_Station_View_025.jpg'], ind('westLowerStep', 'WEST 4', {
        ...caption, wear: .55, light: .25, colors: { field: '#170e10', letter: '#dbcec1' },
    }), 'The band rises one course. Its upper edge steps up four squares before the lower one. Much darker tiles fill part of the rise.'),
    study('D20', 'West 4 St · Lower recess', ['cd', 'West_4th_St_td_(2018-03-22)_03.jpg'], ind('westLowerBay', 'WEST 4', {
        ...caption, wear: .37, light: .42, gloss: .6, colors: { field: '#28232d', letter: '#efe9d8' },
    }), 'In this 2018 view a triangular patch of exposed cement reaches the foot of the W. The recess to its left is eight squares across.'),
    study('D20', 'West 4 St · Across the platform', ['d9', 'West_4_Street_NYC_Subway.jpg'], ind('westPlatform', 'WEST 4', {
        ...caption, fullPlatform: true, wear: .49, light: .38, colors: { field: '#262025', letter: '#fff6de' },
    }), 'On the lower level in July 2018 the next name is 21 squares to the left and 20 to the right. The yellow edge hides the tracks.'),
];
